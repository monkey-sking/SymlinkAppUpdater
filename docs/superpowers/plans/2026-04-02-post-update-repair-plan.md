# Post-Update Repair Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add automatic post-update repair for supported `/Applications` entry drift after a managed update completes.

**Architecture:** Keep repair logic split into two focused services: a drift classifier that detects known-safe entry drift and a repair applier that restores the expected entry structure while quarantining replaced artifacts. The managed update coordinator should run repair only after install succeeds but verification fails, then re-verify and produce repaired-success or unrepaired-failure session results.

**Tech Stack:** Swift 6.3, SwiftPM executable package, SwiftUI, Observation, Foundation, Swift Testing

---

### Task 1: Add Repair Domain Types

**Files:**
- Create: `Sources/SymlinkAppUpdater/Domain/PostUpdateRepairAction.swift`
- Create: `Sources/SymlinkAppUpdater/Domain/PostUpdateRepairReceipt.swift`
- Modify: `Sources/SymlinkAppUpdater/Domain/ManagedUpdateWorkspace.swift`
- Test: `Tests/SymlinkAppUpdaterTests/PostUpdateRepairTests.swift`

- [x] **Step 1: Write the failing test**

```swift
import Foundation
import Testing
@testable import SymlinkAppUpdater

struct PostUpdateRepairTests {
    @Test func workspaceExposesRepairQuarantineLocation() throws {
        let workspaceRootURL = try DiscoveryFixture.makeWorkspaceRoot()
        let plan = ManagedUpdatePlanner(
            workspaceRootURL: workspaceRootURL,
            uuidProvider: { UUID(uuidString: "00000000-0000-0000-0000-000000002001")! }
        ).makePlan(for: ManagedApp.preview())

        #expect(plan.workspace.repairQuarantineURL.lastPathComponent == "repair-quarantine")
    }
}
```

- [x] **Step 2: Run test to verify it fails**

Run: `swift test --filter PostUpdateRepairTests`
Expected: FAIL because `repairQuarantineURL` and the repair types do not exist yet.

- [x] **Step 3: Write minimal implementation**

```swift
import Foundation

enum PostUpdateRepairAction: Equatable, Sendable {
    case replaceWholeAppEntryWithSymlink
    case retargetWholeAppSymlink
    case replaceContentsEntryWithSymlink
    case retargetContentsSymlink
    case unsupported
}
```

```swift
import Foundation

struct PostUpdateRepairReceipt: Equatable, Sendable {
    let action: PostUpdateRepairAction
    let quarantinedItemURL: URL?
}
```

```swift
import Foundation

struct ManagedUpdateWorkspace: Codable, Equatable, Sendable {
    let rootURL: URL
    let downloadsURL: URL
    let stagingURL: URL
    let recoveryURL: URL
    let manifestURL: URL

    var repairQuarantineURL: URL {
        rootURL.appendingPathComponent("repair-quarantine", isDirectory: true)
    }
}
```

- [x] **Step 4: Run test to verify it passes**

Run: `swift test --filter PostUpdateRepairTests`
Expected: PASS

### Task 2: Classify Supported Drift

**Files:**
- Create: `Sources/SymlinkAppUpdater/Services/PostUpdateDriftClassifier.swift`
- Modify: `Tests/SymlinkAppUpdaterTests/DiscoveryFixture.swift`
- Modify: `Tests/SymlinkAppUpdaterTests/PostUpdateRepairTests.swift`

- [x] **Step 1: Write the failing tests**

```swift
@Test func classifierDetectsWholeAppReplacementDrift() throws {
    let fixture = try DiscoveryFixture.makeUnexpectedLocalReplacement()
    let app = ManagedApp(
        id: fixture.entryURL.path,
        displayName: "Sample",
        entryURL: fixture.entryURL,
        realBundleURL: fixture.realBundleURL,
        layout: .wholeAppSymlink,
        updaterFamily: .sparkle,
        blockers: [],
        currentVersion: "2.0",
        feedURL: URL(string: "https://example.com/appcast.xml")
    )
    let report = ManagedUpdateVerifier().verify(app: app)

    let action = PostUpdateDriftClassifier().classify(app: app, verificationReport: report)

    #expect(action == .replaceWholeAppEntryWithSymlink)
}

@Test func classifierDetectsWrongContentsTarget() throws {
    let fixture = try DiscoveryFixture.makeShellContentsWrongTarget()
    let app = try AppDiscoveryService().scanApplications(at: fixture.applicationsURL)[0]
    let report = ManagedUpdateVerifier().verify(app: app)

    let action = PostUpdateDriftClassifier().classify(app: app, verificationReport: report)

    #expect(action == .retargetContentsSymlink)
}

@Test func classifierLeavesVersionMismatchUnsupported() throws {
    let fixture = try DiscoveryFixture.makeSparkleWholeAppSymlink(currentVersion: "1.0")
    let app = try AppDiscoveryService().scanApplications(at: fixture.applicationsURL)[0]
    let report = ManagedUpdateVerifier().verifyInstalledUpdate(app: app, expectedVersion: "2.0")

    let action = PostUpdateDriftClassifier().classify(app: app, verificationReport: report)

    #expect(action == .unsupported)
}
```

