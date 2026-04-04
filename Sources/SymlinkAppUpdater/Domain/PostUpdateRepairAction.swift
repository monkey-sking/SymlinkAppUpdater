enum PostUpdateRepairAction: Equatable, Sendable {
    case replaceWholeAppEntryWithSymlink
    case retargetWholeAppSymlink
    case replaceContentsEntryWithSymlink
    case retargetContentsSymlink
    case migrateRealAppToExternal
    case unsupported
}
