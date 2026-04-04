import Testing
@testable import SymlinkAppUpdater

@MainActor
struct LayoutGuardTests {
    @Test func immutableTargetBlocksUpdate() async {
        let app = ManagedApp.preview(
            updaterFamily: .sparkle,
            blockers: [.lockedByImmutableFlag]
        )

        let result = await LayoutGuard().preflight(app: app)

        #expect(result.status == .blocked)
        #expect(result.userFacingReason == "This app is currently locked and can't be updated safely.")
    }

    @Test func writableSparkleAppBecomesReadyForReview() async {
        let app = ManagedApp.preview(
            updaterFamily: .sparkle,
            blockers: []
        )

        let result = await LayoutGuard().preflight(app: app)

        #expect(result.status == .readyForReview)
    }
}