- [x] **Step 2: Run test to verify it fails**

Run: `swift test --filter PostUpdateRepairTests`
Expected: FAIL because `PostUpdateDriftClassifier` and the new fixtures do not exist.

- [x] **Step 3: Write minimal implementation**

```swift
import Foundation

struct PostUpdateDriftClassifier {
    private let fileManager: FileManager

    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    func classify(app: ManagedApp, verificationReport: VerificationReport) -> PostUpdateRepairAction {
        guard verificationReport.checks.contains(where: { $0.id == "confirm-version" && $0.state == .failed }) == false else {
            return .unsupported
        }

        switch app.layout {
        case .wholeAppSymlink:
            if fileManager.fileExists(atPath: app.entryURL.path), isSymbolicLink(at: app.entryURL) == false {
                return .replaceWholeAppEntryWithSymlink
            }
            if isSymbolicLink(at: app.entryURL), resolvedTarget(for: app.entryURL) != app.realBundleURL.standardizedFileURL {
                return .retargetWholeAppSymlink
            }
        case .shellWithSymlinkedContents:
            let contentsURL = app.entryURL.appendingPathComponent("Contents", isDirectory: true)
            let expectedTarget = app.realBundleURL.appendingPathComponent("Contents", isDirectory: true).standardizedFileURL
            if fileManager.fileExists(atPath: contentsURL.path), isSymbolicLink(at: contentsURL) == false {
                return .replaceContentsEntryWithSymlink
            }
            if isSymbolicLink(at: contentsURL), resolvedTarget(for: contentsURL) != expectedTarget {
                return .retargetContentsSymlink
            }
        }

        return .unsupported
    }
}
```

- [x] **Step 4: Run test to verify it passes**

Run: `swift test --filter PostUpdateRepairTests`
Expected: PASS

### Task 3: Apply Repairs and Quarantine Replaced Items

**Files:**
- Create: `Sources/SymlinkAppUpdater/Services/PostUpdateRepairService.swift`
- Modify: `Tests/SymlinkAppUpdaterTests/PostUpdateRepairTests.swift`

- [x] **Step 1: Write the failing tests**

```swift
@Test func repairRestoresWholeAppSymlinkAndQuarantinesLocalCopy() throws {
    let fixture = try DiscoveryFixture.makeUnexpectedLocalReplacement()
    let app = ManagedApp(
        id: fixture.entryURL.path,
        displayName: "Sample",
        entryURL: fixture.entryURL,
        realBundleURL: fixture.realBundleURL,
        layout: .wholeAppSymlink,
        updaterFamily: .sparkle,
        blockers: [],
        currentVersion: "2.0",
        feedURL: URL(string: "https://example.com/appcast.xml")
    )
    let workspace = ManagedUpdatePlanner(
        workspaceRootURL: try DiscoveryFixture.makeWorkspaceRoot(),
        uuidProvider: { UUID(uuidString: "00000000-0000-0000-0000-000000002101")! }
    ).makePlan(for: app).workspace

    let receipt = try PostUpdateRepairService().repair(
        app: app,
        action: .replaceWholeAppEntryWithSymlink,
        workspace: workspace
    )

    #expect(receipt.action == .replaceWholeAppEntryWithSymlink)
    #expect(FileManager.default.destinationOfSymbolicLink(atPath: app.entryURL.path) == app.realBundleURL.path)
    #expect(receipt.quarantinedItemURL?.deletingLastPathComponent() == workspace.repairQuarantineURL)
}

@Test func repairRestoresContentsSymlinkAndKeepsOuterShell() throws {
    let fixture = try DiscoveryFixture.makeShellContentsLocalReplacement()
    let app = ManagedApp(
        id: fixture.entryURL.path,
        displayName: "Sample",
        entryURL: fixture.entryURL,
        realBundleURL: fixture.realBundleURL,
        layout: .shellWithSymlinkedContents,
        updaterFamily: .sparkle,
        blockers: [],
        currentVersion: "2.0",
        feedURL: URL(string: "https://example.com/appcast.xml")
    )
    let workspace = ManagedUpdatePlanner(
        workspaceRootURL: try DiscoveryFixture.makeWorkspaceRoot(),
        uuidProvider: { UUID(uuidString: "00000000-0000-0000-0000-000000002102")! }
    ).makePlan(for: app).workspace

    _ = try PostUpdateRepairService().repair(
        app: app,
        action: .replaceContentsEntryWithSymlink,
        workspace: workspace
    )

    let contentsURL = app.entryURL.appendingPathComponent("Contents", isDirectory: true)
    #expect(FileManager.default.fileExists(atPath: app.entryURL.path))
    #expect((try? FileManager.default.destinationOfSymbolicLink(atPath: contentsURL.path)) == app.realBundleURL.appendingPathComponent("Contents", isDirectory: true).path)
}
```

