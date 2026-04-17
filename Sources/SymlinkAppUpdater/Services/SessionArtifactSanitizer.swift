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

        let enumerator = fileManager.enumerator(
            at: sessionsRoot,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        )

        while let url = enumerator?.nextObject() as? URL {
            guard url.pathExtension.lowercased() == "app" else { continue }

            let normalizedPath = url.standardizedFileURL.path
            let replacementSuffix: String?
            if normalizedPath.contains("/recovery/") {
                replacementSuffix = "recovery"
            } else if normalizedPath.contains("/staging/") {
                replacementSuffix = "staged"
            } else if normalizedPath.contains("/repair-quarantine/") {
                replacementSuffix = "quarantine"
            } else {
                replacementSuffix = nil
            }

            guard let replacementSuffix else { continue }

            let destinationURL = url.deletingLastPathComponent().appendingPathComponent("\(url.lastPathComponent).\(replacementSuffix)", isDirectory: true)
            try renameFolder(from: url, to: destinationURL)
        }
    }

    private func renameFolder(from sourceURL: URL, to destinationURL: URL) throws {
        let fileManager = FileManager.default
        guard fileManager.fileExists(atPath: sourceURL.path) else { return }

        if fileManager.fileExists(atPath: destinationURL.path) {
            let fallbackURL = destinationURL.deletingLastPathComponent().appendingPathComponent(
                "\(destinationURL.lastPathComponent).legacy-\(UUID().uuidString)",
                isDirectory: true
            )
            try fileManager.moveItem(at: sourceURL, to: fallbackURL)
            Logger.sanitizer.info("Moved legacy session app to: \(fallbackURL.path)")
            return
        }

        try fileManager.moveItem(at: sourceURL, to: destinationURL)
        Logger.sanitizer.info("Sanitized session app: \(destinationURL.path)")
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

