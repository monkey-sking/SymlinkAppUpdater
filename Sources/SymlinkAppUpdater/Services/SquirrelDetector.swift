import Foundation

struct SquirrelDetector {
    func detect(bundleURL: URL) -> Bool {
        let fileManager = FileManager.default
        
        let squirrelPath = bundleURL.appendingPathComponent("Contents/Frameworks/Squirrel.framework").path
        let mantlePath = bundleURL.appendingPathComponent("Contents/Frameworks/Mantle.framework").path
        let reactiveCocoaPath = bundleURL.appendingPathComponent("Contents/Frameworks/ReactiveCocoa.framework").path
        
        // Squirrel (ShipIt) is identified by the presence of Squirrel.framework, Mantle.framework, or ReactiveCocoa.framework
        return fileManager.fileExists(atPath: squirrelPath) || 
               fileManager.fileExists(atPath: mantlePath) || 
               fileManager.fileExists(atPath: reactiveCocoaPath)
    }
}
