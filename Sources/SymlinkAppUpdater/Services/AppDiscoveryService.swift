import Foundation

@MainActor
struct AppDiscoveryService {
    private let fileManager: FileManager
    private let sparkleDetector: SparkleDetector
    private let squirrelDetector: SquirrelDetector

    init(
        fileManager: FileManager = .default,
        sparkleDetector: SparkleDetector = SparkleDetector(),
        squirrelDetector: SquirrelDetector = SquirrelDetector()
    ) {
        self.fileManager = fileManager
        self.sparkleDetector = sparkleDetector
        self.squirrelDetector = squirrelDetector
    }

    func scanApplications(at applicationsURL: URL = URL(fileURLWithPath: "/Applications")) async throws -> [ManagedApp] {
        let entries = try fileManager.contentsOfDirectory(
            at: applicationsURL,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )

        var discoveredApps: [ManagedApp] = []
        for entryURL in entries {
            if let managedApp = try discoverManagedApp(entryURL: entryURL) {
                discoveredApps.append(managedApp)
            } else if entryURL.pathExtension == "app" && !isSymbolicLink(at: entryURL) {
                // Potential "Drifted" App: Not a symlink, but might have an external managed copy
                if let driftedApp = try detectDriftedApp(entryURL: entryURL) {
                    discoveredApps.append(driftedApp)
                }
            }
        }

        return discoveredApps
            .sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
    }

    private func detectDriftedApp(entryURL: URL) throws -> ManagedApp? {
        let appName = entryURL.deletingPathExtension().lastPathComponent
        
        // Dynamically find potential storage roots on all mounted volumes
        let fileManager = FileManager.default
        let keys: [URLResourceKey] = [.volumeNameKey, .volumeIsExternalKey]
        let paths = fileManager.mountedVolumeURLs(includingResourceValuesForKeys: keys, options: []) ?? []
        
        var potentialStorageRoots: [URL] = []
        for volumeURL in paths {
            // Check for standard folders on any external or large volumes
            potentialStorageRoots.append(volumeURL.appendingPathComponent("AppData", isDirectory: true))
            potentialStorageRoots.append(volumeURL.appendingPathComponent("Applications", isDirectory: true))
        }
        
        for root in potentialStorageRoots {
            let realBundleURL = root.appendingPathComponent(entryURL.lastPathComponent, isDirectory: true)
            if fileManager.fileExists(atPath: realBundleURL.path) {
                // Found a conflict! A real folder exists in /Applications but also on the SSD.
                let blockers = blockers(for: realBundleURL) + [.symlinkReplacedByRealApp]
                
                return ManagedApp(
                    id: entryURL.path,
                    displayName: appName,
                    entryURL: entryURL,
                    realBundleURL: realBundleURL,
                    layout: .wholeAppSymlink,
                    updaterFamily: detectUpdaterFamily(for: realBundleURL),
                    blockers: blockers,
                    currentVersion: currentVersion(for: entryURL), // Local version is current
                    feedURL: feedURL(for: realBundleURL)
                )
            }
        }
        
        return nil
    }

    private func detectUpdaterFamily(for realBundleURL: URL) -> UpdaterFamily {
        let family = sparkleDetector.detectUpdaterFamily(bundleURL: realBundleURL)
        if family != .unsupported {
            return family
        }
        
        if squirrelDetector.detect(bundleURL: realBundleURL) {
            return .squirrel
        }
        
        return .unsupported
    }

    private func discoverManagedApp(entryURL: URL) throws -> ManagedApp? {
        guard entryURL.pathExtension == "app" else {
            return nil
        }

        if isSymbolicLink(at: entryURL) {
            let realBundleURL = try resolveSymbolicLink(at: entryURL)
            let blockers = blockers(for: realBundleURL)
            return ManagedApp(
                id: entryURL.path,
                displayName: entryURL.deletingPathExtension().lastPathComponent,
                entryURL: entryURL,
                realBundleURL: realBundleURL,
                layout: .wholeAppSymlink,
                updaterFamily: detectUpdaterFamily(for: realBundleURL),
                blockers: blockers,
                currentVersion: currentVersion(for: realBundleURL),
                feedURL: feedURL(for: realBundleURL)
            )
        }

        let contentsURL = entryURL.appendingPathComponent("Contents", isDirectory: true)
        if isSymbolicLink(at: contentsURL) {
            let realContentsURL = try resolveSymbolicLink(at: contentsURL)
            let realBundleURL = realContentsURL.deletingLastPathComponent()
            let blockers = blockers(for: realBundleURL)
            return ManagedApp(
                id: entryURL.path,
                displayName: entryURL.deletingPathExtension().lastPathComponent,
                entryURL: entryURL,
                realBundleURL: realBundleURL,
                layout: .shellWithSymlinkedContents,
                updaterFamily: detectUpdaterFamily(for: realBundleURL),
                blockers: blockers,
                currentVersion: currentVersion(for: realBundleURL),
                feedURL: feedURL(for: realBundleURL)
            )
        }

        return nil
    }

    private func isSymbolicLink(at url: URL) -> Bool {
        guard let attributes = try? fileManager.attributesOfItem(atPath: url.path) else {
            return false
        }

        return attributes[.type] as? FileAttributeType == .typeSymbolicLink
    }

    private func resolveSymbolicLink(at url: URL) throws -> URL {
        let destinationPath = try fileManager.destinationOfSymbolicLink(atPath: url.path)
        if destinationPath.hasPrefix("/") {
            return URL(fileURLWithPath: destinationPath).standardizedFileURL
        } else {
            return url.deletingLastPathComponent()
                .appendingPathComponent(destinationPath, isDirectory: true)
                .standardizedFileURL
        }
    }

    private func blockers(for realBundleURL: URL) -> [AppBlocker] {
        guard fileManager.fileExists(atPath: realBundleURL.path) else {
            return [.realBundleMissing]
        }

        var blockers: [AppBlocker] = []
        if let attributes = try? fileManager.attributesOfItem(atPath: realBundleURL.path),
           attributes[.immutable] as? Bool == true {
            blockers.append(.lockedByImmutableFlag)
        }

        let parentURL = realBundleURL.deletingLastPathComponent()
        if !fileManager.isWritableFile(atPath: realBundleURL.path) || !fileManager.isWritableFile(atPath: parentURL.path) {
            blockers.append(.realBundleNotWritable)
        }

        return blockers
    }

    private func currentVersion(for bundleURL: URL) -> String? {
        let infoPlistURL = bundleURL.appendingPathComponent("Contents/Info.plist", isDirectory: false)
        guard let info = NSDictionary(contentsOf: infoPlistURL) as? [String: Any] else {
            return nil
        }

        return info["CFBundleShortVersionString"] as? String
            ?? info["CFBundleVersion"] as? String
    }

    private func feedURL(for bundleURL: URL) -> URL? {
        let infoPlistURL = bundleURL.appendingPathComponent("Contents/Info.plist", isDirectory: false)
        guard
            let info = NSDictionary(contentsOf: infoPlistURL) as? [String: Any],
            let feedURLString = info["SUFeedURL"] as? String
        else {
            return nil
        }

        return URL(string: feedURLString)
    }
}
