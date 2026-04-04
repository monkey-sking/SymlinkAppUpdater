import Foundation

struct ManagedUpdateOffer: Codable, Equatable, Sendable {
    let availability: UpdateAvailability
    let currentVersion: String?
    let availableVersion: String?
    let feedURL: URL?
    let releaseNotesURL: URL?
    let downloadURL: URL?

    var summary: String {
        switch availability {
        case .unsupported:
            return "This app's updater isn't supported yet."
        case .unavailable:
            return "Update details couldn't be loaded yet."
        case .upToDate:
            if let availableVersion {
                return "You're already on version \(availableVersion)."
            }
            return "You're already on the latest version."
        case .updateAvailable:
            if let availableVersion {
                return "Version \(availableVersion) is available."
            }
            return "A new version is available."
        }
    }

    var statusLabel: String {
        switch availability {
        case .unsupported:
            return "Unsupported"
        case .unavailable:
            return "Update details unavailable"
        case .upToDate:
            return "Up to date"
        case .updateAvailable:
            return "Update found"
        }
    }
}
