# Sparkle Execution Design

**Date:** 2026-04-02
**Workstream:** `feature/sparkle-execution`
**Stage:** product -> design -> backend/test
**Audience:** advanced everyday macOS users who want a symlink-backed app manager to complete a safe update flow without silently breaking the external-drive layout.

## Problem

The current product can discover Sparkle-backed apps, load appcast metadata, and prepare a managed workspace, but it still stops at `handoffReady`.

That is not sufficient for the product promise. A separate controller app cannot reliably depend on the target app's in-process Sparkle updater to preserve external-drive layouts. The controller needs its own managed execution path that uses Sparkle metadata for discovery while keeping bundle replacement, verification, and rollback under its own control.

## Approaches Considered

### 1. Drive the target app's native Sparkle updater

Pros:

- minimal custom install code
- stays closest to how the target app already updates

Cons:

- difficult to coordinate across process boundaries
- weak guarantees about where the new bundle lands
- hard to test safely without touching real installed apps

This is not the recommended path.

### 2. Build a managed Sparkle execution engine

Pros:

- the controller owns download staging, replacement, verification, and rollback
- easier to keep the real bundle on the external target path
- can be exercised entirely on temporary fixtures in this conversation

Cons:

- requires custom artifact staging and replacement logic
- v1 must narrow supported artifact formats

This is the recommended path.

### 3. Stay diagnostic-only and ask the user to finish updates manually

Pros:

- very low implementation cost
- minimal safety risk in the short term

Cons:

- does not materially advance the product
- leaves the most failure-prone step outside product control

This is not enough for the intended product direction.

## Outcome

This slice adds a managed Sparkle execution engine that can:

1. take a prepared managed session plus a Sparkle update offer
2. stage the offered artifact into the managed workspace
3. resolve an updated `.app` bundle from a supported artifact format
4. back up the current real bundle into recovery
5. replace the real bundle at the managed external-drive target
6. verify that the updated bundle version and managed layout still match expectations
7. roll back from recovery if replacement fails after the original bundle was moved

## Scope

### Included

- managed execution for Sparkle-backed apps only
- artifact staging into the workspace downloads folder
- support for direct `.app` artifacts and `.zip` artifacts that contain an `.app`
- staged bundle resolution into the workspace staging folder
- bundle replacement at `ManagedApp.realBundleURL`
- recovery backup under the workspace recovery folder
- post-install verification of version and managed layout
- tests using temporary fixtures only
- session coordinator support for a fully completed managed execution path

### Excluded

- touching any real installed app on this Mac
- privileged helpers or authorization prompts
- `.dmg`, `.pkg`, delta updates, or Sparkle signature validation
- non-Sparkle updater families
- persistent history, telemetry, or UI polish beyond what is needed to surface the new execution result

## Design

### 1. Managed Artifact Staging

Add a `ManagedSparkleArtifactService` responsible for turning an update offer into a staged `.app` bundle inside the workspace.

Responsibilities:

- fetch or copy the artifact into `workspace.downloadsURL`
- extract `.zip` artifacts into `workspace.stagingURL`
- accept direct `.app` bundle URLs without archive extraction
- resolve the single staged `.app` bundle that should be installed

The service should expose small injected seams for data loading and archive extraction so tests remain deterministic.

### 2. Managed Bundle Replacement

Add a `ManagedBundleInstaller` responsible for controlled filesystem replacement.

Responsibilities:

- move the current real bundle into `workspace.recoveryURL`
- move the staged bundle into the original `realBundleURL`
- preserve the existing symlink entry layout by only replacing the real bundle target
- attempt rollback if the staged move fails after the original bundle has already been relocated

This service owns filesystem mutation. It should not know about appcast parsing or UI state.

### 3. Update Verification

Extend verification so the execution path can confirm:

- the installed bundle version matches the update offer's available version when one exists
- the app entry still resolves to the expected managed target
- the real app still lives outside `Applications`
- no unexpected local replacement copy occupies the managed entry path

This should produce a `VerificationReport` that the session can show directly.

### 4. Execution Coordinator

Extend `UpdateSessionCoordinator` with a managed execution path that:

1. validates preflight
2. prepares the workspace
3. resolves the current Sparkle update offer
4. stages the artifact
5. installs the staged bundle
6. verifies the final result
7. returns a `completed` session on success or a failed session with a user-facing reason on error

The coordinator remains an orchestrator. It should delegate artifact staging, installation, and verification to focused services.

### 5. Failure Handling and Rollback

Failure behavior should be explicit:

- if the offer has no download URL, fail before any filesystem mutation
- if artifact extraction does not yield an `.app`, fail before any filesystem mutation
- if backup succeeds but replacement fails, restore the original bundle from recovery
- if verification fails after replacement, keep the recovered original bundle available and surface the verification failure clearly

## Acceptance Criteria

This slice is successful if:

1. a local Sparkle fixture can point to a file-backed artifact URL
2. a supported artifact can be staged into the workspace and resolved to a bundle in tests
3. executing the managed flow replaces the temporary real bundle with the staged version in tests
4. the final verification report confirms the updated version and managed layout in tests
5. rollback restores the original bundle when replacement fails in tests
6. `swift test` and `swift build` pass without touching installed apps

## Risks

- archive handling can sprawl quickly; v1 should stay narrow and support only `.zip` plus direct `.app`
- version verification must read the replaced bundle from disk instead of trusting stale in-memory metadata
- real-world Sparkle artifacts may require signature or delta handling later; that is intentionally deferred in this slice
