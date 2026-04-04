# Symlink App Updater Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the first working menu bar app foundation for discovering symlink-backed external-drive apps, classifying their layouts, detecting Sparkle support, preflighting update blockers, and presenting update-session status in a user-friendly SwiftUI UI.

**Architecture:** Keep app logic split into tested pure services and thin SwiftUI presentation layers. The first implementation focuses on deterministic discovery, classification, guardrails, and session scaffolding rather than claiming universal external updater execution.

**Tech Stack:** Swift 6.3, SwiftPM executable package, SwiftUI, Observation, Foundation, XCTest/Swift Testing

---

### Task 1: Establish Core Domain Models

**Files:**
- Create: `Sources/SymlinkAppUpdater/Domain/AppLayout.swift`
- Create: `Sources/SymlinkAppUpdater/Domain/ManagedApp.swift`
- Create: `Sources/SymlinkAppUpdater/Domain/UpdateSession.swift`
- Create: `Tests/SymlinkAppUpdaterTests/AppLayoutTests.swift`

- [ ] **Step 1: Write the failing tests**

```swift
import Testing
@testable import SymlinkAppUpdater

struct AppLayoutTests {
    @Test func wholeAppSymlinkSummaryUsesFriendlyLabel() {
        #expect(AppLayout.wholeAppSymlink.userFacingLabel == "Managed on external drive")
    }

    @Test func shellContentsSymlinkPreservesFriendlyLabel() {
        #expect(AppLayout.shellWithSymlinkedContents.userFacingLabel == "Managed on external drive")
    }

    @Test func blockedSessionStatusShowsNeedsAttentionTone() {
        let session = UpdateSession.preview(
            phase: .blocked,
            outcome: .blocked(reason: "App is currently locked")
        )
        #expect(session.userFacingStatus == "Needs attention")
    }
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `swift test --filter AppLayoutTests`
Expected: FAIL because the domain types do not exist yet.

- [ ] **Step 3: Write minimal implementation**

```swift
public enum AppLayout: String, Codable, CaseIterable, Sendable {
    case wholeAppSymlink
    case shellWithSymlinkedContents

    public var userFacingLabel: String { "Managed on external drive" }
}
```

```swift
public enum UpdatePhase: String, Codable, Sendable {
    case idle, readyForReview, preparing, applying, verifying, blocked, completed
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `swift test --filter AppLayoutTests`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add Sources/SymlinkAppUpdater/Domain Tests/SymlinkAppUpdaterTests/AppLayoutTests.swift
git commit -m "feat: add core domain models"
```

### Task 2: Implement App Discovery and Sparkle Detection

**Files:**
- Create: `Sources/SymlinkAppUpdater/Services/AppDiscoveryService.swift`
- Create: `Sources/SymlinkAppUpdater/Services/SparkleDetector.swift`
- Create: `Tests/SymlinkAppUpdaterTests/AppDiscoveryServiceTests.swift`

- [ ] **Step 1: Write the failing tests**

```swift
import Foundation
import Testing
@testable import SymlinkAppUpdater

struct AppDiscoveryServiceTests {
    @Test func detectsWholeAppSymlinkLayout() throws {
        let fixture = try DiscoveryFixture.makeWholeAppSymlink()
        let service = AppDiscoveryService(fileSystem: fixture.fileSystem)
        let apps = try service.scanApplications(at: fixture.applicationsURL)

        #expect(apps.count == 1)
        #expect(apps[0].layout == .wholeAppSymlink)
        #expect(apps[0].realBundleURL.path == fixture.realBundleURL.path)
    }

    @Test func detectsSparkleFromInfoPlist() throws {
        let detector = SparkleDetector()
        let bundleURL = try DiscoveryFixture.makeSparkleBundle()
        #expect(detector.isSparkleBacked(bundleURL: bundleURL))
    }
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `swift test --filter AppDiscoveryServiceTests`
Expected: FAIL because the discovery service and detector do not exist.

- [ ] **Step 3: Write minimal implementation**

```swift
public struct AppDiscoveryService {
    public func scanApplications(at applicationsURL: URL = URL(fileURLWithPath: "/Applications")) throws -> [ManagedApp] { ... }
}
```

```swift
public struct SparkleDetector {
    public func isSparkleBacked(bundleURL: URL) -> Bool { ... }
}
```

Implementation requirements:
- classify whole-app symlinks
- classify shell bundles whose `Contents` is a symlink
- resolve the real bundle URL
- derive a supported updater family of `.sparkle` when Sparkle markers are present

- [ ] **Step 4: Run test to verify it passes**

Run: `swift test --filter AppDiscoveryServiceTests`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add Sources/SymlinkAppUpdater/Services Tests/SymlinkAppUpdaterTests/AppDiscoveryServiceTests.swift
git commit -m "feat: add app discovery and sparkle detection"
```

### Task 3: Implement Layout Guard and Preflight Messaging

**Files:**
- Create: `Sources/SymlinkAppUpdater/Services/LayoutGuard.swift`
- Create: `Tests/SymlinkAppUpdaterTests/LayoutGuardTests.swift`

- [ ] **Step 1: Write the failing tests**

```swift
import Testing
@testable import SymlinkAppUpdater

struct LayoutGuardTests {
    @Test func immutableTargetBlocksUpdate() {
        let app = ManagedApp.preview(blockers: [.lockedByImmutableFlag])
        let result = LayoutGuard().preflight(app: app)
        #expect(result.status == .blocked)
        #expect(result.userFacingReason == "This app is currently locked and can't be updated safely.")
    }

