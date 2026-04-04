import Testing
@testable import SymlinkAppUpdater

struct AppLayoutTests {
    @Test func wholeAppSymlinkSummaryUsesFriendlyLabel() {
        #expect(AppLayout.wholeAppSymlink.userFacingLabel == "Managed on external drive")
    }

    @Test func shellContentsSymlinkPreservesFriendlyLabel() {
        #expect(AppLayout.shellWithSymlinkedContents.userFacingLabel == "Managed on external drive")
    }

    @Test func blockedSessionStatusShowsNeedsAttentionTone() {
        let session = UpdateSession.preview(
            phase: .blocked,
            outcome: .blocked(reason: "App is currently locked")
        )

        #expect(session.userFacingStatus == "Needs attention")
    }
}
