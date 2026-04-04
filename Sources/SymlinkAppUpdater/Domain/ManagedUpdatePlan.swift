import Foundation

struct ManagedUpdatePlan: Codable, Equatable, Sendable {
    let expectedBundleURL: URL
    let workspace: ManagedUpdateWorkspace
    let steps: [UpdateStep]
    let verificationGoals: [VerificationCheck]
    let preservesExternalDrive: Bool
    let recoveryAvailable: Bool
}
