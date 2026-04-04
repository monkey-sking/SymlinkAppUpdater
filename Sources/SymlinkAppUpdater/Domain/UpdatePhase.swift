enum UpdatePhase: String, Codable, Sendable {
    case idle
    case readyForReview
    case preparing
    case handoffReady
    case applying
    case verifying
    case blocked
    case completed
}
