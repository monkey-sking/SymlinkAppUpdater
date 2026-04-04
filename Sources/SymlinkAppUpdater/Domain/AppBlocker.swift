enum AppBlocker: String, Codable, Equatable, Sendable {
    case lockedByImmutableFlag
    case realBundleMissing
    case realBundleNotWritable
    case symlinkReplacedByRealApp

    var userFacingLabel: String {
        switch self {
        case .lockedByImmutableFlag:
            "App is currently locked"
        case .realBundleMissing:
            "External-drive copy is missing"
        case .realBundleNotWritable:
            "External-drive copy is not writable"
        case .symlinkReplacedByRealApp:
            "Self-update replaced symlink"
        }
    }
}
