import Foundation
import Testing
@testable import SymlinkAppUpdater

@MainActor
struct PostUpdateRepairTests {
    @Test func workspaceExposesRepairQuarantineLocation() throws {
        let workspaceRootURL = try DiscoveryFixture.makeWorkspaceRoot()
        let plan = ManagedUpdatePlanner(
            workspaceRootURL: workspaceRootURL,
            uuidProvider: { UUID(uuidString: "00000000-0000-0000-0000-000000002001")! }
        ).makePlan(for: ManagedApp.preview())

        #expect(plan.workspace.repairQuarantineURL.lastPathComponent == "repair-quarantine")
    }

    @Test func classifierDetectsWholeAppReplacementDrift() throws {
        let fixture = try DiscoveryFixture.makeUnexpectedLocalReplacement()
        let app = ManagedApp(
            id: fixture.entryURL.path,
            displayName: "Sample",
            entryURL: fixture.entryURL,
            realBundleURL: fixture.realBundleURL,
            layout: .wholeAppSymlink,
            updaterFamily: .sparkle,
            blockers: [],
            currentVersion: "2.0",
            feedURL: URL(string: "https://example.com/appcast.xml")
        )
        let report = ManagedUpdateVerifier().verify(app: app)

        let action = PostUpdateDriftClassifier().classify(app: app, verificationReport: report)

        #expect(action == .replaceWholeAppEntryWithSymlink)
    }

    @Test func classifierDetectsWrongContentsTarget() throws {
        let fixture = try DiscoveryFixture.makeShellContentsWrongTarget()
        let app = ManagedApp(
            id: fixture.entryURL.path,
            displayName: "Sample",
            entryURL: fixture.entryURL,
            realBundleURL: fixture.realBundleURL,
            layout: .shellWithSymlinkedContents,
            updaterFamily: .sparkle,
            blockers: [],
            currentVersion: "2.0",
            feedURL: URL(string: "https://example.com/appcast.xml")
        )
        let report = ManagedUpdateVerifier().verify(app: app)

        let action = PostUpdateDriftClassifier().classify(app: app, verificationReport: report)

        #expect(action == .retargetContentsSymlink)
    }

    @Test func classifierLeavesVersionMismatchUnsupported() async throws {
        let fixture = try DiscoveryFixture.makeSparkleWholeAppSymlink(currentVersion: "1.0")
        let app = try await AppDiscoveryService().scanApplications(at: fixture.applicationsURL)[0]
        let report = ManagedUpdateVerifier().verifyInstalledUpdate(app: app, expectedVersion: "2.0")

        let action = PostUpdateDriftClassifier().classify(app: app, verificationReport: report)

        #expect(action == .unsupported)
    }

    @Test func repairRestoresWholeAppSymlinkAndQuarantinesLocalCopy() throws {
        let fixture = try DiscoveryFixture.makeUnexpectedLocalReplacement()
        let app = ManagedApp(
            id: fixture.entryURL.path,
            displayName: "Sample",
            entryURL: fixture.entryURL,
            realBundleURL: fixture.realBundleURL,
            layout: .wholeAppSymlink,
            updaterFamily: .sparkle,
            blockers: [],
            currentVersion: "2.0",
            feedURL: URL(string: "https://example.com/appcast.xml")
        )
        let workspace = ManagedUpdatePlanner(
            workspaceRootURL: try DiscoveryFixture.makeWorkspaceRoot(),
            uuidProvider: { UUID(uuidString: "00000000-0000-0000-0000-000000002101")! }
        ).makePlan(for: app).workspace

        let receipt = try PostUpdateRepairService().repair(
            app: app,
            action: .replaceWholeAppEntryWithSymlink,
            workspace: workspace
        )
        let entryTargetPath = try FileManager.default.destinationOfSymbolicLink(atPath: app.entryURL.path)

        #expect(receipt.action == .replaceWholeAppEntryWithSymlink)
        #expect(entryTargetPath == app.realBundleURL.path)
        #expect(receipt.quarantinedItemURL?.deletingLastPathComponent() == workspace.repairQuarantineURL)
    }

    @Test func repairRestoresContentsSymlinkAndKeepsOuterShell() throws {
        let fixture = try DiscoveryFixture.makeShellContentsLocalReplacement()
        let app = ManagedApp(
            id: fixture.entryURL.path,
            displayName: "Sample",
            entryURL: fixture.entryURL,
            realBundleURL: fixture.realBundleURL,
            layout: .shellWithSymlinkedContents,
            updaterFamily: .sparkle,
            blockers: [],
            currentVersion: "2.0",
            feedURL: URL(string: "https://example.com/appcast.xml")
        )
        let workspace = ManagedUpdatePlanner(
            workspaceRootURL: try DiscoveryFixture.makeWorkspaceRoot(),
            uuidProvider: { UUID(uuidString: "00000000-0000-0000-0000-000000002102")! }
        ).makePlan(for: app).workspace

        _ = try PostUpdateRepairService().repair(
            app: app,
            action: .replaceContentsEntryWithSymlink,
            workspace: workspace
        )

        let contentsURL = app.entryURL.appendingPathComponent("Contents", isDirectory: true)
        #expect(FileManager.default.fileExists(atPath: app.entryURL.path))
        #expect((try? FileManager.default.destinationOfSymbolicLink(atPath: contentsURL.path)) == app.realBundleURL.appendingPathComponent("Contents", isDirectory: true).path)
    }
}
