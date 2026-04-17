import Foundation
import Testing
import Darwin
@testable import SymlinkAppUpdater

@MainActor
struct ManagedSparkleExecutorTests {
    @Test func managedExecutionHandlesImmutableFlagByClearingAndRestoringIt() async throws {
        let fixture = try DiscoveryFixture.makeSparkleWholeAppSymlink(currentVersion: "1.0")
        let app = try await AppDiscoveryService().scanApplications(at: fixture.applicationsURL)[0]
        
        // 1. Set immutable flag on the real bundle
        var status = stat()
        #expect(stat(app.realBundleURL.path, &status) == 0)
        let originalFlags = status.st_flags
        #expect(chflags(app.realBundleURL.path, originalFlags | UInt32(UF_IMMUTABLE)) == 0)
        
        defer {
            // Cleanup: ensure flag is cleared so fixture can be removed
            _ = chflags(app.realBundleURL.path, originalFlags)
        }

        let plan = makePlan(for: app)
        let workspace = try ManagedUpdateWorkspaceService().prepareWorkspace(for: plan, app: app)
        let artifactURL = try DiscoveryFixture.makeUpdateArtifactZip(version: "2.0")
        let offer = ManagedUpdateOffer(
            availability: .updateAvailable,
            currentVersion: "1.0",
            availableVersion: "2.0",
            feedURL: URL(string: "https://example.com/appcast.xml"),
            releaseNotesURL: nil,
            downloadURL: artifactURL
        )
        let executor = ManagedSparkleExecutor()

        // 2. Execute - this would fail without the fix
        let receipt = try await executor.execute(app: app, plan: plan, workspace: workspace, offer: offer)

        // 3. Verify success and flag restoration
        #expect(receipt.installedVersion == "2.0")
        #expect(DiscoveryFixture.bundleVersion(at: app.realBundleURL) == "2.0")
        
        var newStatus = stat()
        #expect(stat(app.realBundleURL.path, &newStatus) == 0)
        #expect((newStatus.st_flags & UInt32(UF_IMMUTABLE)) != 0, "The new bundle should have the immutable flag restored")
    }

    @Test func missingDownloadURLFailsBeforeStaging() async throws {
        let fixture = try DiscoveryFixture.makeSparkleWholeAppSymlink(currentVersion: "1.0")
        let app = try await AppDiscoveryService().scanApplications(at: fixture.applicationsURL)[0]
        let plan = makePlan(for: app)
        let workspace = try ManagedUpdateWorkspaceService().prepareWorkspace(for: plan, app: app)
        let executor = ManagedSparkleExecutor()
        let offer = ManagedUpdateOffer(
            availability: .updateAvailable,
            currentVersion: "1.0",
            availableVersion: "2.0",
            feedURL: URL(string: "https://example.com/appcast.xml"),
            releaseNotesURL: nil,
            downloadURL: nil
        )

        do {
            _ = try await executor.execute(app: app, plan: plan, workspace: workspace, offer: offer)
            Issue.record("Expected missing download URL to fail execution")
        } catch let error as ManagedExecutionError {
            #expect(error == .missingDownloadURL)
        }
    }

    @Test func appArtifactStagesIntoWorkspace() async throws {
        let artifactURL = try DiscoveryFixture.makeUpdateArtifactApp(version: "2.0")
        let workspaceRootURL = try DiscoveryFixture.makeWorkspaceRoot()
        let plan = ManagedUpdatePlanner(
            workspaceRootURL: workspaceRootURL,
            uuidProvider: { UUID(uuidString: "00000000-0000-0000-0000-000000001111")! }
        ).makePlan(for: ManagedApp.preview())
        let offer = ManagedUpdateOffer(
            availability: .updateAvailable,
            currentVersion: "1.0",
            availableVersion: "2.0",
            feedURL: URL(string: "https://example.com/appcast.xml"),
            releaseNotesURL: nil,
            downloadURL: artifactURL
        )
        let service = ManagedSparkleArtifactService()

        let stagedArtifact = try await service.stageArtifact(for: offer, app: ManagedApp.preview(), in: plan.workspace)

        #expect(FileManager.default.fileExists(atPath: stagedArtifact.downloadedArtifactURL.path))
        #expect(FileManager.default.fileExists(atPath: stagedArtifact.stagedBundleURL.path))
        #expect(stagedArtifact.stagedBundleURL.pathExtension.lowercased() != "app")
        #expect(DiscoveryFixture.bundleVersion(at: stagedArtifact.stagedBundleURL) == "2.0")
    }

