@MainActor
struct LayoutGuard {
    func preflight(app: ManagedApp) -> PreflightResult {
        if app.blockers.contains(.lockedByImmutableFlag) {
            return PreflightResult(
                status: .blocked,
                userFacingReason: "This app is currently locked and can't be updated safely."
            )
        }

        if app.blockers.contains(.realBundleMissing) {
            return PreflightResult(
                status: .blocked,
                userFacingReason: "The app's external-drive copy can't be found right now."
            )
        }

        if app.blockers.contains(.realBundleNotWritable) {
            return PreflightResult(
                status: .blocked,
                userFacingReason: "Your external drive isn't writable for this app right now."
            )
        }

        if app.updaterFamily == .sparkle {
            return PreflightResult(
                status: .readyForReview,
                userFacingReason: "A supported update is ready to review."
            )
        }

        return PreflightResult(
            status: .blocked,
            userFacingReason: "This app's update system isn't supported yet."
        )
    }
}
