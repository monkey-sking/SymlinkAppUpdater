import Foundation
import OSLog

struct ManagedSparkleArtifactService: Sendable {
    func stageArtifact(for offer: ManagedUpdateOffer, app: ManagedApp, in workspace: ManagedUpdateWorkspace) async throws -> ManagedStagedArtifact {
        Logger.artifact.info("Starting staging for \(app.displayName)...")
        guard let downloadURL = offer.downloadURL else {
            Logger.artifact.error("Missing download URL in offer")
            throw ManagedExecutionError.missingDownloadURL
        }

        let fileManager = FileManager.default
        try fileManager.createDirectory(at: workspace.downloadsURL, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: workspace.stagingURL, withIntermediateDirectories: true)

        let downloadedArtifactURL = workspace.downloadsURL.appendingPathComponent(downloadURL.lastPathComponent, isDirectory: downloadURL.pathExtension.lowercased() == "app")
        
        Logger.artifact.info("Downloading from \(downloadURL.absoluteString) to \(downloadedArtifactURL.path)")
        
        if fileManager.fileExists(atPath: downloadedArtifactURL.path) {
            try fileManager.removeItem(at: downloadedArtifactURL)
        }

        // 1. Truly Asynchronous Download
        if downloadURL.isFileURL {
            try fileManager.copyItem(at: downloadURL, to: downloadedArtifactURL)
        } else {
            let (data, _) = try await URLSession.shared.data(from: downloadURL)
            try data.write(to: downloadedArtifactURL, options: .atomic)
        }

        let stagedBundleURL: URL
        let ext = downloadedArtifactURL.pathExtension.lowercased()
        
        Logger.artifact.info("Extracting artifact of type: \(ext)")
        
        // 2. Offload heavy file operations to background thread
        switch ext {
        case "app":
            stagedBundleURL = workspace.stagingURL.appendingPathComponent("\(downloadedArtifactURL.lastPathComponent).staged", isDirectory: true)
            if fileManager.fileExists(atPath: stagedBundleURL.path) {
                try fileManager.removeItem(at: stagedBundleURL)
            }
            try fileManager.copyItem(at: downloadedArtifactURL, to: stagedBundleURL)
        case "zip":
            let extractRootURL = workspace.stagingURL.appendingPathComponent("extract-\(UUID().uuidString)", isDirectory: true)
            if fileManager.fileExists(atPath: extractRootURL.path) {
                try fileManager.removeItem(at: extractRootURL)
            }
            try fileManager.createDirectory(at: extractRootURL, withIntermediateDirectories: true)
            try await Task.detached {
                try Self.extractZip(archiveURL: downloadedArtifactURL, destinationURL: extractRootURL)
            }.value
            let extractedAppURL = try resolveSingleAppBundle(in: extractRootURL, expectedName: app.displayName)
            stagedBundleURL = workspace.stagingURL.appendingPathComponent("\(extractedAppURL.lastPathComponent).staged", isDirectory: true)
            if fileManager.fileExists(atPath: stagedBundleURL.path) {
                try fileManager.removeItem(at: stagedBundleURL)
            }
            try fileManager.moveItem(at: extractedAppURL, to: stagedBundleURL)
            try? fileManager.removeItem(at: extractRootURL)
        case "dmg":
            let mountURL = try await Task.detached {
                try await Self.mountDMG(downloadedArtifactURL)
            }.value
            defer { Task { try? await Self.detachDMG(mountURL) } }
            
            let appBundleInDMG = try resolveSingleAppBundle(in: mountURL, expectedName: app.displayName)
            stagedBundleURL = workspace.stagingURL.appendingPathComponent("\(appBundleInDMG.lastPathComponent).staged", isDirectory: true)
            
            if fileManager.fileExists(atPath: stagedBundleURL.path) {
                try fileManager.removeItem(at: stagedBundleURL)
            }
            try fileManager.copyItem(at: appBundleInDMG, to: stagedBundleURL)
        default:
            Logger.artifact.error("Unsupported artifact type: \(ext)")
            throw ManagedExecutionError.unsupportedArtifactType(downloadedArtifactURL.lastPathComponent)
        }

        Logger.artifact.info("Successfully staged bundle at: \(stagedBundleURL.path)")
        return ManagedStagedArtifact(
            downloadedArtifactURL: downloadedArtifactURL,
            stagedBundleURL: stagedBundleURL
        )
    }

