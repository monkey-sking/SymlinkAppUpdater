import Foundation

struct SparkleDetector {
    func detectUpdaterFamily(bundleURL: URL) -> UpdaterFamily {
        guard
            let info = NSDictionary(contentsOf: bundleURL.appendingPathComponent("Contents/Info.plist")) as? [String: Any]
        else {
            return hasSparkleFramework(bundleURL: bundleURL) ? .sparkle : .unsupported
        }

        if info["SUFeedURL"] != nil || info["SUPublicEDKey"] != nil {
            return .sparkle
        }

        return hasSparkleFramework(bundleURL: bundleURL) ? .sparkle : .unsupported
    }

    private func hasSparkleFramework(bundleURL: URL) -> Bool {
        FileManager.default.fileExists(
            atPath: bundleURL
                .appendingPathComponent("Contents/Frameworks/Sparkle.framework")
                .path
        )
    }
}
