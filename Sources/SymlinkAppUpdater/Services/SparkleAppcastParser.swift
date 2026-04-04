import Foundation

struct SparkleAppcastItem: Equatable, Sendable {
    let version: String
    let shortVersion: String
    let downloadURL: URL?
    let releaseNotesURL: URL?
}

struct SparkleAppcastParser {
    func parse(data: Data) throws -> [SparkleAppcastItem] {
        let delegate = SparkleAppcastParserDelegate()
        let parser = XMLParser(data: data)
        parser.delegate = delegate

        guard parser.parse() else {
            throw parser.parserError ?? CocoaError(.fileReadCorruptFile)
        }

        return delegate.items
    }
}

private final class SparkleAppcastParserDelegate: NSObject, XMLParserDelegate {
    fileprivate private(set) var items: [SparkleAppcastItem] = []

    private var currentBuilder: SparkleAppcastItemBuilder?
    private var currentValue = ""
    private var activeElementName: String?

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String : String] = [:]
    ) {
        let name = qName ?? elementName
        switch name {
        case "item":
            currentBuilder = SparkleAppcastItemBuilder()
        case "enclosure":
            currentBuilder?.downloadURL = URL(string: attributeDict["url"] ?? "")
            currentBuilder?.version = attributeDict["sparkle:version"] ?? attributeDict["version"] ?? ""
            currentBuilder?.shortVersion = attributeDict["sparkle:shortVersionString"] ?? attributeDict["shortVersionString"] ?? currentBuilder?.version ?? ""
        case "sparkle:releaseNotesLink", "releaseNotesLink":
            currentValue = ""
            activeElementName = name
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        guard activeElementName != nil else {
            return
        }
        currentValue += string
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?
    ) {
        let name = qName ?? elementName
        switch name {
        case "item":
            if let builder = currentBuilder, let item = builder.build() {
                items.append(item)
            }
            currentBuilder = nil
        case "sparkle:releaseNotesLink", "releaseNotesLink":
            currentBuilder?.releaseNotesURL = URL(string: currentValue.trimmingCharacters(in: .whitespacesAndNewlines))
            currentValue = ""
            activeElementName = nil
        default:
            break
        }
    }
}

private struct SparkleAppcastItemBuilder {
    var version = ""
    var shortVersion = ""
    var downloadURL: URL?
    var releaseNotesURL: URL?

    func build() -> SparkleAppcastItem? {
        let normalizedVersion = version.isEmpty ? shortVersion : version
        let normalizedShortVersion = shortVersion.isEmpty ? normalizedVersion : shortVersion
        guard normalizedVersion.isEmpty == false, normalizedShortVersion.isEmpty == false else {
            return nil
        }

        return SparkleAppcastItem(
            version: normalizedVersion,
            shortVersion: normalizedShortVersion,
            downloadURL: downloadURL,
            releaseNotesURL: releaseNotesURL
        )
    }
}
