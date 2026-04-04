import SwiftUI

struct UpdateSessionView: View {
    let session: UpdateSession
    let app: ManagedApp

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            // Headline and status
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(LocalizedStringKey(session.headline))
                        .font(.headline)
                    
                    Spacer()
                    
                    if session.phase != .completed && session.phase != .blocked && session.phase != .readyForReview && session.phase != .handoffReady {
                        ProgressView()
                            .controlSize(.small)
                    }
                }
                
                if let detail = session.detailMessage {
                    // detailMessage can be a key like "Version %@ is ready..."
                    Text(LocalizedStringKey(detail))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                
                if let statusDetail = session.statusDetail {
                    // statusDetail can be a key like "Downloading..."
                    Text(LocalizedStringKey(statusDetail))
                        .font(.caption.monospaced())
                        .foregroundStyle(.blue)
                        .padding(.vertical, 4)
                        .padding(.horizontal, 8)
                        .background(.blue.opacity(0.1), in: RoundedRectangle(cornerRadius: 4))
                }
            }

            // Update Metadata / Plan (Combined list)
            VStack(spacing: 8) {
                if let updateOffer = session.updateOffer {
                    summaryLine("Target Version", value: updateOffer.availableVersion ?? "v?")
                }
                if let plan = session.plan {
                    summaryLine("Rollback Support", value: plan.recoveryAvailable ? "Yes" : "No")
                    summaryLine("External Location", value: plan.expectedBundleURL.path, isMono: true)
                }
            }
            .padding(12)
            .background(.quaternary.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))

            // Managed Stages
            if !session.stageSteps.isEmpty {
                DisclosureGroup {
                    VStack(alignment: .leading, spacing: 16) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("STAGES")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.secondary)
                            
                            VStack(alignment: .leading, spacing: 0) {
                                ForEach(Array(session.stageSteps.enumerated()), id: \.element.id) { index, step in
                                    stageRow(step, isLast: index == session.stageSteps.count - 1)
                                }
                            }
                        }

                        // Verification
                        if let report = session.verificationReport {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("VERIFICATION")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(.secondary)
                                
                                ForEach(report.checks) { check in
                                    HStack(spacing: 8) {
                                        Image(systemName: verificationSymbol(for: check.state))
                                            .foregroundStyle(color(for: check.state))
                                            .font(.system(size: 12, weight: .bold))
                                        Text(LocalizedStringKey(check.title))
                                            .font(.subheadline)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.top, 8)
                } label: {
                    Text("Show Advanced Details")
                }
                .font(.caption.bold())
                .foregroundStyle(.secondary)
                .accentColor(.secondary)
            }
        }
        .padding(16)
        .background(.quaternary.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.quaternary, lineWidth: 1))
    }

    private func summaryLine(_ title: LocalizedStringKey, value: String, isMono: Bool = false) -> some View {
        HStack {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            if isMono {
                Text(value)
                    .font(.caption.monospaced())
                    .lineLimit(1)
                    .truncationMode(.middle)
            } else {
                Text(LocalizedStringKey(value))
                    .font(.caption.bold())
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
    }

    private func stageRow(_ step: UpdateStep, isLast: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                ZStack {
                    Circle()
                        .fill(stepColor(for: step.state).opacity(0.2))
                        .frame(width: 16, height: 16)
                    
                    if step.state == .active {
                        ProgressView()
                            .controlSize(.mini)
                    } else if step.state == .completed {
                        Image(systemName: "checkmark")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.green)
                    } else if step.state == .blocked {
                        Image(systemName: "xmark")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.red)
                    }
                }
                
                if !isLast {
                    Rectangle()
                        .fill(.quaternary)
                        .frame(width: 1)
                        .frame(maxHeight: .infinity)
                }
            }
            
            VStack(alignment: .leading, spacing: 2) {
                Text(LocalizedStringKey(step.title))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(step.state == .pending ? .secondary : .primary)
                Text(LocalizedStringKey(step.detail))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 8)
            }
        }
    }

    private func stepColor(for state: UpdateStepState) -> Color {
        switch state {
        case .pending: .secondary
        case .active: .blue
        case .completed: .green
        case .blocked: .orange
        }
    }

    private func verificationSymbol(for state: VerificationState) -> String {
        switch state {
        case .pending: "circle"
        case .passed: "checkmark.circle.fill"
        case .failed: "xmark.circle.fill"
        }
    }

    private func color(for state: VerificationState) -> Color {
        switch state {
        case .pending: .secondary
        case .passed: .green
        case .failed: .orange
        }
    }
}
