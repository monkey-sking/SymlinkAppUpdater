import Foundation
import AppKit
import Darwin
import OSLog

struct ManagedBundleInstaller: Sendable {
    private let moveItem: @Sendable (URL, URL) throws -> Void

    init(moveItem: @escaping @Sendable (URL, URL) throws -> Void = { try FileManager.default.moveItem(at: $0, to: $1) }) {
        self.moveItem = moveItem
    }

    func install(
        stagedArtifact: ManagedStagedArtifact,
        for app: ManagedApp,
        workspace: ManagedUpdateWorkspace
    ) async throws -> ManagedInstallReceipt {
        Logger.installer.info("Starting installation for \(app.displayName)...")
        let fileManager = FileManager.default
        
        let targetURL = app.realBundleURL.standardizedFileURL
        Logger.installer.info("Checking target existence at: \(targetURL.path)")
        
        guard fileManager.fileExists(atPath: targetURL.path) else {
            Logger.installer.error("Target missing at: \(targetURL.path)")
            throw ManagedExecutionError.currentBundleMissing(targetURL.path)
        }

        // 1. Ensure app is not running
        if isAppRunning(at: targetURL) {
            Logger.installer.error("App is currently running: \(targetURL.path)")
            throw ManagedExecutionError.appIsRunning(targetURL.lastPathComponent)
        }

        // 2. Capture and clear immutable flag if present
        let originalFlags = getFlags(at: targetURL)
        if (originalFlags & UInt32(UF_IMMUTABLE)) != 0 {
            Logger.installer.info("Clearing immutable flag (uchg) from \(targetURL.path)")
            try setFlags(originalFlags & ~UInt32(UF_IMMUTABLE), at: targetURL)
        }

        try fileManager.createDirectory(at: workspace.recoveryURL, withIntermediateDirectories: true)
        // Store recovery bundles with a non-.app suffix so LaunchServices doesn't treat them as launchable apps.
        // This prevents macOS from accidentally launching the recovery copy (which shares the same bundle ID).
        let recoveryBundleURL = workspace.recoveryURL.appendingPathComponent("\(targetURL.lastPathComponent).recovery", isDirectory: true)
        
        if fileManager.fileExists(atPath: recoveryBundleURL.path) {
            try fileManager.removeItem(at: recoveryBundleURL)
        }

        Logger.installer.info("Backing up current bundle to: \(recoveryBundleURL.path)")
        // Use Task.detached for heavy file moving
        try await Task.detached {
            try moveItem(targetURL, recoveryBundleURL)
        }.value

        do {
            Logger.installer.info("Moving new bundle from \(stagedArtifact.stagedBundleURL.path) to \(targetURL.path)")
            try await Task.detached {
                try moveItem(stagedArtifact.stagedBundleURL, targetURL)
            }.value

            // 3. Restore immutable flag on the new bundle if it was present on the old one
            if (originalFlags & UInt32(UF_IMMUTABLE)) != 0 {
                Logger.installer.info("Restoring immutable flag (uchg) to \(targetURL.path)")
                try? setFlags(originalFlags, at: targetURL)
            }
        } catch {
            Logger.installer.error("Replacement failed, attempting rollback. Error: \(error.localizedDescription)")
            do {
                try await Task.detached {
                    try moveItem(recoveryBundleURL, targetURL)
                }.value
                
                // Restore flag even on rollback
                if (originalFlags & UInt32(UF_IMMUTABLE)) != 0 {
                    try? setFlags(originalFlags, at: targetURL)
                }
                
                throw ManagedExecutionError.replacementFailedWithRollback
            } catch let rollbackError as ManagedExecutionError {
                throw rollbackError
            } catch {
                Logger.installer.fault("ROLLBACK FAILED! System may be in inconsistent state.")
                throw ManagedExecutionError.replacementFailedWithoutRollback
            }
        }

        Logger.installer.info("Installation completed successfully.")
        return ManagedInstallReceipt(
            recoveryBundleURL: recoveryBundleURL,
            installedBundleURL: targetURL,
            installedVersion: bundleVersion(at: targetURL)
        )
    }

    private func isAppRunning(at bundleURL: URL) -> Bool {
        NSWorkspace.shared.runningApplications.contains { 
            $0.bundleURL?.standardizedFileURL == bundleURL.standardizedFileURL 
        }
    }

    private func getFlags(at url: URL) -> UInt32 {
        var status = stat()
        return stat(url.path, &status) == 0 ? status.st_flags : 0
    }

    private func setFlags(_ flags: UInt32, at url: URL) throws {
        guard chflags(url.path, flags) == 0 else {
            throw ManagedExecutionError.permissionDenied("Failed to modify flags for \(url.lastPathComponent)")
        }
    }

    private func bundleVersion(at bundleURL: URL) -> String? {
        Bundle(url: bundleURL)?
            .object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
    }
}
