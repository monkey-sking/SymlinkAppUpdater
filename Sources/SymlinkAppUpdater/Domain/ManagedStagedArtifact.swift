import Foundation

struct ManagedStagedArtifact: Equatable, Sendable {
    let downloadedArtifactURL: URL
    let stagedBundleURL: URL
}
