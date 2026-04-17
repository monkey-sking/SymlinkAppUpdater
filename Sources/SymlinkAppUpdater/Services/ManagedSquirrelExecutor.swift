import Foundation
import OSLog

struct ManagedSquirrelExecutor: Sendable {
    private let installer: ManagedBundleInstaller

    init(installer: ManagedBundleInstaller = ManagedBundleInstaller()) {
        self.installer = installer
    }

    func execute(
        app: ManagedApp,
        plan: ManagedUpdatePlan,
        workspace: ManagedUpdateWorkspace,
        offer: ManagedUpdateOffer,
        onProgress: (@Sendable (String) -> Void)? = nil
    ) async throws -> ManagedInstallReceipt {
        guard let downloadURL = offer.downloadURL, downloadURL.isFileURL else {
            throw ManagedExecutionError.missingDownloadURL
        }

        onProgress?("Staging downloaded artifact...")
        let fileManager = FileManager.default
        let stagedBundleURL = workspace.stagingURL.appendingPathComponent("\(downloadURL.lastPathComponent).staged", isDirectory: true)

        if fileManager.fileExists(atPath: stagedBundleURL.path) {
            try fileManager.removeItem(at: stagedBundleURL)
        }

        try fileManager.copyItem(at: downloadURL, to: stagedBundleURL)

        let stagedArtifact = ManagedStagedArtifact(
            downloadedArtifactURL: downloadURL,
            stagedBundleURL: stagedBundleURL
        )

        onProgress?("Installing to external drive...")
        let receipt = try await installer.install(stagedArtifact: stagedArtifact, for: app, workspace: workspace)

        // Clean up the ShipIt state so the app doesn't attempt native update on next launch
        cleanUpShipItCache(for: downloadURL)

        return receipt
    }

    private func cleanUpShipItCache(for updateBundleURL: URL) {
        let fileManager = FileManager.default
        var currentDir = updateBundleURL
        while currentDir.pathComponents.count > 3 {
            currentDir = currentDir.deletingLastPathComponent()
            if currentDir.lastPathComponent.hasSuffix(".ShipIt") {
                Logger.installer.info("Cleaning up ShipIt cache directory: \(currentDir.path)")
                try? fileManager.removeItem(at: currentDir)
                return
            }
        }
        Logger.installer.warning("Could not locate parent .ShipIt directory for cleanup. Path: \(updateBundleURL.path)")
    }
}
