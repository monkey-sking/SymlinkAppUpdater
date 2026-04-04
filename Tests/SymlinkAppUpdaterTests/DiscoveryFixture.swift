import Foundation

struct DiscoveryFixture {
    let rootURL: URL
    let applicationsURL: URL
    let entryURL: URL
    let realBundleURL: URL

    static func makeWholeAppSymlink() throws -> DiscoveryFixture {
        try makeWholeAppSymlink(infoPlist: [:])
    }

    static func makeSparkleWholeAppSymlink() throws -> DiscoveryFixture {
        try makeSparkleWholeAppSymlink(currentVersion: "1.0")
    }

    static func makeSparkleWholeAppSymlink(currentVersion: String) throws -> DiscoveryFixture {
        try makeWholeAppSymlink(infoPlist: [
            "CFBundleShortVersionString": currentVersion,
            "SUFeedURL": "https://example.com/appcast.xml"
        ], frameworks: ["Sparkle.framework"])
    }

    static func makeSquirrelWholeAppSymlink(currentVersion: String = "1.0", bundleIdentifier: String = "com.example.app") throws -> DiscoveryFixture {
        try makeWholeAppSymlink(infoPlist: [
            "CFBundleShortVersionString": currentVersion,
            "CFBundleIdentifier": bundleIdentifier
        ], frameworks: ["Squirrel.framework"])
    }

    private static func makeWholeAppSymlink(infoPlist: [String: Any], frameworks: [String] = []) throws -> DiscoveryFixture {
        let rootURL = try makeRootDirectory()
        let applicationsURL = rootURL.appendingPathComponent("Applications", isDirectory: true)
        let externalURL = rootURL.appendingPathComponent("External", isDirectory: true)
        let realBundleURL = externalURL.appendingPathComponent("Sample.app", isDirectory: true)
        let entryURL = applicationsURL.appendingPathComponent("Sample.app", isDirectory: true)

        try FileManager.default.createDirectory(at: applicationsURL, withIntermediateDirectories: true)
        try createBundle(at: realBundleURL, infoPlist: infoPlist)
        
        for framework in frameworks {
            let fwURL = realBundleURL.appendingPathComponent("Contents/Frameworks/\(framework)", isDirectory: true)
            try FileManager.default.createDirectory(at: fwURL, withIntermediateDirectories: true)
        }

        try FileManager.default.createSymbolicLink(atPath: entryURL.path, withDestinationPath: realBundleURL.path)

        return DiscoveryFixture(rootURL: rootURL, applicationsURL: applicationsURL, entryURL: entryURL, realBundleURL: realBundleURL)
    }

