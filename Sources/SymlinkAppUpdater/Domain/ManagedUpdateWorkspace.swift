import Foundation

struct ManagedUpdateWorkspace: Codable, Equatable, Sendable {
    let rootURL: URL
    let downloadsURL: URL
    let stagingURL: URL
    let recoveryURL: URL
    let manifestURL: URL
    let repairQuarantineURL: URL

    init(rootURL: URL, downloadsURL: URL, stagingURL: URL, recoveryURL: URL, manifestURL: URL, repairQuarantineURL: URL) {
        self.rootURL = rootURL
        self.downloadsURL = downloadsURL
        self.stagingURL = stagingURL
        self.recoveryURL = recoveryURL
        self.manifestURL = manifestURL
        self.repairQuarantineURL = repairQuarantineURL
    }
}
