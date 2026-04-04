enum UpdaterFamily: String, Codable, Equatable, Sendable {
    case sparkle
    case squirrel
    case unsupported

    var userFacingLabel: String {
        switch self {
        case .sparkle:
            "Auto-Update Ready"
        case .squirrel:
            "Background Update Ready"
        case .unsupported:
            "Manual Update Required"
        }
    }
}
