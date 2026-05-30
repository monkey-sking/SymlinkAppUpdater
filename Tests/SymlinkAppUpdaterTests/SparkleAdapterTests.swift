import Foundation
import Testing
@testable import SymlinkAppUpdater

@MainActor
struct SparkleAdapterTests {
    @Test func missingFeedURLReturnsUnavailableOffer() async {
        let app = ManagedApp.preview(updaterFamily: .sparkle, feedURL: nil)
        let adapter = SparkleAdapter(
            feedLocator: SparkleFeedLocator(feedURLProvider: { _ in nil }),
            feedLoader: { _ in Data() }
        )

        let offer = await adapter.updateOffer(for: app)

        #expect(offer.availability == .unavailable)
        #expect(offer.availableVersion == nil)
    }

    @Test func parsesNewestAvailableVersionFromAppcast() async throws {
        let fixture = try DiscoveryFixture.makeSparkleWholeAppSymlink(currentVersion: "1.0")
        let app = try await AppDiscoveryService().scanApplications(at: fixture.applicationsURL)[0]
        let adapter = SparkleAdapter(
            feedLoader: { _ in
                DiscoveryFixture.makeSparkleAppcastData(items: [
                    .init(version: "200", shortVersion: "2.0", url: "https://example.com/Sample-2.0.zip"),
                    .init(version: "150", shortVersion: "1.5", url: "https://example.com/Sample-1.5.zip")
                ])
            }
        )

        let offer = await adapter.updateOffer(for: app)

        #expect(offer.availability == .updateAvailable)
        #expect(offer.currentVersion == "1.0")
        #expect(offer.availableVersion == "2.0")
        #expect(offer.downloadURL?.absoluteString == "https://example.com/Sample-2.0.zip")
    }

    @Test func currentVersionMatchingLatestIsUpToDate() async throws {
        let fixture = try DiscoveryFixture.makeSparkleWholeAppSymlink(currentVersion: "2.0")
        let app = try await AppDiscoveryService().scanApplications(at: fixture.applicationsURL)[0]
        let adapter = SparkleAdapter(
            feedLoader: { _ in
                DiscoveryFixture.makeSparkleAppcastData(items: [
                    .init(version: "200", shortVersion: "2.0", url: "https://example.com/Sample-2.0.zip")
                ])
            }
        )

        let offer = await adapter.updateOffer(for: app)

        #expect(offer.availability == .upToDate)
        #expect(offer.availableVersion == "2.0")
    }
}
