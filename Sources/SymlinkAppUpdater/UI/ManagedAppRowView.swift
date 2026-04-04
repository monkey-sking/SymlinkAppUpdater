import SwiftUI

struct ManagedAppRowView: View {
    let app: ManagedApp
    let updateOffer: ManagedUpdateOffer?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Image(systemName: app.needsAttention ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(app.needsAttention ? .orange : .green)
                    .frame(width: 20)
                
                Text(app.displayName)
                    .font(.headline)
                    .lineLimit(1)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(LocalizedStringKey(app.installStatusLabel), bundle: .module)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                
                if let updateLabel = updateStatusLabel {
                    Text(LocalizedStringKey(updateLabel), bundle: .module)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(updateOffer != nil ? .blue : Color.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            updateOffer != nil ? .blue.opacity(0.1) : Color.clear,
                            in: RoundedRectangle(cornerRadius: 4)
                        )
                        .padding(.leading, -2) // Offset for label alignment
                }
            }
            .padding(.leading, 28)
        }
        .padding(.vertical, 6)
    }

    private var updateStatusLabel: String? {
        if let updateOffer {
            if let version = updateOffer.availableVersion {
                return "Update: \(version)"
            } else {
                return "Update Available"
            }
        }

        if app.updaterFamily == .sparkle {
            return "Auto-update supported"
        }

        return nil
    }
}
