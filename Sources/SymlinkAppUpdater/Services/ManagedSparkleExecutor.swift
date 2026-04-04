import Foundation

struct ManagedSparkleExecutor: Sendable {
    private let artifactService: ManagedSparkleArtifactService
    private let installer: ManagedBundleInstaller

    init(
        artifactService: ManagedSparkleArtifactService = ManagedSparkleArtifactService(),
        installer: ManagedBundleInstaller = ManagedBundleInstaller()
    ) {
        self.artifactService = artifactService
        self.installer = installer
    }

    func execute(
        app: ManagedApp,
        plan: ManagedUpdatePlan,
        workspace: ManagedUpdateWorkspace,
        offer: ManagedUpdateOffer,
        onProgress: (@Sendable (String) -> Void)? = nil
    ) async throws -> ManagedInstallReceipt {
        // Return English keys for the View to localize
        onProgress?("Downloading and staging artifact...")
        let stagedArtifact = try await artifactService.stageArtifact(for: offer, app: app, in: workspace)
        
        onProgress?("Installing to external drive...")
        return try await installer.install(stagedArtifact: stagedArtifact, for: app, workspace: workspace)
    }
}
