import Foundation
import Testing
@testable import SymlinkAppUpdater

struct ManagedUpdateWorkspaceServiceTests {
    @Test func prepareWorkspaceCreatesDirectoriesAndSessionManifest() throws {
        let workspaceRootURL = try DiscoveryFixture.makeWorkspaceRoot()
        let planner = ManagedUpdatePlanner(
            workspaceRootURL: workspaceRootURL,
            uuidProvider: { UUID(uuidString: "00000000-0000-0000-0000-000000000456")! }
        )
        let app = ManagedApp.preview(currentVersion: "10.4")
        let plan = planner.makePlan(for: app)

        let workspace = try ManagedUpdateWorkspaceService().prepareWorkspace(for: plan, app: app)

        #expect(workspace.rootURL.path == plan.workspace.rootURL.path)
        #expect(FileManager.default.fileExists(atPath: workspace.rootURL.path))
        #expect(FileManager.default.fileExists(atPath: workspace.downloadsURL.path))
        #expect(FileManager.default.fileExists(atPath: workspace.stagingURL.path))
        #expect(FileManager.default.fileExists(atPath: workspace.recoveryURL.path))
        #expect(FileManager.default.fileExists(atPath: workspace.manifestURL.path))

        let manifestData = try Data(contentsOf: workspace.manifestURL)
        let manifest = try JSONDecoder().decode(ManagedUpdatePlan.self, from: manifestData)
        #expect(manifest.expectedBundleURL.path == app.realBundleURL.path)
        #expect(manifest.workspace.rootURL.path == workspace.rootURL.path)
    }
}
