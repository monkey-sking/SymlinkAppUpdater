enum AppLayout: String, Codable, CaseIterable, Sendable {
    case wholeAppSymlink
    case shellWithSymlinkedContents

    var userFacingLabel: String {
        "Managed on external drive"
    }
}
