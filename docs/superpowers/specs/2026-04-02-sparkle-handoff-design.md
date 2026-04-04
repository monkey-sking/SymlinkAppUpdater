# Sparkle Handoff Design

**Date:** 2026-04-02
**Workstream:** `feature/symlink-app-updater`
**Stage:** product -> design -> backend/frontend
**Audience:** advanced everyday macOS users who want to see whether a Sparkle-backed app really has an update and what the managed update path would do before any installation step begins.

## Problem

The current product can classify managed apps, check whether their layout is safe, and prepare a local workspace, but it still lacks the next user-visible layer:

- it does not know whether a Sparkle-backed app actually has an update available
- it does not show the current version and available version as one coherent update card
- it does not model a real handoff state between "managed workspace is ready" and "native updater would install now"

Without this layer, the app still behaves like a diagnostic shell rather than a true update manager.

## Outcome

This slice adds a real Sparkle metadata path without performing installation in this conversation.

The product should be able to:

1. discover a Sparkle feed URL from a managed app
2. load and parse Sparkle appcast data through a testable service boundary
3. determine whether an update is available for the current installed version
4. show the available version and feed-backed update state in the UI
5. create a session state that is explicitly ready for native handoff once the workspace is prepared

## Scope

### Included

- feed URL extraction from Sparkle-backed bundles
- appcast parsing from XML data
- choosing the newest applicable appcast item
- update-availability state for one managed app
- detail-view cards that show current version, available version, and update status
- session-state support for a `handoffReady` stage after workspace preparation
- tests using local fixtures and injected loaders

### Excluded

- performing the real Sparkle installation
- replacing, moving, or deleting installed apps
- post-install repair execution
- persistent history or caching
- non-Sparkle updater families

## Design

### 1. Sparkle Metadata Layer

Add a focused adapter stack:

- `SparkleFeedLocator`: reads `SUFeedURL` from the app bundle
- `SparkleAppcastParser`: parses appcast XML into typed items
- `SparkleAdapter`: orchestrates feed lookup, loading, parsing, and version comparison

The adapter returns product-facing metadata, not raw XML structures.

### 2. Update Offer Model

Add a domain model for a feed-backed update offer with:

- current installed version
- available version
- release notes URL if present
- download URL if present
- source feed URL
- availability state: `upToDate`, `updateAvailable`, `unsupported`, or `unavailable`

This model gives the UI and the session coordinator one stable contract.

### 3. Session Handoff State

Extend the session model so a reviewable Sparkle app can move through:

1. review
2. workspace prepared
3. ready for native handoff

The final state in this slice is not "completed". It is "ready for the app's native updater to continue under managed supervision."

### 4. UI Changes

The app detail surface should add:

- current version
- available version
- update status
- a short Sparkle status summary such as "Update found" or "No update found"

The session view should show whether the handoff can proceed and what data is already known from the feed.

### 5. Failure Handling

If the feed URL is missing, unreadable, or unparsable:

- do not mark the app as broken if the layout is otherwise healthy
- mark update metadata as unavailable
- keep the explanation plain: the app is managed, but update details could not be loaded yet

## Acceptance Criteria

This slice is successful if:

1. a Sparkle-backed managed app exposes its feed URL and current version in code
2. a valid appcast fixture produces an available-version result in tests
3. an app with the latest version produces an `upToDate` result in tests
4. the app detail UI can show a feed-backed update card without relying on live network access
5. workspace preparation can advance the session into a `handoffReady` state with update metadata attached
6. `swift test` and `swift build` pass without touching installed apps

## Risks

- Sparkle feeds vary in XML shape; v1 parsing should focus on the common enclosure-based format
- version comparison can drift if the feed mixes semantic and build-style versions; tests should define the initial comparison behavior clearly
- live fetching should stay behind an injected boundary so tests remain deterministic
