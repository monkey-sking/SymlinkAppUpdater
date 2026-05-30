import Foundation
import Testing
@testable import SymlinkAppUpdater

@MainActor
struct SquirrelAdapterTests {
    @Test func testParseSquirrelUpdateOffer() async throws {
        // Create temporary directory for mock ShipIt cache plist
        let fileManager = FileManager.default
        let tempDir = fileManager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fileManager.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer {
            try? fileManager.removeItem(at: tempDir)
        }
        
        let appBundleURL = tempDir.appendingPathComponent("Sample.app", isDirectory: true)
        try createMockBundle(at: appBundleURL, bundleIdentifier: "com.example.app", version: "1.0")
        
        let app = ManagedApp(
            id: "/Applications/Sample.app",
            displayName: "Sample",
            entryURL: URL(fileURLWithPath: "/Applications/Sample.app"),
            realBundleURL: appBundleURL,
            layout: .wholeAppSymlink,
            updaterFamily: .squirrel,
            blockers: [],
            currentVersion: "1.0",
            feedURL: nil
        )
        
        // Mock ShipItState.plist
        let libraryCachesURL = fileManager.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        let shipItDir = libraryCachesURL.appendingPathComponent("com.example.app.ShipIt", isDirectory: true)
        try fileManager.createDirectory(at: shipItDir, withIntermediateDirectories: true)
        defer {
            try? fileManager.removeItem(at: shipItDir)
        }
        
        let updateBundleURL = tempDir.appendingPathComponent("Update.app", isDirectory: true)
        try createMockBundle(at: updateBundleURL, bundleIdentifier: "com.example.app", version: "2.0")
        
        let plistData = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>updateBundleURL</key>
            <string>file://\(updateBundleURL.path)</string>
            <key>bundleIdentifier</key>
            <string>com.example.app</string>
        </dict>
        </plist>
        """.data(using: .utf8)!
        
        let plistURL = shipItDir.appendingPathComponent("ShipItState.plist", isDirectory: false)
        try plistData.write(to: plistURL)
        
        let adapter = SquirrelAdapter()
        let offer = adapter.updateOffer(for: app)
        
        #expect(offer.availability == .updateAvailable)
        #expect(offer.currentVersion == "1.0")
        #expect(offer.availableVersion == "2.0")
        #expect(offer.downloadURL?.path == updateBundleURL.path)
    }
    
    private func createMockBundle(at bundleURL: URL, bundleIdentifier: String, version: String) throws {
        let contentsURL = bundleURL.appendingPathComponent("Contents", isDirectory: true)
        let macOSURL = contentsURL.appendingPathComponent("MacOS", isDirectory: true)
        let infoPlistURL = contentsURL.appendingPathComponent("Info.plist", isDirectory: false)
        
        try FileManager.default.createDirectory(at: macOSURL, withIntermediateDirectories: true)
        
        let plist = NSMutableDictionary()
        plist["CFBundleName"] = bundleURL.deletingPathExtension().lastPathComponent
        plist["CFBundleIdentifier"] = bundleIdentifier
        plist["CFBundleVersion"] = version
        plist["CFBundleShortVersionString"] = version
        
        plist.write(to: infoPlistURL, atomically: true)
    }
}
