import Foundation

struct PostUpdateDriftClassifier: Sendable {
    func classify(app: ManagedApp, verificationReport: VerificationReport) -> PostUpdateRepairAction {
        // Only classify if something failed
        guard verificationReport.status == .failed else {
            return .unsupported
        }

        // Check if version mismatch is the only failure
        if let versionCheck = verificationReport.checks.first(where: { $0.id == "confirm-version" }),
           versionCheck.state == .failed {
            // Version mismatch is considered unrepairable by this layer
            return .unsupported
        }

        let isNoLocalCopyPassed = verificationReport.checks.first(where: { $0.id == "no-local-copy" })?.state == .passed
        let isEntryResolvesFailed = verificationReport.checks.first(where: { $0.id == "entry-resolves" })?.state == .failed

        // Handle absolute takeover where symlink is gone and replaced by folder
        if app.blockers.contains(.symlinkReplacedByRealApp) {
            return .migrateRealAppToExternal
        }

        switch app.layout {
        case .wholeAppSymlink:
            if !isNoLocalCopyPassed {
                return .replaceWholeAppEntryWithSymlink
            } else if isEntryResolvesFailed {
                return .retargetWholeAppSymlink
            }
        case .shellWithSymlinkedContents:
            // For shell bundles, 'no-local-copy' usually refers to the symlink inside the shell
            if !isNoLocalCopyPassed {
                return .replaceContentsEntryWithSymlink
            } else if isEntryResolvesFailed {
                return .retargetContentsSymlink
            }
        }

        return .unsupported
    }
}
