enum UpdateStepState: String, Codable, Equatable, Sendable {
    case pending
    case active
    case completed
    case blocked
}
