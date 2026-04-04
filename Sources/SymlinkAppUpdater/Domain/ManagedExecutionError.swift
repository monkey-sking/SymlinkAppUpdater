import Foundation

enum ManagedExecutionError: Error, Equatable, Sendable {
    case missingDownloadURL
    case unsupportedArtifactType(String)
    case stagedAppNotFound
    case multipleStagedAppsFound([String])
    case currentBundleMissing(String)
    case appIsRunning(String)
    case permissionDenied(String)
    case replacementFailedWithRollback
    case replacementFailedWithoutRollback

    var userFacingDescription: String {
        switch self {
        case .missingDownloadURL:
            "The update download could not be located."
        case .unsupportedArtifactType(let artifactName):
            "The update artifact \(artifactName) is not supported yet."
        case .stagedAppNotFound:
            "The downloaded update did not contain an app bundle."
        case .multipleStagedAppsFound(let bundles):
            "The downloaded update contained more than one app bundle: \(bundles.joined(separator: ", "))."
        case .currentBundleMissing(let path):
            "The app's external-drive copy can't be found at: \(path)"
        case .appIsRunning(let appName):
            "The app \(appName) is currently running and must be closed before updating."
        case .permissionDenied(let reason):
            "Permission denied: \(reason)"
        case .replacementFailedWithRollback:
            "The updated app could not be installed, so the original app was restored."
        case .replacementFailedWithoutRollback:
            "The updated app could not be installed, and the original app could not be restored automatically."
        }
    }
}