    @Test func writableSparkleAppBecomesReadyForReview() {
        let app = ManagedApp.preview(updaterFamily: .sparkle, blockers: [])
        let result = LayoutGuard().preflight(app: app)
        #expect(result.status == .readyForReview)
    }
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `swift test --filter LayoutGuardTests`
Expected: FAIL because `LayoutGuard` and the preflight result types do not exist.

- [ ] **Step 3: Write minimal implementation**

```swift
public struct LayoutGuard {
    public func preflight(app: ManagedApp) -> PreflightResult { ... }
}
```

Implementation requirements:
- block immutable, missing-target, and non-writable states
- allow Sparkle-backed apps with no blockers into `readyForReview`
- produce plain-language reasons suitable for UI

- [ ] **Step 4: Run test to verify it passes**

Run: `swift test --filter LayoutGuardTests`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add Sources/SymlinkAppUpdater/Services/LayoutGuard.swift Tests/SymlinkAppUpdaterTests/LayoutGuardTests.swift
git commit -m "feat: add layout guard preflight checks"
```

### Task 4: Implement Update Session Coordination

**Files:**
- Create: `Sources/SymlinkAppUpdater/Services/UpdateSessionCoordinator.swift`
- Create: `Tests/SymlinkAppUpdaterTests/UpdateSessionCoordinatorTests.swift`

- [ ] **Step 1: Write the failing tests**

```swift
import Testing
@testable import SymlinkAppUpdater

struct UpdateSessionCoordinatorTests {
    @Test func reviewableSparkleAppStartsInReviewState() {
        let app = ManagedApp.preview(updaterFamily: .sparkle, blockers: [])
        let session = UpdateSessionCoordinator().prepareSession(for: app)
        #expect(session.phase == .readyForReview)
    }

    @Test func blockedAppCreatesBlockedSession() {
        let app = ManagedApp.preview(blockers: [.lockedByImmutableFlag])
        let session = UpdateSessionCoordinator().prepareSession(for: app)
        #expect(session.phase == .blocked)
    }
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `swift test --filter UpdateSessionCoordinatorTests`
Expected: FAIL because the coordinator does not exist.

- [ ] **Step 3: Write minimal implementation**

```swift
@MainActor
public struct UpdateSessionCoordinator {
    public func prepareSession(for app: ManagedApp) -> UpdateSession { ... }
}
```

Implementation requirements:
- run `LayoutGuard`
- map preflight outcome into a stable session phase
- include user-facing explanation strings for the review screen
- keep execution logic scaffolded for future real updater handoff

- [ ] **Step 4: Run test to verify it passes**

Run: `swift test --filter UpdateSessionCoordinatorTests`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add Sources/SymlinkAppUpdater/Services/UpdateSessionCoordinator.swift Tests/SymlinkAppUpdaterTests/UpdateSessionCoordinatorTests.swift
git commit -m "feat: add update session coordination"
```

### Task 5: Build the SwiftUI Menu Bar App Shell

**Files:**
- Modify: `Package.swift`
- Delete: `Sources/SymlinkAppUpdater/SymlinkAppUpdater.swift`
- Create: `Sources/SymlinkAppUpdater/App/SymlinkAppUpdaterApp.swift`
- Create: `Sources/SymlinkAppUpdater/App/AppStore.swift`
- Create: `Sources/SymlinkAppUpdater/UI/RootMenuView.swift`
- Create: `Sources/SymlinkAppUpdater/UI/ManagedAppRowView.swift`
- Create: `Sources/SymlinkAppUpdater/UI/AppDetailView.swift`
- Create: `Sources/SymlinkAppUpdater/UI/UpdateSessionView.swift`

- [ ] **Step 1: Write the failing test or compile target expectation**

For the UI shell, use a build-based gate because the primary requirement is package-integrated SwiftUI app composition:

Run: `swift build`
Expected: FAIL after replacing the placeholder entry point and before the new app files exist.

- [ ] **Step 2: Write minimal implementation**

```swift
@main
struct SymlinkAppUpdaterApp: App {
    @State private var store = AppStore()

    var body: some Scene {
        MenuBarExtra("Symlink App Updater", systemImage: "externaldrive.badge.checkmark") {
            RootMenuView(store: store)
        }
        .menuBarExtraStyle(.window)
    }
}
```

Implementation requirements:
- use an observable app store
- load discovered apps on launch and refresh
- surface managed app list, detail panel, and current session scaffold
- keep copy plain and user-facing

- [ ] **Step 3: Run build to verify it passes**

Run: `swift build`
Expected: PASS

- [ ] **Step 4: Commit**

```bash
git add Package.swift Sources/SymlinkAppUpdater
git commit -m "feat: add menu bar app shell"
```

### Task 6: Add README and Final Verification

**Files:**
- Create: `README.md`
- Modify: `progress.md`
- Modify: `task_plan.md`

- [ ] **Step 1: Write README content**

Document:
- what the project is
- current v1 scope
- how discovery works
- what is not implemented yet
- safe local commands for build and tests

- [ ] **Step 2: Run final verification**

Run: `swift test`
Expected: PASS

Run: `swift build`
Expected: PASS

- [ ] **Step 3: Update planning files**

Mark completed phases in `task_plan.md` and summarize verification evidence in `progress.md`.

- [ ] **Step 4: Commit**

```bash
git add README.md task_plan.md progress.md
git commit -m "docs: add project readme and verification notes"
```
