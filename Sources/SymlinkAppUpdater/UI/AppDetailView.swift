import SwiftUI

struct AppDetailView: View {
    @Bindable var store: AppStore
    let app: ManagedApp

    private var preflight: PreflightResult { store.preflight(for: app) }
    private var updateOffer: ManagedUpdateOffer? { store.updateOffer(for: app) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // Title Section
                HStack(alignment: .lastTextBaseline, spacing: 12) {
                    Text(app.displayName)
                        .font(.title.bold())
                    Text(app.currentVersion ?? "v?")
                        .font(.headline.monospaced())
                        .foregroundStyle(.secondary)
                    Spacer()
                }

                // Status Matrix
                VStack(spacing: 1) {
                    statusRow(title: "Installation Setup", value: LocalizedStringKey(app.installStatusLabel), color: app.needsAttention ? .orange : .blue)
                    Divider()
                    statusRow(title: "Updater Support", value: LocalizedStringKey(app.updaterFamily.userFacingLabel))
                    Divider()
                    statusRow(title: "Update Status", value: updateStatusKey, color: updateOffer != nil ? .green : .secondary)
                }
                .background(.quaternary.opacity(0.2), in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.quaternary, lineWidth: 1))

                // Update Session Area
                VStack(alignment: .leading, spacing: 12) {
                    Text("MANAGED UPDATE")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)

                    if let session = store.session(for: app) {
                        UpdateSessionView(session: session, app: app)
                        
                        // Action bar inside session context
                        HStack(spacing: 12) {
                            if app.blockers.contains(.lockedByImmutableFlag) {
                                Button(action: { store.unlock(app: app) }) {
                                    Label(LocalizedStringKey("Unlock Application"), systemImage: "lock.open.fill")
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(.blue)
                            } else {
                                if session.phase != .completed && session.phase != .applying && session.phase != .preparing {
                                    Button(action: { store.startManagedUpdate(for: app) }) {
                                        if let version = updateOffer?.availableVersion {
                                            Label(LocalizedStringKey("Update to v\(version)"), systemImage: "arrow.down.circle.fill")
                                        } else {
                                            Label(LocalizedStringKey("Update Now"), systemImage: "arrow.down.circle.fill")
                                        }
                                    }
                                    .buttonStyle(.borderedProminent)
                                }
                            }

                            if session.phase == .completed {
                                Label(LocalizedStringKey("Update Successful"), systemImage: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                            }

                            Spacer()
                            
                            Button(action: { store.clearSession() }) {
                                Label(LocalizedStringKey("Clear"), systemImage: "xmark.circle")
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(.secondary)
                        }
                        .padding(.top, 8)
                    } else {
                        VStack(alignment: .leading, spacing: 16) {
                            if app.blockers.contains(.lockedByImmutableFlag) {
                                VStack(alignment: .leading, spacing: 8) {
                                    Label(LocalizedStringKey("App Locked"), systemImage: "lock.fill")
                                        .foregroundStyle(.orange)
                                        .font(.headline)
                                    Text("This application is locked by the system. We need your permission to unlock it before updating.")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    
                                    Button(action: { store.unlock(app: app) }) {
                                        Label(LocalizedStringKey("Unlock Now"), systemImage: "lock.open.fill")
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .tint(.blue)
                                }
                            } else if app.blockers.contains(.symlinkReplacedByRealApp) {
                                VStack(alignment: .leading, spacing: 8) {
                                    Label(LocalizedStringKey("Self-Update Detected"), systemImage: "arrow.triangle.2.circlepath")
                                        .foregroundStyle(.orange)
                                        .font(.headline)
                                    Text("This app updated itself and is now taking up space on your internal drive. Move it back to the external drive to restore your setup.")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    
                                    Button(action: { store.repair(app: app) }) {
                                        Label(LocalizedStringKey("Move to External Drive"), systemImage: "externaldrive.badge.arrow.up")
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .tint(.orange)
                                }
                            } else if preflight.status == .blocked {
                                Label(LocalizedStringKey(preflight.userFacingReason), systemImage: "exclamationmark.triangle.fill")
                                    .foregroundStyle(.orange)
                                    .font(.subheadline)
                            } else {
                                Text(updateOffer?.availableVersion != nil ? LocalizedStringKey("A new version is ready to be installed safely.") : LocalizedStringKey("Check for updates and install them safely."))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            
                            if !app.blockers.contains(.lockedByImmutableFlag) && !app.blockers.contains(.symlinkReplacedByRealApp) {
                                Button(action: { store.startManagedUpdate(for: app) }) {
                                    if let version = updateOffer?.availableVersion {
                                        Label(LocalizedStringKey("Update to v\(version)"), systemImage: "arrow.down.circle.fill")
                                            .padding(.horizontal, 4)
                                            .padding(.vertical, 2)
                                    } else {
                                        Label(LocalizedStringKey("Update Now"), systemImage: "arrow.down.circle.fill")
                                            .padding(.horizontal, 4)
                                            .padding(.vertical, 2)
                                    }
                                }
                                .buttonStyle(.borderedProminent)
                                .disabled(preflight.status == .blocked)
                            }
                        }
                        .padding(20)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.quaternary.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))
                    }
                }

                // Locations
                VStack(alignment: .leading, spacing: 8) {
                    Text("LOCATION")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                    Text(app.bundleLocationSummary)
                        .font(.caption.monospaced())
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.quaternary.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
                        .textSelection(.enabled)
                }
            }
            .padding(24)
        }
    }

    private func statusRow(title: LocalizedStringKey, value: LocalizedStringKey, color: Color = .primary) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .bold()
                .foregroundStyle(color)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private var updateStatusKey: LocalizedStringKey {
        if let offer = updateOffer {
            return LocalizedStringKey(offer.statusLabel)
        }
        return LocalizedStringKey(defaultUpdateStatus)
    }

    private var defaultUpdateStatus: String {
        app.updaterFamily == .sparkle ? "Checking..." : "Manual"
    }
}