    private func resolveSingleAppBundle(in rootURL: URL, expectedName: String) throws -> URL {
        let fileManager = FileManager.default
        let enumerator = fileManager.enumerator(
            at: rootURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        )

        var appBundles: [URL] = []
        while let url = enumerator?.nextObject() as? URL {
            if url.pathExtension.lowercased() == "app" {
                appBundles.append(url)
                Logger.artifact.debug("Found potential app bundle: \(url.path)")
                enumerator?.skipDescendants() 
            }
        }

        Logger.artifact.info("Found \(appBundles.count) app bundles in staging area.")

        if appBundles.isEmpty {
            Logger.artifact.error("No app bundles found in extracted artifact.")
            throw ManagedExecutionError.stagedAppNotFound
        }

        if appBundles.count == 1 {
            Logger.artifact.info("Single app bundle found, selecting: \(appBundles[0].lastPathComponent)")
            return appBundles[0]
        }

        // Try to match by name (Case Insensitive Exact)
        if let exactMatch = appBundles.first(where: { 
            $0.deletingPathExtension().lastPathComponent.localizedCaseInsensitiveCompare(expectedName) == .orderedSame 
        }) {
            Logger.artifact.info("Found exact name match for '\(expectedName)': \(exactMatch.path)")
            return exactMatch
        }

        // Try fuzzy match (contains)
        if let fuzzyMatch = appBundles.first(where: { 
            $0.lastPathComponent.localizedCaseInsensitiveContains(expectedName) 
        }) {
            Logger.artifact.info("Found fuzzy name match for '\(expectedName)': \(fuzzyMatch.path)")
            return fuzzyMatch
        }

        // Try to find the one that doesn't look like a helper
        let nonHelpers = appBundles.filter { url in
            let name = url.lastPathComponent.lowercased()
            return !name.contains("helper") && !name.contains("updater") && !name.contains("launcher")
        }

        if nonHelpers.count == 1 {
            Logger.artifact.info("Resolved to single non-helper bundle: \(nonHelpers[0].path)")
            return nonHelpers[0]
        }

        Logger.artifact.error("Could not resolve which app bundle to use among: \(appBundles.map { $0.lastPathComponent }.joined(separator: ", "))")
        throw ManagedExecutionError.multipleStagedAppsFound(appBundles.map { $0.lastPathComponent })
    }

    private static func extractZip(archiveURL: URL, destinationURL: URL) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        process.arguments = ["-x", "-k", archiveURL.path, destinationURL.path]
        try process.run()
        process.waitUntilExit()

        guard process.terminationStatus == 0 else {
            throw ManagedExecutionError.stagedAppNotFound
        }
    }

    private static func mountDMG(_ dmgURL: URL) async throws -> URL {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/hdiutil")
        process.arguments = ["mount", "-plist", "-nobrowse", "-readonly", dmgURL.path]
        
        let pipe = Pipe()
        process.standardOutput = pipe
        try process.run()
        process.waitUntilExit()
        
        guard process.terminationStatus == 0 else {
            throw ManagedExecutionError.unsupportedArtifactType("Failed to mount DMG: \(dmgURL.lastPathComponent)")
        }
        
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        guard let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
              let systemEntities = plist["system-entities"] as? [[String: Any]] else {
            throw ManagedExecutionError.stagedAppNotFound
        }
        
        for entity in systemEntities {
            if let mountPoint = entity["mount-point"] as? String {
                return URL(fileURLWithPath: mountPoint)
            }
        }
        
        throw ManagedExecutionError.stagedAppNotFound
    }
    
    private static func detachDMG(_ mountURL: URL) async throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/hdiutil")
        process.arguments = ["detach", mountURL.path]
        try process.run()
        process.waitUntilExit()
    }
}
