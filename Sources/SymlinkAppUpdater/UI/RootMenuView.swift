import SwiftUI

struct RootMenuView: View {
    @Bindable var store: AppStore
    @State private var columnVisibility = NavigationSplitViewVisibility.all

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            List(selection: $store.selectedAppID) {
                Section(header: Text("Statistics")) {
                    summaryRow(title: "Total Managed", value: "\(store.managedAppCount)", icon: "externaldrive", color: .blue)
                    summaryRow(title: "Auto-Update Ready", value: "\(store.supportedAppCount)", icon: "sparkle", color: .purple)
                    if store.attentionCount > 0 {
                        summaryRow(title: "Needs Attention", value: "\(store.attentionCount)", icon: "exclamationmark.triangle", color: .orange)
                    }
                }
                
                Section(header: Text("Managed Applications")) {
                    ForEach(store.managedApps) { app in
                        ManagedAppRowView(app: app, updateOffer: store.updateOffer(for: app))
                            .tag(app.id)
                    }
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 240, ideal: 280, max: 320)
            
            VStack(spacing: 0) {
                Divider()
                HStack {
                    Button(action: { store.refresh() }) {
                        Image(systemName: "arrow.clockwise")
                    }
                    .buttonStyle(.plain)
                    .help(Text("Refresh (Cmd+R)"))
                    
                    Button(action: { NSApplication.shared.terminate(nil) }) {
                        Image(systemName: "power")
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.red.opacity(0.7))
                    .help(Text("Quit (Cmd+Q)"))
                    
                    Spacer()
                    
                    Picker("", selection: $store.selectedLanguage) {
                        ForEach(AppLanguage.allCases) { lang in
                            Text(lang.displayName).tag(lang)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .frame(width: 100)
                    .controlSize(.small)
                    
                    if store.isScanning {
                        ProgressView().controlSize(.small)
                    } else if let lastRefresh = store.lastRefreshAt {
                        Text("\(lastRefresh, style: .time)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(10)
                .background(.ultraThinMaterial)
            }
        } detail: {
            if let selectedApp = store.selectedApp {
                AppDetailView(store: store, app: selectedApp)
                    .id(selectedApp.id)
            } else {
                ContentUnavailableView {
                    Label(LocalizedStringKey("Select an App"), systemImage: "sidebar.left")
                } description: {
                    Text("Choose an application from the sidebar to manage.")
                }
            }
        }
        .frame(minWidth: 800, minHeight: 520)
        .task {
            SessionArtifactSanitizer().sanitizeAsync()
            if store.managedApps.isEmpty { store.refresh() }
        }
    }

    private func summaryRow(title: LocalizedStringKey, value: String, icon: String, color: Color) -> some View {
        HStack {
            Label(title, systemImage: icon)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.body.monospacedDigit().bold())
                .foregroundStyle(color)
        }
    }
}
