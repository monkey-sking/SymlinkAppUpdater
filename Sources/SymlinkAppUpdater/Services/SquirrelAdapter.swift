import Foundation
import OSLog

struct ShipItState: Codable {
    let launchAfterInstallation: Bool?
    let updateBundleURL: String?
    let useUpdateBundleName: Bool?
    let bundleIdentifier: String?
    let targetBundleURL: String?
}

struct SquirrelAdapter: Sendable {
    func updateOffer(for app: ManagedApp) -> ManagedUpdateOffer {
        guard let bundleIdentifier = getBundleIdentifier(for: app.realBundleURL) else {
            Logger.artifact.warning("Could not find bundle identifier for \(app.displayName)")
            return createUnavailableOffer(for: app)
        }

        let fileManager = FileManager.default
        let libraryCachesURL = fileManager.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        
        let shipItStateURL = libraryCachesURL
            .appendingPathComponent("\(bundleIdentifier).ShipIt")
            .appendingPathComponent("ShipItState.plist")

        guard fileManager.fileExists(atPath: shipItStateURL.path) else {
            Logger.artifact.info("No ShipIt cache found for \(bundleIdentifier)")
            return createUnavailableOffer(for: app)
        }

        do {
            let data = try Data(contentsOf: shipItStateURL)
            let state = try PropertyListDecoder().decode(ShipItState.self, from: data)
            
            guard let updateBundleString = state.updateBundleURL,
                  let updateBundleURL = URL(string: updateBundleString) else {
                Logger.artifact.error("ShipItState exists but missing valid updateBundleURL")
                return createUnavailableOffer(for: app)
            }
            
            let stagedBundleURL = updateBundleURL.isFileURL ? updateBundleURL : URL(fileURLWithPath: updateBundleURL.path)
            
            guard fileManager.fileExists(atPath: stagedBundleURL.path) else {
                Logger.artifact.error("Staged bundle missing at \(stagedBundleURL.path)")
                return createUnavailableOffer(for: app)
            }
            
            let stagedVersion = bundleVersion(at: stagedBundleURL)
            
            // For Squirrel, if the staged update is ready, it's already downloaded.
            return ManagedUpdateOffer(
                availability: .updateAvailable,
                currentVersion: app.currentVersion,
                availableVersion: stagedVersion,
                feedURL: nil,
                releaseNotesURL: nil,
                downloadURL: stagedBundleURL
            )
        } catch {
            Logger.artifact.error("Failed to read or parse ShipItState.plist: \(error.localizedDescription)")
            return createUnavailableOffer(for: app)
        }
    }

    private func createUnavailableOffer(for app: ManagedApp) -> ManagedUpdateOffer {
        ManagedUpdateOffer(
            availability: .unavailable,
            currentVersion: app.currentVersion,
            availableVersion: nil,
            feedURL: nil,
            releaseNotesURL: nil,
            downloadURL: nil
        )
    }

    private func getBundleIdentifier(for bundleURL: URL) -> String? {
        let infoPlistURL = bundleURL.appendingPathComponent("Contents/Info.plist", isDirectory: false)
        guard let info = NSDictionary(contentsOf: infoPlistURL) as? [String: Any] else {
            return nil
        }
        return info["CFBundleIdentifier"] as? String
    }
    
    private func bundleVersion(at bundleURL: URL) -> String? {
        let infoPlistURL = bundleURL.appendingPathComponent("Contents/Info.plist", isDirectory: false)
        guard let info = NSDictionary(contentsOf: infoPlistURL) as? [String: Any] else {
            return nil
        }

        return info["CFBundleShortVersionString"] as? String
            ?? info["CFBundleVersion"] as? String
    }
}
