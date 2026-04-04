import Foundation
import OSLog

extension Logger {
    private static let subsystem = "com.runking.SymlinkAppUpdater"

    /// Logs related to artifact downloading and extraction
    static let artifact = Logger(subsystem: subsystem, category: "ArtifactService")
    
    /// Logs related to final installation and file moves
    static let installer = Logger(subsystem: subsystem, category: "Installer")
    
    /// Logs related to the overall update session flow
    static let session = Logger(subsystem: subsystem, category: "Session")
}