    static func makeShellBundleWithSymlinkedContents() throws -> DiscoveryFixture {
        let rootURL = try makeRootDirectory()
        let applicationsURL = rootURL.appendingPathComponent("Applications", isDirectory: true)
        let externalURL = rootURL.appendingPathComponent("External", isDirectory: true)
        let realBundleURL = externalURL.appendingPathComponent("Sample.app", isDirectory: true)
        let entryURL = applicationsURL.appendingPathComponent("Sample.app", isDirectory: true)
        let entryContentsURL = entryURL.appendingPathComponent("Contents", isDirectory: true)

        try FileManager.default.createDirectory(at: applicationsURL, withIntermediateDirectories: true)
        try createBundle(at: realBundleURL, infoPlist: [:])
        try FileManager.default.createDirectory(at: entryURL, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(
            atPath: entryContentsURL.path,
            withDestinationPath: realBundleURL.appendingPathComponent("Contents", isDirectory: true).path
        )

        return DiscoveryFixture(rootURL: rootURL, applicationsURL: applicationsURL, entryURL: entryURL, realBundleURL: realBundleURL)
    }

    static func makeShellContentsWrongTarget() throws -> DiscoveryFixture {
        let rootURL = try makeRootDirectory()
        let applicationsURL = rootURL.appendingPathComponent("Applications", isDirectory: true)
        let externalURL = rootURL.appendingPathComponent("External", isDirectory: true)
        let realBundleURL = externalURL.appendingPathComponent("Sample.app", isDirectory: true)
        let wrongBundleURL = externalURL.appendingPathComponent("Wrong.app", isDirectory: true)
        let entryURL = applicationsURL.appendingPathComponent("Sample.app", isDirectory: true)
        let entryContentsURL = entryURL.appendingPathComponent("Contents", isDirectory: true)

        try FileManager.default.createDirectory(at: applicationsURL, withIntermediateDirectories: true)
        try createBundle(at: realBundleURL, infoPlist: [:])
        try createBundle(at: wrongBundleURL, infoPlist: [:])
        try FileManager.default.createDirectory(at: entryURL, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(
            atPath: entryContentsURL.path,
            withDestinationPath: wrongBundleURL.appendingPathComponent("Contents", isDirectory: true).path
        )

        return DiscoveryFixture(rootURL: rootURL, applicationsURL: applicationsURL, entryURL: entryURL, realBundleURL: realBundleURL)
    }

    static func makeShellContentsLocalReplacement() throws -> DiscoveryFixture {
        let rootURL = try makeRootDirectory()
        let applicationsURL = rootURL.appendingPathComponent("Applications", isDirectory: true)
        let externalURL = rootURL.appendingPathComponent("External", isDirectory: true)
        let realBundleURL = externalURL.appendingPathComponent("Sample.app", isDirectory: true)
        let entryURL = applicationsURL.appendingPathComponent("Sample.app", isDirectory: true)
        let entryContentsURL = entryURL.appendingPathComponent("Contents", isDirectory: true)

        try FileManager.default.createDirectory(at: applicationsURL, withIntermediateDirectories: true)
        try createBundle(at: realBundleURL, infoPlist: [:])
        try FileManager.default.createDirectory(at: entryContentsURL, withIntermediateDirectories: true)

        return DiscoveryFixture(rootURL: rootURL, applicationsURL: applicationsURL, entryURL: entryURL, realBundleURL: realBundleURL)
    }

    static func makeSparkleBundle() throws -> URL {
        let rootURL = try makeRootDirectory()
        let bundleURL = rootURL.appendingPathComponent("Sparkle.app", isDirectory: true)
        try createBundle(
            at: bundleURL,
            infoPlist: [
                "CFBundleName": "Sparkle",
                "SUFeedURL": "https://example.com/appcast.xml"
            ]
        )
        return bundleURL
    }

    static func makeBrokenWholeAppSymlink() throws -> DiscoveryFixture {
        let rootURL = try makeRootDirectory()
        let applicationsURL = rootURL.appendingPathComponent("Applications", isDirectory: true)
        let realBundleURL = rootURL.appendingPathComponent("Missing.app", isDirectory: true)
        let entryURL = applicationsURL.appendingPathComponent("Missing.app", isDirectory: true)

        try FileManager.default.createDirectory(at: applicationsURL, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(atPath: entryURL.path, withDestinationPath: realBundleURL.path)

        return DiscoveryFixture(rootURL: rootURL, applicationsURL: applicationsURL, entryURL: entryURL, realBundleURL: realBundleURL)
    }

    static func makeImmutableWholeAppSymlink() throws -> DiscoveryFixture {
        let fixture = try makeWholeAppSymlink()
        try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: fixture.realBundleURL.path)
        return fixture
    }

    static func makeUnexpectedLocalReplacement() throws -> DiscoveryFixture {
        let rootURL = try makeRootDirectory()
        let applicationsURL = rootURL.appendingPathComponent("Applications", isDirectory: true)
        let externalURL = rootURL.appendingPathComponent("External", isDirectory: true)
        let realBundleURL = externalURL.appendingPathComponent("Sample.app", isDirectory: true)
        let entryURL = applicationsURL.appendingPathComponent("Sample.app", isDirectory: true)

        try FileManager.default.createDirectory(at: applicationsURL, withIntermediateDirectories: true)
        try createBundle(at: realBundleURL, infoPlist: [:])
        try createBundle(at: entryURL, infoPlist: [:])

        return DiscoveryFixture(rootURL: rootURL, applicationsURL: applicationsURL, entryURL: entryURL, realBundleURL: realBundleURL)
    }

    static func makeWorkspaceRoot() throws -> URL {
        let rootURL = try makeRootDirectory()
        let workspaceRootURL = rootURL.appendingPathComponent("Workspace", isDirectory: true)
        try FileManager.default.createDirectory(at: workspaceRootURL, withIntermediateDirectories: true)
        return workspaceRootURL
    }

    static func makeSparkleAppcastData(items: [SparkleAppcastFixtureItem]) -> Data {
        let body = items.map { item in
            """
            <item>
              <title>Version \(item.shortVersion)</title>
              <sparkle:releaseNotesLink>https://example.com/release-notes/\(item.shortVersion)</sparkle:releaseNotesLink>
              <enclosure url="\(item.url)" sparkle:version="\(item.version)" sparkle:shortVersionString="\(item.shortVersion)" type="application/octet-stream" />
            </item>
            """
        }.joined(separator: "\n")

        let xml = """
        <?xml version="1.0" encoding="utf-8"?>
        <rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
          <channel>
            <title>Sample App</title>
            \(body)
          </channel>
        </rss>
        """

        return Data(xml.utf8)
    }

    static func makeUpdateArtifactApp(version: String) throws -> URL {
        let rootURL = try makeRootDirectory()
        let bundleURL = rootURL.appendingPathComponent("Sample.app", isDirectory: true)
        try createBundle(
            at: bundleURL,
            infoPlist: [
                "CFBundleShortVersionString": version,
                "CFBundleVersion": version
            ]
        )
        return bundleURL
    }

    static func makeUpdateArtifactZip(version: String) throws -> URL {
        let rootURL = try makeRootDirectory()
        let bundleURL = rootURL.appendingPathComponent("Sample.app", isDirectory: true)
        let archiveURL = rootURL.appendingPathComponent("Sample-\(version).zip", isDirectory: false)
        try createBundle(
            at: bundleURL,
            infoPlist: [
                "CFBundleShortVersionString": version,
                "CFBundleVersion": version
            ]
        )
        try zipItem(at: bundleURL, to: archiveURL)
        return archiveURL
    }

    static func bundleVersion(at bundleURL: URL) -> String? {
        Bundle(url: bundleURL)?
            .object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
    }

    static func copyBundle(at sourceURL: URL, to destinationURL: URL) throws {
        if FileManager.default.fileExists(atPath: destinationURL.path) {
            try FileManager.default.removeItem(at: destinationURL)
        }
        try FileManager.default.copyItem(at: sourceURL, to: destinationURL)
    }

    static func makeUnsupportedArtifact() throws -> URL {
        let rootURL = try makeRootDirectory()
        let artifactURL = rootURL.appendingPathComponent("unsupported.txt", isDirectory: false)
        try Data("not an app".utf8).write(to: artifactURL, options: .atomic)
        return artifactURL
    }

    private static func makeRootDirectory() throws -> URL {
        let temporaryDirectory = FileManager.default.temporaryDirectory
        let rootURL = temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: rootURL, withIntermediateDirectories: true)
        return rootURL
    }

    private static func zipItem(at sourceURL: URL, to archiveURL: URL) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        process.arguments = ["-c", "-k", "--sequesterRsrc", "--keepParent", sourceURL.path, archiveURL.path]
        try process.run()
        process.waitUntilExit()

        guard process.terminationStatus == 0 else {
            throw CocoaError(.fileWriteUnknown)
        }
    }

    private static func createBundle(at bundleURL: URL, infoPlist: [String: Any]) throws {
        let contentsURL = bundleURL.appendingPathComponent("Contents", isDirectory: true)
        let macOSURL = contentsURL.appendingPathComponent("MacOS", isDirectory: true)
        let frameworksURL = contentsURL.appendingPathComponent("Frameworks", isDirectory: true)
        let infoPlistURL = contentsURL.appendingPathComponent("Info.plist", isDirectory: false)

        try FileManager.default.createDirectory(at: macOSURL, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: frameworksURL, withIntermediateDirectories: true)

        let plist = NSMutableDictionary(dictionary: [
            "CFBundleName": bundleURL.deletingPathExtension().lastPathComponent,
            "CFBundleDisplayName": bundleURL.deletingPathExtension().lastPathComponent,
            "CFBundleIdentifier": "dev.example.\(UUID().uuidString)",
            "CFBundleVersion": "1",
            "CFBundleShortVersionString": "1.0"
        ])

        infoPlist.forEach { plist[$0.key] = $0.value }
        plist.write(to: infoPlistURL, atomically: true)
    }
}

struct SparkleAppcastFixtureItem {
    let version: String
    let shortVersion: String
    let url: String
}
