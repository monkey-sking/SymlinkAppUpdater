import Foundation

struct PostUpdateRepairReceipt: Equatable, Sendable {
    let action: PostUpdateRepairAction
    let quarantinedItemURL: URL?
}
