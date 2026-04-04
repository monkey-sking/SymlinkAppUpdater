enum UpdateOutcome: Equatable, Sendable {
    case idle
    case blocked(reason: String)
    case failed(reason: String)
    case completed(installedVersion: String?)
}
