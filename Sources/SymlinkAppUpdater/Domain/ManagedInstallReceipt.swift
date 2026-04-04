import Foundation

struct ManagedInstallReceipt: Equatable, Sendable {
    let recoveryBundleURL: URL
    let installedBundleURL: URL
    let installedVersion: String?
}
