import Foundation
import Testing
@testable import SymlinkAppUpdater

@MainActor
struct UpdateSessionCoordinatorTests {
    @Test func reviewableSparkleAppStartsInReviewState() async throws {
        let fixture = try DiscoveryFixture.makeSparkleWholeAppSymlink()
        let app = try await AppDiscoveryService().scanApplications(at: fixture.applicationsURL)[0]
        let coordinator = UpdateSessionCoordinator(
            planner: ManagedUpdatePlanner(
                workspaceRootURL: URL(fileURLWithPath: "/tmp/SymlinkAppUpdaterSessions", isDirectory: true),
                uuidProvider: { UUID(uuidString: "00000000-0000-0000-0000-000000000789")! }
            ),
            sparkleAdapter: SparkleAdapter(
                feedLoader: { _ in
                    DiscoveryFixture.makeSparkleAppcastData(items: [
                        .init(version: "200", shortVersion: "2.0", url: "https://example.com/Sample-2.0.zip")
                    ])
                }
            )
        )

        let session = await coordinator.prepareSession(for: app)

        #expect(session.phase == .readyForReview)
        #expect(session.headline == "Review update plan")
        #expect(session.plan?.steps.count == 4)
        #expect(session.verificationReport?.status == .passed)
        #expect(session.updateOffer?.availability == .updateAvailable)
        #expect(session.updateOffer?.availableVersion == "2.0")
    }

    @Test func blockedAppCreatesBlockedSession() async {
        let app = ManagedApp.preview(
            updaterFamily: .sparkle,
            blockers: [.lockedByImmutableFlag]
        )

        let session = await UpdateSessionCoordinator().prepareSession(for: app)

        #expect(session.phase == .blocked)
        #expect(session.headline == "Can't update safely right now")
    }

    @Test func preparingWorkspaceCreatesPreparedSession() async throws {
        let fixture = try DiscoveryFixture.makeSparkleWholeAppSymlink()
        let app = try await AppDiscoveryService().scanApplications(at: fixture.applicationsURL)[0]
        let workspaceRootURL = try DiscoveryFixture.makeWorkspaceRoot()
        let coordinator = UpdateSessionCoordinator(
            planner: ManagedUpdatePlanner(
                workspaceRootURL: workspaceRootURL,
                uuidProvider: { UUID(uuidString: "00000000-0000-0000-0000-000000000999")! }
            ),
            workspaceService: ManagedUpdateWorkspaceService(),
            sparkleAdapter: SparkleAdapter(
                feedLoader: { _ in
                    DiscoveryFixture.makeSparkleAppcastData(items: [
                        .init(version: "200", shortVersion: "2.0", url: "https://example.com/Sample-2.0.zip")
                    ])
                }
            )
        )

        let session = try await coordinator.prepareWorkspace(for: app)

        #expect(session.phase == .handoffReady)
        #expect(session.headline == "Ready for managed install")
        #expect(session.workspace?.rootURL.path == workspaceRootURL.appendingPathComponent("Sample-00000000-0000-0000-0000-000000000999", isDirectory: true).path)
        #expect(session.updateOffer?.availableVersion == "2.0")
        #expect(session.detailMessage == "Version 2.0 is ready. The managed workspace is prepared for controlled installation.")
    }

