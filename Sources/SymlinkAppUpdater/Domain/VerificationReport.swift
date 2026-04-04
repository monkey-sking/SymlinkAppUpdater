import Foundation

struct VerificationReport: Equatable, Sendable {
    let status: VerificationState
    let summary: String
    var checks: [VerificationCheck]

    init(status: VerificationState = .pending, summary: String = "", checks: [VerificationCheck] = []) {
        self.status = status
        self.summary = summary
        self.checks = checks
    }
}
