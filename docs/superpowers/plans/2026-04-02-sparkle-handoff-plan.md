# Sparkle Handoff Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add Sparkle feed-backed update metadata and a handoff-ready session state to the existing managed update flow without performing real installation.

**Architecture:** Keep Sparkle parsing and metadata loading in small pure services with injected data loading, then flow a typed update-offer model through the app store, session coordinator, and SwiftUI views. The managed update path remains non-destructive: it stops at a verified, workspace-prepared handoff stage.

**Tech Stack:** Swift 6.3, SwiftPM executable package, SwiftUI, Observation, Foundation, Swift Testing

---

### Task 1: Add Sparkle Update Offer Domain Types

**Files:**
- Create: `Sources/SymlinkAppUpdater/Domain/UpdateAvailability.swift`
- Create: `Sources/SymlinkAppUpdater/Domain/ManagedUpdateOffer.swift`
- Modify: `Sources/SymlinkAppUpdater/Domain/ManagedApp.swift`
- Test: `Tests/SymlinkAppUpdaterTests/SparkleAdapterTests.swift`

- [ ] **Step 1: Write the failing test**

```swift
import Foundation
import Testing
@testable import SymlinkAppUpdater

struct SparkleAdapterTests {
    @Test func missingFeedURLReturnsUnavailableOffer() {
        let app = ManagedApp.preview(updaterFamily: .sparkle)
        let adapter = SparkleAdapter(feedLocator: .init(feedURLProvider: { _ in nil }))

        let offer = adapter.updateOffer(for: app)

        #expect(offer.availability == .unavailable)
        #expect(offer.availableVersion == nil)
    }
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `swift test --filter SparkleAdapterTests`
Expected: FAIL because the new offer types and adapter do not exist yet.

- [ ] **Step 3: Write minimal implementation**

Add a small availability enum and a `ManagedUpdateOffer` model carrying:

- current version
- available version
- feed URL
- release notes URL
- download URL
- availability state
- summary text

- [ ] **Step 4: Run test to verify it passes**

Run: `swift test --filter SparkleAdapterTests`
Expected: PASS

### Task 2: Parse Sparkle Appcasts

**Files:**
- Create: `Sources/SymlinkAppUpdater/Services/SparkleFeedLocator.swift`
- Create: `Sources/SymlinkAppUpdater/Services/SparkleAppcastParser.swift`
- Modify: `Tests/SymlinkAppUpdaterTests/DiscoveryFixture.swift`
- Modify: `Tests/SymlinkAppUpdaterTests/SparkleAdapterTests.swift`

- [ ] **Step 1: Write the failing tests**

Add tests proving:

- a Sparkle bundle exposes `SUFeedURL`
- a valid appcast fixture yields the newest version
- a current version equal to the newest item yields `upToDate`

- [ ] **Step 2: Run test to verify it fails**

Run: `swift test --filter SparkleAdapterTests`
Expected: FAIL because the feed locator and parser do not exist.

- [ ] **Step 3: Write minimal implementation**

Implement:

- `SparkleFeedLocator.feedURL(for:)`
- `SparkleAppcastParser.parse(data:)`
- a parser that extracts common Sparkle enclosure attributes:
  - `sparkle:version`
  - `sparkle:shortVersionString`
  - `url`

- [ ] **Step 4: Run test to verify it passes**

Run: `swift test --filter SparkleAdapterTests`
Expected: PASS

### Task 3: Add Sparkle Adapter and Handoff State

**Files:**
- Create: `Sources/SymlinkAppUpdater/Services/SparkleAdapter.swift`
- Modify: `Sources/SymlinkAppUpdater/Domain/UpdatePhase.swift`
- Modify: `Sources/SymlinkAppUpdater/Domain/UpdateSession.swift`
- Modify: `Sources/SymlinkAppUpdater/Services/UpdateSessionCoordinator.swift`
- Modify: `Tests/SymlinkAppUpdaterTests/UpdateSessionCoordinatorTests.swift`

- [ ] **Step 1: Write the failing tests**

Add tests proving:

- a reviewable Sparkle app includes an `updateOffer` in the prepared session
- preparing the workspace advances the phase to `handoffReady`
- the session detail message mentions the available version when one exists

- [ ] **Step 2: Run test to verify it fails**

Run: `swift test --filter UpdateSessionCoordinatorTests`
Expected: FAIL because the session model and coordinator do not yet carry update offers or the new phase.

- [ ] **Step 3: Write minimal implementation**

Wire `SparkleAdapter` into `UpdateSessionCoordinator` so that:

- `prepareSession(for:)` attaches offer metadata
- `prepareWorkspace(for:)` produces `.handoffReady`
- unsupported or unavailable metadata falls back to plain review messaging without breaking the session

- [ ] **Step 4: Run test to verify it passes**

Run: `swift test --filter UpdateSessionCoordinatorTests`
Expected: PASS

### Task 4: Show Sparkle Update Metadata in the UI

**Files:**
- Modify: `Sources/SymlinkAppUpdater/App/AppStore.swift`
- Modify: `Sources/SymlinkAppUpdater/Sources/SymlinkAppUpdater/UI/AppDetailView.swift`
- Modify: `Sources/SymlinkAppUpdater/Sources/SymlinkAppUpdater/UI/ManagedAppRowView.swift`
- Modify: `Sources/SymlinkAppUpdater/Sources/SymlinkAppUpdater/UI/UpdateSessionView.swift`
- Modify: `README.md`

- [ ] **Step 1: Add the failing compile expectation**

Add references in the views to:

- current update status
- available version
- handoff-ready state

Expected: `swift build` fails until the store and view models expose the new metadata.

- [ ] **Step 2: Run build to verify it fails**

Run: `swift build`
Expected: FAIL with missing properties or mismatched session state.

- [ ] **Step 3: Write minimal implementation**

Update the store and views so:

- list rows can show `Update found`, `Up to date`, or `Update details unavailable`
- the detail card can show the available version
- the session view can show a `Ready for native handoff` message

- [ ] **Step 4: Run test and build to verify it passes**

Run:

```bash
swift test
swift build
```

Expected: PASS
