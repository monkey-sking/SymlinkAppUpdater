import Foundation
import Testing
@testable import SymlinkAppUpdater

@MainActor
struct AppDiscoveryServiceTests {
    @Test func detectsWholeAppSymlinkLayout() async throws {
        let fixture = try DiscoveryFixture.makeWholeAppSymlink()
        let apps = try await AppDiscoveryService().scanApplications(at: fixture.applicationsURL)

        #expect(apps.count == 1)
        #expect(apps[0].layout == .wholeAppSymlink)
        #expect(apps[0].realBundleURL.standardizedFileURL.path == fixture.realBundleURL.standardizedFileURL.path)
        #expect(apps[0].currentVersion == "1.0")
    }

    @Test func detectsShellBundleWithSymlinkedContents() async throws {
        let fixture = try DiscoveryFixture.makeShellBundleWithSymlinkedContents()
        let apps = try await AppDiscoveryService().scanApplications(at: fixture.applicationsURL)

        #expect(apps.count == 1)
        #expect(apps[0].layout == .shellWithSymlinkedContents)
        #expect(apps[0].realBundleURL.standardizedFileURL.path == fixture.realBundleURL.standardizedFileURL.path)
    }

    @Test func detectsSparkleFromInfoPlist() throws {
        let bundleURL = try DiscoveryFixture.makeSparkleBundle()
        let family = SparkleDetector().detectUpdaterFamily(bundleURL: bundleURL)

        #expect(family == .sparkle)
    }

    @Test func capturesSparkleFeedURL() async throws {
        let fixture = try DiscoveryFixture.makeSparkleWholeAppSymlink(currentVersion: "1.0")
        let apps = try await AppDiscoveryService().scanApplications(at: fixture.applicationsURL)

        #expect(apps.count == 1)
        #expect(apps[0].feedURL?.absoluteString == "https://example.com/appcast.xml")
    }

    @Test func marksMissingRealBundleAsBlocker() async throws {
        let fixture = try DiscoveryFixture.makeBrokenWholeAppSymlink()
        let apps = try await AppDiscoveryService().scanApplications(at: fixture.applicationsURL)

        #expect(apps.count == 1)
        #expect(apps[0].blockers.contains(.realBundleMissing))
    }

    @Test func marksImmutableRealBundleAsBlocker() async throws {
        let fixture = try DiscoveryFixture.makeImmutableWholeAppSymlink()
        let apps = try await AppDiscoveryService().scanApplications(at: fixture.applicationsURL)

        #expect(apps.count == 1)
        #expect(apps[0].blockers.contains(.lockedByImmutableFlag))
    }
}
