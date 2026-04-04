import Foundation
import Testing
@testable import SymlinkAppUpdater

@MainActor
struct ManagedUpdateVerifierTests {
    @Test func verifyCurrentLayoutPassesForWholeAppSymlink() async throws {
        let fixture = try DiscoveryFixture.makeWholeAppSymlink()
        let app = try await AppDiscoveryService().scanApplications(at: fixture.applicationsURL)[0]

        let report = ManagedUpdateVerifier().verify(app: app)

        #expect(report.status == .passed)
        #expect(report.checks.count == 3)
        #expect(report.checks.allSatisfy { $0.state == .passed })
    }

    @Test func verifyCurrentLayoutFlagsUnexpectedLocalReplacement() throws {
        let fixture = try DiscoveryFixture.makeUnexpectedLocalReplacement()
        let app = ManagedApp(
            id: fixture.entryURL.path,
            displayName: "Sample",
            entryURL: fixture.entryURL,
            realBundleURL: fixture.realBundleURL,
            layout: .wholeAppSymlink,
            updaterFamily: .sparkle,
            blockers: [],
            currentVersion: "1.0",
            feedURL: URL(string: "https://example.com/appcast.xml")
        )

        let report = ManagedUpdateVerifier().verify(app: app)

        #expect(report.status == .failed)
        #expect(report.checks.contains {
            $0.title == "No unexpected local app copy remains" && $0.state == .failed
        })
    }

    @Test func verifyInstalledUpdateChecksExpectedVersion() async throws {
        let fixture = try DiscoveryFixture.makeSparkleWholeAppSymlink(currentVersion: "2.0")
        let app = try await AppDiscoveryService().scanApplications(at: fixture.applicationsURL)[0]

        let report = ManagedUpdateVerifier().verifyInstalledUpdate(app: app, expectedVersion: "2.0")

        #expect(report.status == .passed)
        #expect(report.checks.contains {
            $0.id == "confirm-version" && $0.state == .passed
        })
    }

    @Test func verifyInstalledUpdateFailsWhenVersionDoesNotMatch() async throws {
        let fixture = try DiscoveryFixture.makeSparkleWholeAppSymlink(currentVersion: "1.0")
        let app = try await AppDiscoveryService().scanApplications(at: fixture.applicationsURL)[0]

        let report = ManagedUpdateVerifier().verifyInstalledUpdate(app: app, expectedVersion: "2.0")

        #expect(report.status == .failed)
        #expect(report.checks.contains {
            $0.id == "confirm-version" && $0.state == .failed
        })
    }
}
