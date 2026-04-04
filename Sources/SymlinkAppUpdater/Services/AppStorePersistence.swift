import Foundation
import OSLog

struct AppStateSnapshot: Codable {
    let managedApps: [ManagedApp]
    let updateOffers: [ManagedApp.ID: ManagedUpdateOffer]
    let lastRefreshAt: Date?
}

struct AppStorePersistence: Sendable {
    private let storageURL: URL

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        self.storageURL = appSupport
            .appendingPathComponent("SymlinkAppUpdater", isDirectory: true)
            .appendingPathComponent("state.json")
    }

    func save(managedApps: [ManagedApp], updateOffers: [ManagedApp.ID: ManagedUpdateOffer], lastRefreshAt: Date?) {
        let snapshot = AppStateSnapshot(
            managedApps: managedApps,
            updateOffers: updateOffers,
            lastRefreshAt: lastRefreshAt
        )

        do {
            try FileManager.default.createDirectory(at: storageURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(snapshot)
            try data.write(to: storageURL, options: .atomic)
            Logger.session.info("App state saved to \(storageURL.path)")
        } catch {
            Logger.session.error("Failed to save app state: \(error.localizedDescription)")
        }
    }

    func load() -> AppStateSnapshot? {
        guard FileManager.default.fileExists(atPath: storageURL.path) else { return nil }

        do {
            let data = try Data(contentsOf: storageURL)
            let snapshot = try JSONDecoder().decode(AppStateSnapshot.self, from: data)
            Logger.session.info("App state loaded from cache")
            return snapshot
        } catch {
            Logger.session.error("Failed to load app state: \(error.localizedDescription)")
            return nil
        }
    }
}