- [x] **Step 2: Run test to verify it fails**

Run: `swift test --filter PostUpdateRepairTests`
Expected: FAIL because `PostUpdateRepairService` does not exist.

- [x] **Step 3: Write minimal implementation**

```swift
import Foundation

struct PostUpdateRepairService {
    private let fileManager: FileManager

    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    func repair(app: ManagedApp, action: PostUpdateRepairAction, workspace: ManagedUpdateWorkspace) throws -> PostUpdateRepairReceipt {
        try fileManager.createDirectory(at: workspace.repairQuarantineURL, withIntermediateDirectories: true)
        switch action {
        case .replaceWholeAppEntryWithSymlink:
            let quarantinedURL = workspace.repairQuarantineURL.appendingPathComponent(app.entryURL.lastPathComponent, isDirectory: true)
            try moveIfPresent(from: app.entryURL, to: quarantinedURL)
            try fileManager.createSymbolicLink(atPath: app.entryURL.path, withDestinationPath: app.realBundleURL.path)
            return PostUpdateRepairReceipt(action: action, quarantinedItemURL: quarantinedURL)
        case .retargetWholeAppSymlink:
            try removeIfPresent(at: app.entryURL)
            try fileManager.createSymbolicLink(atPath: app.entryURL.path, withDestinationPath: app.realBundleURL.path)
            return PostUpdateRepairReceipt(action: action, quarantinedItemURL: nil)
        case .replaceContentsEntryWithSymlink:
            let contentsURL = app.entryURL.appendingPathComponent("Contents", isDirectory: true)
            let quarantinedURL = workspace.repairQuarantineURL.appendingPathComponent("Contents", isDirectory: true)
            try moveIfPresent(from: contentsURL, to: quarantinedURL)
            try fileManager.createSymbolicLink(atPath: contentsURL.path, withDestinationPath: app.realBundleURL.appendingPathComponent("Contents", isDirectory: true).path)
            return PostUpdateRepairReceipt(action: action, quarantinedItemURL: quarantinedURL)
        case .retargetContentsSymlink:
            let contentsURL = app.entryURL.appendingPathComponent("Contents", isDirectory: true)
            try removeIfPresent(at: contentsURL)
            try fileManager.createSymbolicLink(atPath: contentsURL.path, withDestinationPath: app.realBundleURL.appendingPathComponent("Contents", isDirectory: true).path)
            return PostUpdateRepairReceipt(action: action, quarantinedItemURL: nil)
        case .unsupported:
            return PostUpdateRepairReceipt(action: .unsupported, quarantinedItemURL: nil)
        }
    }
}
```

- [x] **Step 4: Run test to verify it passes**

Run: `swift test --filter PostUpdateRepairTests`
Expected: PASS

### Task 4: Integrate Repair into the Managed Update Flow

**Files:**
- Modify: `Sources/SymlinkAppUpdater/Services/UpdateSessionCoordinator.swift`
- Modify: `Tests/SymlinkAppUpdaterTests/UpdateSessionCoordinatorTests.swift`

- [x] **Step 1: Write the failing tests**

