import Foundation

struct PostUpdateRepairService: Sendable {
    func repair(app: ManagedApp, action: PostUpdateRepairAction, workspace: ManagedUpdateWorkspace) throws -> PostUpdateRepairReceipt {
        let fileManager = FileManager.default
        var quarantinedItemURL: URL? = nil

        switch action {
        case .replaceWholeAppEntryWithSymlink, .retargetWholeAppSymlink:
            if fileManager.fileExists(atPath: app.entryURL.path) && !isSymbolicLink(at: app.entryURL) {
                try fileManager.createDirectory(at: workspace.repairQuarantineURL, withIntermediateDirectories: true)
                // Avoid leaving a runnable .app copy behind inside Application Support.
                let quarantineURL = workspace.repairQuarantineURL.appendingPathComponent("\(app.entryURL.lastPathComponent).quarantine", isDirectory: true)
                try fileManager.moveItem(at: app.entryURL, to: quarantineURL)
                quarantinedItemURL = quarantineURL
            }
            
            if fileManager.fileExists(atPath: app.entryURL.path) {
                try fileManager.removeItem(at: app.entryURL)
            }
            
            try fileManager.createSymbolicLink(atPath: app.entryURL.path, withDestinationPath: app.realBundleURL.path)
            
        case .replaceContentsEntryWithSymlink, .retargetContentsSymlink:
            let contentsURL = app.entryURL.appendingPathComponent("Contents", isDirectory: true)
            if fileManager.fileExists(atPath: contentsURL.path) && !isSymbolicLink(at: contentsURL) {
                try fileManager.createDirectory(at: workspace.repairQuarantineURL, withIntermediateDirectories: true)
                let quarantineURL = workspace.repairQuarantineURL.appendingPathComponent("Contents-\(UUID().uuidString)", isDirectory: true)
                try fileManager.moveItem(at: contentsURL, to: quarantineURL)
                quarantinedItemURL = quarantineURL
            }
            
            if fileManager.fileExists(atPath: contentsURL.path) {
                try fileManager.removeItem(at: contentsURL)
            }
            
            let realContentsPath = app.realBundleURL.appendingPathComponent("Contents", isDirectory: true).path
            try fileManager.createSymbolicLink(atPath: contentsURL.path, withDestinationPath: realContentsPath)

        case .migrateRealAppToExternal:
            // 1. App updated itself and is now a real folder in /Applications
            // 2. Move it to the external drive (replacing the old one)
            // 3. Create a symlink in /Applications
            
            // Clear immutable flag on external drive if present (to allow replacement)
            if fileManager.fileExists(atPath: app.realBundleURL.path) {
                var status = stat()
                if stat(app.realBundleURL.path, &status) == 0 {
                    let flags = status.st_flags
                    if (flags & UInt32(UF_IMMUTABLE)) != 0 {
                        _ = chflags(app.realBundleURL.path, flags & ~UInt32(UF_IMMUTABLE))
                    }
                }
                try fileManager.removeItem(at: app.realBundleURL)
            }
            
            try fileManager.moveItem(at: app.entryURL, to: app.realBundleURL)
            try fileManager.createSymbolicLink(atPath: app.entryURL.path, withDestinationPath: app.realBundleURL.path)

        case .unsupported:
            break
        }

        return PostUpdateRepairReceipt(action: action, quarantinedItemURL: quarantinedItemURL)
    }

    private func isSymbolicLink(at url: URL) -> Bool {
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path) else {
            return false
        }
        return attributes[.type] as? FileAttributeType == .typeSymbolicLink
    }
}
