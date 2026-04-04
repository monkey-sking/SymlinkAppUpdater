import Foundation

struct ManagedUpdateWorkspaceService: Sendable {
    func prepareWorkspace(for plan: ManagedUpdatePlan, app: ManagedApp) throws -> ManagedUpdateWorkspace {
        let fileManager = FileManager.default
        let workspaceRootURL = plan.workspace.rootURL

        let downloadsURL = workspaceRootURL.appendingPathComponent("downloads", isDirectory: true)
        let stagingURL = workspaceRootURL.appendingPathComponent("staging", isDirectory: true)
        let recoveryURL = workspaceRootURL.appendingPathComponent("recovery", isDirectory: true)
        let repairQuarantineURL = workspaceRootURL.appendingPathComponent("repair-quarantine", isDirectory: true)
        let manifestURL = workspaceRootURL.appendingPathComponent("session.json", isDirectory: false)

        try fileManager.createDirectory(at: downloadsURL, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: stagingURL, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: recoveryURL, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: repairQuarantineURL, withIntermediateDirectories: true)

        // Initialize empty manifest
        let encoder = JSONEncoder()
        encoder.outputFormatting = .prettyPrinted
        let emptyManifestData = try encoder.encode(plan)
        try emptyManifestData.write(to: manifestURL, options: .atomic)

        return ManagedUpdateWorkspace(
            rootURL: workspaceRootURL,
            downloadsURL: downloadsURL,
            stagingURL: stagingURL,
            recoveryURL: recoveryURL,
            manifestURL: manifestURL,
            repairQuarantineURL: repairQuarantineURL
        )
    }
}
