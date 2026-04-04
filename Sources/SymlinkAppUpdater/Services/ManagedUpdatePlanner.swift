import Foundation

struct ManagedUpdatePlanner {
    private let workspaceRootURL: URL
    private let uuidProvider: @Sendable () -> UUID

    init(
        workspaceRootURL: URL = ManagedUpdatePlanner.defaultWorkspaceRootURL(),
        uuidProvider: @escaping @Sendable () -> UUID = UUID.init
    ) {
        self.workspaceRootURL = workspaceRootURL
        self.uuidProvider = uuidProvider
    }

    func makePlan(for app: ManagedApp) -> ManagedUpdatePlan {
        let sessionFolderName = "\(sanitizedName(for: app.displayName))-\(uuidProvider().uuidString)"
        let rootURL = workspaceRootURL.appendingPathComponent(sessionFolderName, isDirectory: true)
        let workspace = ManagedUpdateWorkspace(
            rootURL: rootURL,
            downloadsURL: rootURL.appendingPathComponent("downloads", isDirectory: true),
            stagingURL: rootURL.appendingPathComponent("staging", isDirectory: true),
            recoveryURL: rootURL.appendingPathComponent("recovery", isDirectory: true),
            manifestURL: rootURL.appendingPathComponent("session.json", isDirectory: false),
            repairQuarantineURL: rootURL.appendingPathComponent("repair-quarantine", isDirectory: true)
        )

        return ManagedUpdatePlan(
            expectedBundleURL: app.realBundleURL,
            workspace: workspace,
            steps: [
                UpdateStep(
                    id: "check-layout",
                    title: String(localized: "Checking current install layout"),
                    detail: String(localized: "Confirm the current external-drive setup is still intact before any update work begins."),
                    state: .pending
                ),
                UpdateStep(
                    id: "prepare-safe-update",
                    title: String(localized: "Preparing safe update"),
                    detail: String(localized: "Create a managed workspace and a recovery path before controlled installation begins."),
                    state: .pending
                ),
                UpdateStep(
                    id: "apply-new-version",
                    title: String(localized: "Applying new version"),
                    detail: String(localized: "Install the new version into the managed path without breaking the existing external-drive setup."),
                    state: .pending
                ),
                UpdateStep(
                    id: "verify-result",
                    title: String(localized: "Verifying update result"),
                    detail: String(localized: "Check that the updated app still lives outside Applications and the managed entry still resolves correctly."),
                    state: .pending
                )
            ],
            verificationGoals: [
                VerificationCheck(
                    id: "confirm-version",
                    title: String(localized: "Updated version is confirmed"),
                    detail: String(localized: "The final app version should match the version the updater offered."),
                    state: .pending
                ),
                VerificationCheck(
                    id: "entry-resolves",
                    title: String(localized: "The app entry still resolves correctly"),
                    detail: String(localized: "The item in Applications should still point to the expected managed app."),
                    state: .pending
                ),
                VerificationCheck(
                    id: "stays-outside-applications",
                    title: String(localized: "The app still lives outside Applications"),
                    detail: String(localized: "The real app should remain outside the Applications folder after the update."),
                    state: .pending
                ),
                VerificationCheck(
                    id: "no-local-copy",
                    title: String(localized: "No unexpected local app copy remains"),
                    detail: String(localized: "The update should not leave behind a second local app where the managed entry used to be."),
                    state: .pending
                )
            ],
            preservesExternalDrive: true,
            recoveryAvailable: true
        )
    }

    private func sanitizedName(for displayName: String) -> String {
        let disallowedCharacters = CharacterSet(charactersIn: "/:\\\n\r\t")
        let parts = displayName.components(separatedBy: disallowedCharacters).filter { !$0.isEmpty }
        return parts.isEmpty ? "ManagedApp" : parts.joined(separator: "-")
    }

    private static func defaultWorkspaceRootURL() -> URL {
        let baseURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return baseURL.appendingPathComponent("SymlinkAppUpdater/Sessions", isDirectory: true)
    }
}