```swift
@Test func repairedDriftStillFinishesSessionAsCompleted() throws {
    let fixture = try DiscoveryFixture.makeSparkleWholeAppSymlink(currentVersion: "1.0")
    let app = try AppDiscoveryService().scanApplications(at: fixture.applicationsURL)[0]
    let artifactURL = try DiscoveryFixture.makeUpdateArtifactZip(version: "2.0")
    let coordinator = UpdateSessionCoordinator(
        planner: ManagedUpdatePlanner(
            workspaceRootURL: try DiscoveryFixture.makeWorkspaceRoot(),
            uuidProvider: { UUID(uuidString: "00000000-0000-0000-0000-000000002201")! }
        ),
        workspaceService: ManagedUpdateWorkspaceService(),
        verifier: ManagedUpdateVerifier(),
        sparkleAdapter: SparkleAdapter(
            feedLoader: { _ in
                DiscoveryFixture.makeSparkleAppcastData(items: [
                    .init(version: "200", shortVersion: "2.0", url: artifactURL.absoluteString)
                ])
            }
        ),
        sparkleExecutor: ManagedSparkleExecutor(
            installer: ManagedBundleInstaller(
                moveItem: { sourceURL, destinationURL in
                    try FileManager.default.moveItem(at: sourceURL, to: destinationURL)
                    if destinationURL.path == app.realBundleURL.path {
                        try FileManager.default.removeItem(at: app.entryURL)
                        try DiscoveryFixture.copyBundle(at: destinationURL, to: app.entryURL)
                    }
                }
            )
        )
    )

    let session = try coordinator.executeManagedUpdate(for: app)

    #expect(session.phase == .completed)
    #expect(session.headline == "Update completed and entry repaired")
}

@Test func unsupportedVerificationFailureDoesNotAutoRepair() throws {
    let fixture = try DiscoveryFixture.makeSparkleWholeAppSymlink(currentVersion: "1.0")
    let app = try AppDiscoveryService().scanApplications(at: fixture.applicationsURL)[0]
    let artifactURL = try DiscoveryFixture.makeUpdateArtifactZip(version: "2.0")
    let coordinator = UpdateSessionCoordinator(
        planner: ManagedUpdatePlanner(
            workspaceRootURL: try DiscoveryFixture.makeWorkspaceRoot(),
            uuidProvider: { UUID(uuidString: "00000000-0000-0000-0000-000000002202")! }
        ),
        workspaceService: ManagedUpdateWorkspaceService(),
        verifier: ManagedUpdateVerifier(),
        sparkleAdapter: SparkleAdapter(
            feedLoader: { _ in
                DiscoveryFixture.makeSparkleAppcastData(items: [
                    .init(version: "200", shortVersion: "3.0", url: artifactURL.absoluteString)
                ])
            }
        ),
        sparkleExecutor: ManagedSparkleExecutor()
    )

    let session = try coordinator.executeManagedUpdate(for: app)

    #expect(session.phase == .blocked)
    #expect(session.headline == "Update couldn't be completed")
}
```

- [x] **Step 2: Run test to verify it fails**

Run: `swift test --filter UpdateSessionCoordinatorTests`
Expected: FAIL because the coordinator does not yet classify or apply repair.

- [x] **Step 3: Write minimal implementation**

```swift
let verificationReport = verifier.verifyInstalledUpdate(app: app, expectedVersion: expectedVersion)
if verificationReport.status == .passed {
    return completedSession
}

let repairAction = driftClassifier.classify(app: app, verificationReport: verificationReport)
guard repairAction != .unsupported else {
    return failureSession
}

_ = try repairService.repair(app: app, action: repairAction, workspace: workspace)
let repairedReport = verifier.verifyInstalledUpdate(app: app, expectedVersion: expectedVersion)
guard repairedReport.status == .passed else {
    return unrepairedFailureSession
}

return UpdateSession.preview(
    phase: .completed,
    outcome: .completed(installedVersion: receipt.installedVersion),
    headline: "Update completed and entry repaired",
    detailMessage: "The update finished and the Applications entry was restored automatically.",
    plan: plan,
    verificationReport: repairedReport,
    workspace: workspace,
    updateOffer: updateOffer
)
```

- [x] **Step 4: Run test to verify it passes**

Run: `swift test --filter UpdateSessionCoordinatorTests`
Expected: PASS

### Task 5: Update Docs and Verify the Whole Package

**Files:**
- Modify: `README.md`
- Modify: `task_plan.md`
- Modify: `findings.md`
- Modify: `progress.md`

- [x] **Step 1: Update documentation**

Document:

- automatic repair coverage
- supported drift classes
- repair quarantine behavior
- remaining out-of-scope repair gaps

- [x] **Step 2: Run full verification**

Run:

```bash
swift test
swift build
```

Expected: PASS
