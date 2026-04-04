enum UpdateAvailability: String, Codable, Equatable, Sendable {
    case unsupported
    case unavailable
    case upToDate
    case updateAvailable
}
