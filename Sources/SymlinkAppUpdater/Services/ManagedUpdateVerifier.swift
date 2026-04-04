import Foundation

struct ManagedUpdateVerifier: Sendable {
    func verify(app: ManagedApp) -> VerificationReport {
        let fileManager = FileManager.default
        var checks: [VerificationCheck] = []

        // 1. Stays outside Applications
        let isOutside = !app.realBundleURL.path.hasPrefix("/Applications")
        checks.append(VerificationCheck(
            id: "stays-outside-applications",
            title: String(localized: "The app still lives outside Applications"),
            state: isOutside ? .passed : .failed
        ))

        // 2. Entry resolves correctly
        let entryResolves: Bool
        switch app.layout {
        case .wholeAppSymlink:
            if let destination = try? fileManager.destinationOfSymbolicLink(atPath: app.entryURL.path) {
                let fullDestination = URL(fileURLWithPath: destination, relativeTo: app.entryURL.deletingLastPathComponent()).standardizedFileURL
                entryResolves = fullDestination.path == app.realBundleURL.standardizedFileURL.path
            } else {
                entryResolves = false
            }
        case .shellWithSymlinkedContents:
            let contentsURL = app.entryURL.appendingPathComponent("Contents", isDirectory: true)
            if let destination = try? fileManager.destinationOfSymbolicLink(atPath: contentsURL.path) {
                let fullDestination = URL(fileURLWithPath: destination, relativeTo: contentsURL.deletingLastPathComponent()).standardizedFileURL
                entryResolves = fullDestination.path == app.realBundleURL.appendingPathComponent("Contents", isDirectory: true).standardizedFileURL.path
            } else {
                entryResolves = false
            }
        }
        checks.append(VerificationCheck(
            id: "entry-resolves",
            title: String(localized: "The app entry still resolves correctly"),
            state: entryResolves ? .passed : .failed
        ))

        // 3. No local copy
        let isLocalCopy: Bool
        switch app.layout {
        case .wholeAppSymlink:
            if let attributes = try? fileManager.attributesOfItem(atPath: app.entryURL.path),
               attributes[.type] as? FileAttributeType != .typeSymbolicLink {
                isLocalCopy = true
            } else {
                isLocalCopy = false
            }
        case .shellWithSymlinkedContents:
            // For shell bundles, the outer entry IS a local folder, so we check inside
            let contentsURL = app.entryURL.appendingPathComponent("Contents", isDirectory: true)
            if fileManager.fileExists(atPath: contentsURL.path),
               let attributes = try? fileManager.attributesOfItem(atPath: contentsURL.path),
               attributes[.type] as? FileAttributeType != .typeSymbolicLink {
                isLocalCopy = true
            } else {
                isLocalCopy = false
            }
        }
        checks.append(VerificationCheck(
            id: "no-local-copy",
            title: String(localized: "No unexpected local app copy remains"),
            state: isLocalCopy ? .failed : .passed
        ))

        let status: VerificationState = (isOutside && entryResolves && !isLocalCopy) ? .passed : .failed
        return VerificationReport(status: status, summary: "", checks: checks)
    }

    func verifyInstalledUpdate(app: ManagedApp, expectedVersion: String) -> VerificationReport {
        var report = verify(app: app)

        let installedVersion = currentVersion(for: app.realBundleURL)
        let versionMatches = installedVersion == expectedVersion
        
        report.checks.append(VerificationCheck(
            id: "confirm-version",
            title: String(localized: "Updated version is confirmed"),
            state: versionMatches ? .passed : .failed
        ))

        if !versionMatches {
            report = VerificationReport(
                status: .failed, 
                summary: String(localized: "The current layout drifted away from the expected managed setup."), 
                checks: report.checks
            )
        }

        return report
    }

    private func currentVersion(for bundleURL: URL) -> String? {
        let infoPlistURL = bundleURL.appendingPathComponent("Contents/Info.plist", isDirectory: false)
        guard let info = NSDictionary(contentsOf: infoPlistURL) as? [String: Any] else {
            return nil
        }

        return info["CFBundleShortVersionString"] as? String
            ?? info["CFBundleVersion"] as? String
    }
}
