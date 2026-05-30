import Foundation
import OSLog

struct SessionArtifactSanitizer: Sendable {
    func sanitizeAsync() {
        Task.detached {
            do {
                try sanitize()
            } catch {
                Logger.sanitizer.warning("Session sanitize failed: \(error.localizedDescription)")
            }
        }
    }

    private func sanitize() throws {
        let fileManager = FileManager.default
        let sessionsRoot = defaultSessionsRootURL()
        guard fileManager.fileExists(atPath: sessionsRoot.path) else { return }

        let contents = try fileManager.contentsOfDirectory(at: sessionsRoot, includingPropertiesForKeys: nil, options: [])
        for url in contents {
            try fileManager.removeItem(at: url)
            Logger.sanitizer.info("Removed legacy session: \(url.path)")
        }
    }

    private func defaultSessionsRootURL() -> URL {
        let baseURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return baseURL.appendingPathComponent("SymlinkAppUpdater/Sessions", isDirectory: true)
    }
}

extension Logger {
    fileprivate static let sanitizer = Logger(subsystem: "SymlinkAppUpdater", category: "SessionSanitizer")
}

