import Foundation

struct SparkleFeedLocator {
    private let feedURLProvider: @Sendable (URL) -> URL?

    init(feedURLProvider: @escaping @Sendable (URL) -> URL? = SparkleFeedLocator.defaultFeedURLProvider) {
        self.feedURLProvider = feedURLProvider
    }

    func feedURL(for app: ManagedApp) -> URL? {
        app.feedURL ?? feedURLProvider(app.realBundleURL)
    }

    private static func defaultFeedURLProvider(bundleURL: URL) -> URL? {
        let infoPlistURL = bundleURL.appendingPathComponent("Contents/Info.plist", isDirectory: false)
        guard
            let info = NSDictionary(contentsOf: infoPlistURL) as? [String: Any],
            let feedURLString = info["SUFeedURL"] as? String
        else {
            return nil
        }

        return URL(string: feedURLString)
    }
}
