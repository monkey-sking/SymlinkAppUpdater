import Foundation

struct SparkleAdapter {
    private let feedLocator: SparkleFeedLocator
    private let feedLoader: @Sendable (URL) async throws -> Data
    private let appcastParser: SparkleAppcastParser

    init(
        feedLocator: SparkleFeedLocator = SparkleFeedLocator(),
        feedLoader: @escaping @Sendable (URL) async throws -> Data = { try await URLSession.shared.data(from: $0).0 },
        appcastParser: SparkleAppcastParser = SparkleAppcastParser()
    ) {
        self.feedLocator = feedLocator
        self.feedLoader = feedLoader
        self.appcastParser = appcastParser
    }

    func updateOffer(for app: ManagedApp) async -> ManagedUpdateOffer {
        guard app.updaterFamily == .sparkle else {
            return ManagedUpdateOffer(
                availability: .unsupported,
                currentVersion: app.currentVersion,
                availableVersion: nil,
                feedURL: nil,
                releaseNotesURL: nil,
                downloadURL: nil
            )
        }

        guard let feedURL = feedLocator.feedURL(for: app) else {
            return ManagedUpdateOffer(
                availability: .unavailable,
                currentVersion: app.currentVersion,
                availableVersion: nil,
                feedURL: nil,
                releaseNotesURL: nil,
                downloadURL: nil
            )
        }

        do {
            let data = try await feedLoader(feedURL)
            let items = try appcastParser.parse(data: data)
            guard let latest = newestItem(in: items) else {
                return ManagedUpdateOffer(
                    availability: .unavailable,
                    currentVersion: app.currentVersion,
                    availableVersion: nil,
                    feedURL: feedURL,
                    releaseNotesURL: nil,
                    downloadURL: nil
                )
            }

            let availability = availability(currentVersion: app.currentVersion, latestItem: latest)
            return ManagedUpdateOffer(
                availability: availability,
                currentVersion: app.currentVersion,
                availableVersion: latest.shortVersion,
                feedURL: feedURL,
                releaseNotesURL: latest.releaseNotesURL,
                downloadURL: latest.downloadURL
            )
        } catch {
            return ManagedUpdateOffer(
                availability: .unavailable,
                currentVersion: app.currentVersion,
                availableVersion: nil,
                feedURL: feedURL,
                releaseNotesURL: nil,
                downloadURL: nil
            )
        }
    }

    private func newestItem(in items: [SparkleAppcastItem]) -> SparkleAppcastItem? {
        items.max { lhs, rhs in
            compareVersions(lhs.version, rhs.version) == .orderedAscending
        }
    }

    private func availability(currentVersion: String?, latestItem: SparkleAppcastItem) -> UpdateAvailability {
        guard let currentVersion else {
            return .updateAvailable
        }

        return compareVersions(currentVersion, latestItem.shortVersion) == .orderedAscending
            ? .updateAvailable
            : .upToDate
    }

    private func compareVersions(_ lhs: String, _ rhs: String) -> ComparisonResult {
        lhs.compare(rhs, options: [.numeric, .caseInsensitive])
    }
}
