import Foundation
import OSLog

@MainActor
struct UpdateSessionCoordinator {
    private let layoutGuard: LayoutGuard
    private let planner: ManagedUpdatePlanner
    private let workspaceService: ManagedUpdateWorkspaceService
    private let verifier: ManagedUpdateVerifier
    private let sparkleAdapter: SparkleAdapter
    private let sparkleExecutor: ManagedSparkleExecutor
    private let squirrelAdapter: SquirrelAdapter
    private let squirrelExecutor: ManagedSquirrelExecutor
    private let driftClassifier: PostUpdateDriftClassifier
    private let repairService: PostUpdateRepairService

    init(layoutGuard: LayoutGuard = LayoutGuard()) {
        self.layoutGuard = layoutGuard
        self.planner = ManagedUpdatePlanner()
        self.workspaceService = ManagedUpdateWorkspaceService()
        self.verifier = ManagedUpdateVerifier()
        self.sparkleAdapter = SparkleAdapter()
        self.sparkleExecutor = ManagedSparkleExecutor()
        self.squirrelAdapter = SquirrelAdapter()
        self.squirrelExecutor = ManagedSquirrelExecutor()
        self.driftClassifier = PostUpdateDriftClassifier()
        self.repairService = PostUpdateRepairService()
    }

    init(
        layoutGuard: LayoutGuard = LayoutGuard(),
        planner: ManagedUpdatePlanner,
        workspaceService: ManagedUpdateWorkspaceService = ManagedUpdateWorkspaceService(),
        verifier: ManagedUpdateVerifier = ManagedUpdateVerifier(),
        sparkleAdapter: SparkleAdapter = SparkleAdapter(),
        sparkleExecutor: ManagedSparkleExecutor = ManagedSparkleExecutor(),
        squirrelAdapter: SquirrelAdapter = SquirrelAdapter(),
        squirrelExecutor: ManagedSquirrelExecutor = ManagedSquirrelExecutor(),
        driftClassifier: PostUpdateDriftClassifier = PostUpdateDriftClassifier(),
        repairService: PostUpdateRepairService = PostUpdateRepairService()
    ) {
        self.layoutGuard = layoutGuard
        self.planner = planner
        self.workspaceService = workspaceService
        self.verifier = verifier
        self.sparkleAdapter = sparkleAdapter
        self.sparkleExecutor = sparkleExecutor
        self.squirrelAdapter = squirrelAdapter
        self.squirrelExecutor = squirrelExecutor
        self.driftClassifier = driftClassifier
        self.repairService = repairService
    }

    private func getUpdateOffer(for app: ManagedApp) async -> ManagedUpdateOffer {
        switch app.updaterFamily {
        case .sparkle:
            return await sparkleAdapter.updateOffer(for: app)
        case .squirrel:
            return squirrelAdapter.updateOffer(for: app)
        case .unsupported:
            return ManagedUpdateOffer(availability: .unavailable, currentVersion: app.currentVersion, availableVersion: nil, feedURL: nil, releaseNotesURL: nil, downloadURL: nil)
        }
    }

    private func executeUpdate(
        app: ManagedApp,
        plan: ManagedUpdatePlan,
        workspace: ManagedUpdateWorkspace,
        offer: ManagedUpdateOffer,
        onProgress: (@Sendable (String) -> Void)? = nil
    ) async throws -> ManagedInstallReceipt {
        switch app.updaterFamily {
        case .sparkle:
            return try await sparkleExecutor.execute(app: app, plan: plan, workspace: workspace, offer: offer, onProgress: onProgress)
        case .squirrel:
            return try await squirrelExecutor.execute(app: app, plan: plan, workspace: workspace, offer: offer, onProgress: onProgress)
        case .unsupported:
            throw ManagedExecutionError.unsupportedArtifactType("unsupported")
        }
    }

    func prepareSession(for app: ManagedApp, locale: Locale = .current) async -> UpdateSession {
        let preflight = layoutGuard.preflight(app: app)

        switch preflight.status {
        case .readyForReview:
            let plan = planner.makePlan(for: app)
            let updateOffer = await getUpdateOffer(for: app)
            return UpdateSession.preview(
                phase: .readyForReview,
                outcome: .idle,
                headline: "Review update plan",
                detailMessage: updateOffer.summary,
                plan: plan,
                verificationReport: verifier.verify(app: app),
                updateOffer: updateOffer
            )
        case .blocked:
            return UpdateSession.preview(
                phase: .blocked,
                outcome: .blocked(reason: preflight.userFacingReason),
                headline: "Can't update safely right now",
                detailMessage: preflight.userFacingReason
            )
        }
    }

    func prepareWorkspace(for app: ManagedApp, locale: Locale = .current) async throws -> UpdateSession {
        let preflight = layoutGuard.preflight(app: app)
        guard preflight.status == .readyForReview else {
            return UpdateSession.preview(
                phase: .blocked,
                outcome: .blocked(reason: preflight.userFacingReason),
                headline: "Can't update safely right now",
                detailMessage: preflight.userFacingReason
            )
        }

        let plan = planner.makePlan(for: app)
        let workspace = try workspaceService.prepareWorkspace(for: plan, app: app)
        let updateOffer = await getUpdateOffer(for: app)

        return UpdateSession.preview(
            phase: .handoffReady,
            outcome: .idle,
            headline: "Ready for managed install",
            detailMessage: handoffMessage(for: updateOffer),
            plan: plan,
            verificationReport: verifier.verify(app: app),
            workspace: workspace,
            updateOffer: updateOffer
        )
    }

