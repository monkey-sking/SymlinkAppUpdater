import Foundation
import Testing
@testable import SymlinkAppUpdater

struct ManagedUpdatePlannerTests {
    @Test func planBuildsFourUserFacingStepsAndStableWorkspacePaths() {
        let workspaceRootURL = URL(fileURLWithPath: "/tmp/SymlinkAppUpdaterTests", isDirectory: true)
        let planner = ManagedUpdatePlanner(
            workspaceRootURL: workspaceRootURL,
            uuidProvider: { UUID(uuidString: "00000000-0000-0000-0000-000000000123")! }
        )
        let app = ManagedApp.preview(currentVersion: "10.4")

        let plan = planner.makePlan(for: app)

        #expect(plan.expectedBundleURL.path == app.realBundleURL.path)
        #expect(plan.workspace.rootURL.path == "/tmp/SymlinkAppUpdaterTests/Preview App-00000000-0000-0000-0000-000000000123")
        #expect(plan.workspace.downloadsURL.path == "/tmp/SymlinkAppUpdaterTests/Preview App-00000000-0000-0000-0000-000000000123/downloads")
        #expect(plan.recoveryAvailable)
        #expect(plan.preservesExternalDrive)
        #expect(plan.steps.map(\.title) == [
            "Checking current install layout",
            "Preparing safe update",
            "Applying new version",
            "Verifying update result"
        ])

        #expect(plan.verificationGoals.map(\.title) == [
            "Updated version is confirmed",
            "The app entry still resolves correctly",
            "The app still lives outside Applications",
            "No unexpected local app copy remains"
        ])    }
}
