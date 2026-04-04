import Foundation

struct VerificationCheck: Identifiable, Codable, Equatable, Sendable {
    let id: String
    let title: String
    let detail: String
    let state: VerificationState

    init(id: String, title: String, detail: String = "", state: VerificationState) {
        self.id = id
        self.title = title
        self.detail = detail
        self.state = state
    }
}
