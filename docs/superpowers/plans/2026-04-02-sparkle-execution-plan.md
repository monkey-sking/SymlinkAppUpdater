# Sparkle Execution Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a managed Sparkle execution flow that stages a supported artifact, replaces the real bundle at the managed target path, verifies the result, and rolls back on replacement failure, all while testing only against temporary fixtures.

**Architecture:** Keep the execution path split into three focused services: artifact staging, bundle replacement, and post-install verification. The session coordinator orchestrates those services and translates success or failure into product-facing session state.

**Tech Stack:** Swift 6.3, SwiftPM executable package, SwiftUI, Observation, Foundation, Swift Testing

---

### Task 1: Add Execution Domain Types

**Files:**
- Create: `Sources/SymlinkAppUpdater/Domain/ManagedStagedArtifact.swift`
- Create: `Sources/SymlinkAppUpdater/Domain/ManagedInstallReceipt.swift`
- Modify: `Sources/SymlinkAppUpdater/Domain/UpdateOutcome.swift`
- Test: `Tests/SymlinkAppUpdaterTests/ManagedSparkleExecutorTests.swift`

- [ ] **Step 1: Write the failing tests**

Add tests that expect:

- a missing download URL fails with a user-facing execution error
- a successful execution returns a receipt with recovery and installed bundle paths

- [ ] **Step 2: Run test to verify it fails**

Run: `swift test --filter ManagedSparkleExecutorTests`
Expected: FAIL because the new execution types and executor do not exist yet.

- [ ] **Step 3: Write minimal implementation**

Add narrow execution models that carry:

- downloaded artifact location
- staged bundle location
- recovery bundle location
- installed bundle location
- installed version when known

- [ ] **Step 4: Run test to verify it passes**

Run: `swift test --filter ManagedSparkleExecutorTests`
Expected: PASS

### Task 2: Stage Supported Sparkle Artifacts

**Files:**
- Create: `Sources/SymlinkAppUpdater/Services/ManagedSparkleArtifactService.swift`
- Modify: `Tests/SymlinkAppUpdaterTests/DiscoveryFixture.swift`
- Modify: `Tests/SymlinkAppUpdaterTests/ManagedSparkleExecutorTests.swift`

- [ ] **Step 1: Write the failing tests**

Add tests proving:

- a local `.app` artifact is copied into the workspace and resolved as the staged bundle
- a local `.zip` artifact is extracted into the staging folder and resolves exactly one `.app`
- an artifact without an `.app` fails before install

- [ ] **Step 2: Run test to verify it fails**

Run: `swift test --filter ManagedSparkleExecutorTests`
Expected: FAIL because the staging service does not exist.

- [ ] **Step 3: Write minimal implementation**

Implement staging that:

- copies file-backed artifacts into `workspace.downloadsURL`
- supports direct `.app` bundles
- extracts `.zip` archives into `workspace.stagingURL`
- resolves the staged `.app` bundle for installation

- [ ] **Step 4: Run test to verify it passes**

Run: `swift test --filter ManagedSparkleExecutorTests`
Expected: PASS

### Task 3: Replace the Managed Bundle with Rollback

**Files:**
- Create: `Sources/SymlinkAppUpdater/Services/ManagedBundleInstaller.swift`
- Modify: `Tests/SymlinkAppUpdaterTests/ManagedSparkleExecutorTests.swift`

- [ ] **Step 1: Write the failing tests**

Add tests proving:

- the current real bundle is moved into recovery before replacement
- the staged bundle is installed at the original real bundle path
- if replacement fails after backup, the original bundle is restored

- [ ] **Step 2: Run test to verify it fails**

Run: `swift test --filter ManagedSparkleExecutorTests`
Expected: FAIL because the installer does not exist.

- [ ] **Step 3: Write minimal implementation**

Implement a focused installer that:

- moves the current bundle into recovery
- moves the staged bundle into the real bundle location
- restores the backup on replacement failure

- [ ] **Step 4: Run test to verify it passes**

Run: `swift test --filter ManagedSparkleExecutorTests`
Expected: PASS

### Task 4: Orchestrate Managed Sparkle Execution

**Files:**
- Create: `Sources/SymlinkAppUpdater/Services/ManagedSparkleExecutor.swift`
- Modify: `Sources/SymlinkAppUpdater/Services/ManagedUpdateVerifier.swift`
- Modify: `Sources/SymlinkAppUpdater/Services/UpdateSessionCoordinator.swift`
- Modify: `Tests/SymlinkAppUpdaterTests/UpdateSessionCoordinatorTests.swift`
- Modify: `Tests/SymlinkAppUpdaterTests/ManagedUpdateVerifierTests.swift`

- [ ] **Step 1: Write the failing tests**

Add tests proving:

- a prepared Sparkle app can complete the managed execution path with a local artifact
- the final session is `completed`
- the verification report confirms both updated version and layout
- a missing artifact or staging failure surfaces a failed user-facing outcome

- [ ] **Step 2: Run test to verify it fails**

Run: `swift test --filter UpdateSessionCoordinatorTests --filter ManagedUpdateVerifierTests`
Expected: FAIL because the coordinator and verifier do not support the new execution path.

- [ ] **Step 3: Write minimal implementation**

Wire the executor into the coordinator so that:

- the coordinator resolves a Sparkle offer
- the executor stages and installs the offered artifact
- the verifier checks the installed version and layout
- success returns a completed session
- failure returns a failed session with a clear reason

- [ ] **Step 4: Run test to verify it passes**

Run: `swift test --filter UpdateSessionCoordinatorTests --filter ManagedUpdateVerifierTests`
Expected: PASS

### Task 5: Update Docs and Re-Verify

**Files:**
- Modify: `README.md`
- Modify: `task_plan.md`
- Modify: `progress.md`
- Modify: `findings.md`

- [ ] **Step 1: Update documentation**

Document the new execution boundary:

- what is now implemented
- what artifact formats are supported
- what remains intentionally out of scope

- [ ] **Step 2: Run full safe verification**

Run:

```bash
swift test
swift build
```

Expected: PASS
