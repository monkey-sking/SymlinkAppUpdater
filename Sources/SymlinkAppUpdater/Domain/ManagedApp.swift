import Foundation

struct ManagedApp: Identifiable, Codable, Equatable, Sendable {
    let id: String
    let displayName: String
    let entryURL: URL
    let realBundleURL: URL
    let layout: AppLayout
    let updaterFamily: UpdaterFamily
    let blockers: [AppBlocker]
    let currentVersion: String?
    let feedURL: URL?

    var installStatusLabel: String {
        blockers.isEmpty ? layout.userFacingLabel : "Layout issue"
    }

    var needsAttention: Bool {
        !blockers.isEmpty || updaterFamily == .unsupported
    }

    var bundleLocationSummary: String {
        realBundleURL.path
    }

    static func preview(
        updaterFamily: UpdaterFamily = .sparkle,
        blockers: [AppBlocker] = [],
        currentVersion: String? = "1.0",
        feedURL: URL? = URL(string: "https://example.com/appcast.xml")
    ) -> ManagedApp {
        ManagedApp(
            id: "preview-app",
            displayName: "Preview App",
            entryURL: URL(fileURLWithPath: "/Applications/Preview App.app"),
            realBundleURL: URL(fileURLWithPath: "/Volumes/External/Preview App.app"),
            layout: .wholeAppSymlink,
            updaterFamily: updaterFamily,
            blockers: blockers,
            currentVersion: currentVersion,
            feedURL: feedURL
        )
    }
}
