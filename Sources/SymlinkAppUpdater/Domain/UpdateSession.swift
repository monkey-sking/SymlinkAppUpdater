import Foundation

struct UpdateSession: Identifiable, Equatable, Sendable {
    let id: UUID
    var phase: UpdatePhase
    var outcome: UpdateOutcome
    var headline: String
    var detailMessage: String?
    var statusDetail: String?
    let plan: ManagedUpdatePlan?
    let verificationReport: VerificationReport?
    let workspace: ManagedUpdateWorkspace?
    let updateOffer: ManagedUpdateOffer?

    var userFacingStatus: String {
        if case .failed = outcome {
            return "Failed"
        }

        return switch phase {
        case .blocked:
            "Needs attention"
        case .completed:
            "Completed"
        case .preparing:
            "Preparing safe workspace"
        case .handoffReady:
            "Ready to install"
        case .verifying:
            "Checking current layout"
        case .applying:
            "Installing update"
        case .readyForReview:
            "Needs confirmation"
        default:
            "In progress"
        }
    }

    var stageSteps: [UpdateStep] {
        guard let plan else {
            return []
        }

        let activeIndex: Int? = switch phase {
        case .readyForReview:
            0
        case .preparing:
            1
        case .handoffReady, .applying:
            2
        case .verifying, .completed:
            3
        case .blocked, .idle:
            nil
        }

        return plan.steps.enumerated().map { index, step in
            let state: UpdateStepState
            if phase == .blocked {
                state = .blocked
            } else if let activeIndex {
                if index < activeIndex {
                    state = .completed
                } else if index == activeIndex {
                    state = .active
                } else {
                    state = .pending
                }
            } else {
                state = .pending
            }

            return UpdateStep(
                id: step.id,
                title: step.title,
                detail: step.detail,
                state: state
            )
        }
    }

    static func preview(
        phase: UpdatePhase = .idle,
        outcome: UpdateOutcome = .idle,
        headline: String = "Preview",
        detailMessage: String? = nil,
        statusDetail: String? = nil,
        plan: ManagedUpdatePlan? = nil,
        verificationReport: VerificationReport? = nil,
        workspace: ManagedUpdateWorkspace? = nil,
        updateOffer: ManagedUpdateOffer? = nil
    ) -> UpdateSession {
        UpdateSession(
            id: UUID(),
            phase: phase,
            outcome: outcome,
            headline: headline,
            detailMessage: detailMessage,
            statusDetail: statusDetail,
            plan: plan,
            verificationReport: verificationReport,
            workspace: workspace,
            updateOffer: updateOffer
        )
    }
}