    @Test func zipArtifactStagesIntoWorkspace() async throws {
        let artifactURL = try DiscoveryFixture.makeUpdateArtifactZip(version: "2.0")
        let workspaceRootURL = try DiscoveryFixture.makeWorkspaceRoot()
        let plan = ManagedUpdatePlanner(
            workspaceRootURL: workspaceRootURL,
            uuidProvider: { UUID(uuidString: "00000000-0000-0000-0000-000000001112")! }
        ).makePlan(for: ManagedApp.preview())
        let offer = ManagedUpdateOffer(
            availability: .updateAvailable,
            currentVersion: "1.0",
            availableVersion: "2.0",
            feedURL: URL(string: "https://example.com/appcast.xml"),
            releaseNotesURL: nil,
            downloadURL: artifactURL
        )
        let service = ManagedSparkleArtifactService()

        let stagedArtifact = try await service.stageArtifact(for: offer, app: ManagedApp.preview(), in: plan.workspace)

        #expect(stagedArtifact.downloadedArtifactURL.pathExtension == "zip")
        #expect(FileManager.default.fileExists(atPath: stagedArtifact.stagedBundleURL.path))
        #expect(stagedArtifact.stagedBundleURL.pathExtension.lowercased() != "app")
        #expect(DiscoveryFixture.bundleVersion(at: stagedArtifact.stagedBundleURL) == "2.0")
    }

    @Test func managedExecutionReplacesRealBundleAndCapturesRecoveryPath() async throws {
        let fixture = try DiscoveryFixture.makeSparkleWholeAppSymlink(currentVersion: "1.0")
        let app = try await AppDiscoveryService().scanApplications(at: fixture.applicationsURL)[0]
        let plan = makePlan(for: app)
        let workspace = try ManagedUpdateWorkspaceService().prepareWorkspace(for: plan, app: app)
        let artifactURL = try DiscoveryFixture.makeUpdateArtifactZip(version: "2.0")
        let offer = ManagedUpdateOffer(
            availability: .updateAvailable,
            currentVersion: "1.0",
            availableVersion: "2.0",
            feedURL: URL(string: "https://example.com/appcast.xml"),
            releaseNotesURL: nil,
            downloadURL: artifactURL
        )
        let executor = ManagedSparkleExecutor()

        let receipt = try await executor.execute(app: app, plan: plan, workspace: workspace, offer: offer)

        #expect(receipt.installedBundleURL.path == app.realBundleURL.path)
        #expect(receipt.recoveryBundleURL.lastPathComponent == "\(app.realBundleURL.lastPathComponent).recovery")
        #expect(DiscoveryFixture.bundleVersion(at: app.realBundleURL) == "2.0")
        #expect(DiscoveryFixture.bundleVersion(at: receipt.recoveryBundleURL) == "1.0")
        #expect(receipt.installedVersion == "2.0")
    }

    @Test func rollbackRestoresOriginalBundleWhenReplacementFails() async throws {
        let fixture = try DiscoveryFixture.makeSparkleWholeAppSymlink(currentVersion: "1.0")
        let app = try await AppDiscoveryService().scanApplications(at: fixture.applicationsURL)[0]
        let plan = makePlan(for: app)
        _ = try ManagedUpdateWorkspaceService().prepareWorkspace(for: plan, app: app)
        let artifactURL = try DiscoveryFixture.makeUpdateArtifactApp(version: "2.0")
        let offer = ManagedUpdateOffer(
            availability: .updateAvailable,
            currentVersion: "1.0",
            availableVersion: "2.0",
            feedURL: URL(string: "https://example.com/appcast.xml"),
            releaseNotesURL: nil,
            downloadURL: artifactURL
        )
        let artifactService = ManagedSparkleArtifactService()
        let stagedArtifact = try await artifactService.stageArtifact(for: offer, app: app, in: plan.workspace)
        let moveCounter = MoveCounter()
        let installer = ManagedBundleInstaller(
            moveItem: { sourceURL, destinationURL in
                moveCounter.value += 1
                if moveCounter.value == 2 {
                    throw CocoaError(.fileWriteUnknown)
                }

                try FileManager.default.moveItem(at: sourceURL, to: destinationURL)
            }
        )

        do {
            _ = try await installer.install(stagedArtifact: stagedArtifact, for: app, workspace: plan.workspace)
            Issue.record("Expected replacement failure to trigger rollback")
        } catch let error as ManagedExecutionError {
            #expect(error == .replacementFailedWithRollback)
        }

        #expect(DiscoveryFixture.bundleVersion(at: app.realBundleURL) == "1.0")
    }

    private func makePlan(for app: ManagedApp) -> ManagedUpdatePlan {
        ManagedUpdatePlanner(
            workspaceRootURL: try! DiscoveryFixture.makeWorkspaceRoot(),
            uuidProvider: { UUID(uuidString: "00000000-0000-0000-0000-000000001113")! }
        ).makePlan(for: app)
    }
}

private final class MoveCounter: @unchecked Sendable {
    var value = 0
}