    func executeManagedUpdate(for app: ManagedApp, locale: Locale = .current, onProgress: (@MainActor (String) -> Void)? = nil) async throws -> UpdateSession {
        let preflight = layoutGuard.preflight(app: app)
        guard preflight.status == .readyForReview else {
            return UpdateSession.preview(
                phase: .blocked,
                outcome: .blocked(reason: preflight.userFacingReason),
                headline: "Can't update safely right now",
                detailMessage: preflight.userFacingReason
            )
        }

        let plan = planner.makePlan(for: app)
        let workspace = try workspaceService.prepareWorkspace(for: plan, app: app)
        let updateOffer = await getUpdateOffer(for: app)

        do {
            let receipt = try await executeUpdate(
                app: app,
                plan: plan,
                workspace: workspace,
                offer: updateOffer,
                onProgress: { message in
                    Task { @MainActor in
                        onProgress?(message)
                    }
                }
            )

            let verificationReport: VerificationReport
            if let expectedVersion = updateOffer.availableVersion {
                verificationReport = verifier.verifyInstalledUpdate(app: app, expectedVersion: expectedVersion)
            } else {
                verificationReport = verifier.verify(app: app)
            }

            guard verificationReport.status == .passed else {
                let repairAction = driftClassifier.classify(app: app, verificationReport: verificationReport)
                guard repairAction != .unsupported else {
                    cleanupWorkspace(workspace)
                    return UpdateSession.preview(
                        phase: .blocked,
                        outcome: .failed(reason: verificationReport.summary),
                        headline: "Update couldn't be completed",
                        detailMessage: verificationReport.summary,
                        plan: plan,
                        verificationReport: verificationReport,
                        workspace: workspace,
                        updateOffer: updateOffer
                    )
                }

                _ = try repairService.repair(
                    app: app,
                    action: repairAction,
                    workspace: workspace
                )

                let repairedVerificationReport: VerificationReport
                if let expectedVersion = updateOffer.availableVersion {
                    repairedVerificationReport = verifier.verifyInstalledUpdate(
                        app: app,
                        expectedVersion: expectedVersion
                    )
                } else {
                    repairedVerificationReport = verifier.verify(app: app)
                }

                guard repairedVerificationReport.status == .passed else {
                    cleanupWorkspace(workspace)
                    return UpdateSession.preview(
                        phase: .blocked,
                        outcome: .failed(reason: repairedVerificationReport.summary),
                        headline: "Update couldn't be completed",
                        detailMessage: "The update finished, but the Applications entry still needs repair.",
                        plan: plan,
                        verificationReport: repairedVerificationReport,
                        workspace: workspace,
                        updateOffer: updateOffer
                    )
                }

                cleanupWorkspace(workspace)
                return UpdateSession.preview(
                    phase: .completed,
                    outcome: .completed(installedVersion: receipt.installedVersion),
                    headline: "Update completed and entry repaired",
                    detailMessage: repairedSuccessMessage(for: receipt),
                    plan: plan,
                    verificationReport: repairedVerificationReport,
                    workspace: workspace,
                    updateOffer: updateOffer
                )
            }

            cleanupWorkspace(workspace)
            return UpdateSession.preview(
                phase: .completed,
                outcome: .completed(installedVersion: receipt.installedVersion),
                headline: "Update completed",
                detailMessage: successMessage(for: receipt),
                plan: plan,
                verificationReport: verificationReport,
                workspace: workspace,
                updateOffer: updateOffer
            )
        } catch let error as ManagedExecutionError {
            cleanupWorkspace(workspace)
            return UpdateSession.preview(
                phase: .blocked,
                outcome: .failed(reason: error.userFacingDescription),
                headline: "Update couldn't be completed",
                detailMessage: error.userFacingDescription,
                plan: plan,
                verificationReport: verifier.verify(app: app),
                workspace: workspace,
                updateOffer: updateOffer
            )
        }
    }

    private func cleanupWorkspace(_ workspace: ManagedUpdateWorkspace) {
        do {
            try FileManager.default.removeItem(at: workspace.rootURL)
            Logger.session.info("Cleaned up session workspace: \(workspace.rootURL.path)")
        } catch {
            Logger.session.error("Failed to clean up session workspace: \(error.localizedDescription)")
        }
    }

    private func handoffMessage(for updateOffer: ManagedUpdateOffer) -> String {
        if let availableVersion = updateOffer.availableVersion, updateOffer.availability == .updateAvailable {
            // Return raw key with placeholder for View to format
            return "Version \(availableVersion) is ready. The managed workspace is prepared for controlled installation."
        }

        return "The managed workspace is prepared for controlled installation."
    }

    private func successMessage(for receipt: ManagedInstallReceipt) -> String {
        if let installedVersion = receipt.installedVersion {
            return "Version \(installedVersion) was installed and the managed layout still checks out."
        }

        return "The update was installed and the managed layout still checks out."
    }

    private func repairedSuccessMessage(for receipt: ManagedInstallReceipt) -> String {
        return "The update finished and the Applications entry was restored automatically."
    }
}