    @Test func executingManagedSparkleUpdateCompletesSession() async throws {
        let fixture = try DiscoveryFixture.makeSparkleWholeAppSymlink(currentVersion: "1.0")
        let app = try await AppDiscoveryService().scanApplications(at: fixture.applicationsURL)[0]
        let workspaceRootURL = try DiscoveryFixture.makeWorkspaceRoot()
        let artifactURL = try DiscoveryFixture.makeUpdateArtifactZip(version: "2.0")
        let coordinator = UpdateSessionCoordinator(
            planner: ManagedUpdatePlanner(
                workspaceRootURL: workspaceRootURL,
                uuidProvider: { UUID(uuidString: "00000000-0000-0000-0000-000000000120")! }
            ),
            workspaceService: ManagedUpdateWorkspaceService(),
            verifier: ManagedUpdateVerifier(),
            sparkleAdapter: SparkleAdapter(
                feedLoader: { _ in
                    DiscoveryFixture.makeSparkleAppcastData(items: [
                        .init(version: "200", shortVersion: "2.0", url: artifactURL.absoluteString)
                    ])
                }
            ),
            sparkleExecutor: ManagedSparkleExecutor()
        )

        let session = try await coordinator.executeManagedUpdate(for: app)

        #expect(session.phase == .completed)
        #expect(session.outcome == .completed(installedVersion: "2.0"))
        #expect(session.verificationReport?.status == .passed)
        #expect(session.verificationReport?.checks.contains {
            $0.id == "confirm-version" && $0.state == .passed
        } == true)
    }

    @Test func executionFailureReturnsFailedSession() async throws {
        let fixture = try DiscoveryFixture.makeSparkleWholeAppSymlink(currentVersion: "1.0")
        let app = try await AppDiscoveryService().scanApplications(at: fixture.applicationsURL)[0]
        let workspaceRootURL = try DiscoveryFixture.makeWorkspaceRoot()
        let artifactURL = try DiscoveryFixture.makeUnsupportedArtifact()
        let coordinator = UpdateSessionCoordinator(
            planner: ManagedUpdatePlanner(
                workspaceRootURL: workspaceRootURL,
                uuidProvider: { UUID(uuidString: "00000000-0000-0000-0000-000000000121")! }
            ),
            workspaceService: ManagedUpdateWorkspaceService(),
            verifier: ManagedUpdateVerifier(),
            sparkleAdapter: SparkleAdapter(
                feedLoader: { _ in
                    DiscoveryFixture.makeSparkleAppcastData(items: [
                        .init(version: "200", shortVersion: "2.0", url: artifactURL.absoluteString)
                    ])
                }
            ),
            sparkleExecutor: ManagedSparkleExecutor()
        )

        let session = try await coordinator.executeManagedUpdate(for: app)

        #expect(session.phase == .blocked)
        #expect(session.outcome == .failed(reason: "The update artifact unsupported.txt is not supported yet."))
        #expect(session.headline == "Update couldn't be completed")
    }

    @Test func repairedDriftStillFinishesSessionAsCompleted() async throws {
        let fixture = try DiscoveryFixture.makeSparkleWholeAppSymlink(currentVersion: "1.0")
        let app = try await AppDiscoveryService().scanApplications(at: fixture.applicationsURL)[0]
        let artifactURL = try DiscoveryFixture.makeUpdateArtifactZip(version: "2.0")
        let coordinator = UpdateSessionCoordinator(
            planner: ManagedUpdatePlanner(
                workspaceRootURL: try DiscoveryFixture.makeWorkspaceRoot(),
                uuidProvider: { UUID(uuidString: "00000000-0000-0000-0000-000000002201")! }
            ),
            workspaceService: ManagedUpdateWorkspaceService(),
            verifier: ManagedUpdateVerifier(),
            sparkleAdapter: SparkleAdapter(
                feedLoader: { _ in
                    DiscoveryFixture.makeSparkleAppcastData(items: [
                        .init(version: "200", shortVersion: "2.0", url: artifactURL.absoluteString)
                    ])
                }
            ),
            sparkleExecutor: ManagedSparkleExecutor(
                installer: ManagedBundleInstaller(
                    moveItem: { sourceURL, destinationURL in
                        try FileManager.default.moveItem(at: sourceURL, to: destinationURL)
                        if destinationURL.path == app.realBundleURL.path {
                            try FileManager.default.removeItem(at: app.entryURL)
                            try DiscoveryFixture.copyBundle(at: destinationURL, to: app.entryURL)
                        }
                    }
                )
            )
        )

        let session = try await coordinator.executeManagedUpdate(for: app)

        #expect(session.phase == .completed)
        #expect(session.headline == "Update completed and entry repaired")
        #expect(session.detailMessage == "The update finished and the Applications entry was restored automatically.")
    }

    @Test func unsupportedVerificationFailureDoesNotAutoRepair() async throws {
        let fixture = try DiscoveryFixture.makeSparkleWholeAppSymlink(currentVersion: "1.0")
        let app = try await AppDiscoveryService().scanApplications(at: fixture.applicationsURL)[0]
        let artifactURL = try DiscoveryFixture.makeUpdateArtifactZip(version: "2.0")
        let coordinator = UpdateSessionCoordinator(
            planner: ManagedUpdatePlanner(
                workspaceRootURL: try DiscoveryFixture.makeWorkspaceRoot(),
                uuidProvider: { UUID(uuidString: "00000000-0000-0000-0000-000000002202")! }
            ),
            workspaceService: ManagedUpdateWorkspaceService(),
            verifier: ManagedUpdateVerifier(),
            sparkleAdapter: SparkleAdapter(
                feedLoader: { _ in
                    DiscoveryFixture.makeSparkleAppcastData(items: [
                        .init(version: "300", shortVersion: "3.0", url: artifactURL.absoluteString)
                    ])
                }
            ),
            sparkleExecutor: ManagedSparkleExecutor()
        )

        let session = try await coordinator.executeManagedUpdate(for: app)

        #expect(session.phase == .blocked)
        #expect(session.outcome == .failed(reason: "The current layout drifted away from the expected managed setup."))
        #expect(session.headline == "Update couldn't be completed")
    }
}
