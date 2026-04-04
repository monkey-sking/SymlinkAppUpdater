# Symlink App Updater Design

**Date:** 2026-04-01
**Workstream:** `feature/symlink-app-updater`
**Stage:** product -> design
**Audience:** advanced everyday macOS users who install apps to an external drive but do not want to manage symlinks, bundle layouts, or updater internals themselves.

## Problem

Some macOS users keep apps on an external drive and expose them through `/Applications` using either:

- a whole-app symbolic link, or
- a shell bundle in `/Applications` whose `Contents` points to the real bundle on the external drive.

Many app updaters are not designed for these layouts. The app may detect an update correctly, but the installation step can:

- fail when moving or replacing the real bundle,
- recreate the app as a local bundle in `/Applications`,
- break the symlink-backed layout,
- leave the user unsure which copy is actually current.

The product solves the update-management part of this workflow. It does not replace the app's native update detection and it is not a general installer.

## Product Definition

Symlink App Updater is a menu bar app that manages updates for already-installed symlink-backed macOS apps. When a supported app's own updater detects a new version, the product:

1. inspects the app's actual installation layout,
2. explains the consequences of a normal update in plain language,
3. asks the user for confirmation,
4. runs a controlled update flow designed to preserve the external-drive installation model,
5. verifies the result before reporting success.

The product promise is not "every app can always be updated automatically." The product promise is:

- preserve the external-drive install layout whenever it is safe to do so,
- block unsafe updates before the user commits,
- verify the final state and explain the outcome clearly.

## Target User

The first release targets advanced everyday users:

- comfortable installing apps and using external drives,
- not interested in understanding symlink mechanics,
- willing to confirm an update,
- expecting the product to explain risk in plain language and keep the system tidy.

The first release is not optimized for IT fleet management, developer-heavy diagnostics, or enterprise policy controls.

## First Release Scope

### Supported

- app entry points under `/Applications`
- whole-app symlink layouts
- shell bundle plus symlinked `Contents` layouts
- apps using Sparkle as the updater family
- user-confirmed, interactive update sessions

### Not Supported in v1

- App Store apps
- package-installer based updates
- first-time installs
- migrating local apps to an external drive
- installing new apps directly from DMG or zip
- unattended background auto-update
- system apps or apps on read-only system locations
- non-Sparkle updater families beyond identification and "not yet supported" messaging

## User Experience

### Menu Bar Overview

The menu bar app stays compact and action-oriented.

Primary sections:

- apps needing attention
- recent results
- view all managed apps
- settings

The top-level menu should prioritize user state, not internal process detail.

### Managed App List

Each app row should show only the most useful status:

- app name and icon
- install status: `Managed on external drive`, `Needs attention`, `Unsupported`, or `Layout issue`
- update status: `Up to date`, `Update found`, `Needs confirmation`, or `Last update failed`

Avoid exposing technical labels such as "bundle path," "symlink," or "volume identifier" in the primary list.

### Update Explanation View

When a supported app reports an update, the product presents a short confirmation screen explaining:

- where the app really lives now
- what could happen if the original updater runs without help
- what Symlink App Updater will do to keep the external-drive setup intact

The confirmation card should include:

- app name
- current version
- available version
- expected install location after update
- whether the current external-drive setup will be preserved
- whether recovery is available if the update fails

### In-Progress View

The update progress view should not become a log console. It should show four user-readable phases:

1. Checking current install layout
2. Preparing safe update
3. Applying new version
4. Verifying update result

If a phase fails, show a direct explanation and whether the previous version remains usable.

### Result View

Success view should confirm:

- updated version
- still stored on external drive
- ready to open

Failure view should confirm:

- which phase failed
- whether the app is still usable
- the recommended next step

## Internal Architecture

The system should be split into six focused modules.

### 1. App Discovery

Responsibilities:

- scan `/Applications`
- detect supported entry points
- resolve the user-facing app entry path and the real bundle path
- classify layout type
- capture location and writability state
- identify obvious blockers such as immutable flags or missing targets
- identify updater family when possible

Normalized app record fields should include:

- display app name
- entry path in `/Applications`
- real bundle path
- layout type
- volume identity and mount state
- writability state
- lock/blocker indicators
- updater family

This module only discovers and normalizes state. It does not execute updates.

### 2. Layout Guard

Responsibilities:

- preflight the current layout before any update starts
- determine whether the app can be updated safely
- translate filesystem and layout details into product-level status

Example outcomes:

- safe to update
- needs user confirmation
- blocked because target is locked
- blocked because external drive is not writable
- blocked because layout is incomplete or unsupported

This module exists to prevent "try and see" behavior.

### 3. Updater Adapter Layer

Responsibilities:

- provide a common contract for updater families
- detect or subscribe to native updater state
- obtain update metadata
- prepare or trigger installation
- report installation phase progress

The first release should implement only `SparkleAdapter`.

The adapter contract should be designed so future adapters can be added without reshaping the rest of the system.

### 4. Update Session Coordinator

Responsibilities:

- create a single update session for one app
- select the strategy based on layout type and updater adapter
- orchestrate the full update lifecycle
- keep a recovery-aware state machine
- surface stable, user-facing progress states to the UI

This is the orchestration brain. It should own:

- session identity
- current phase
- preflight result
- execution strategy
- verification result
- recovery or repair outcome

### 5. Verifier and Repair

Responsibilities:

- validate that the update really produced the new version
- verify that the app entry path still works
- verify that the app still lives on the external drive
- detect accidental local replacement in `/Applications`
- perform safe repair for limited, known-good drift cases

The UI must not report success unless verification passes.

Possible final states:

- success and preserved layout
- success with repaired layout
- failed but original version preserved
- failed and requires manual action

### 6. UI and History

Responsibilities:

- present product state in user language
- show pending actions and recent outcomes
- display the last update sessions
- avoid raw logs in primary views

History should preserve enough structured detail for support and debugging, but default surfaces should stay user-focused.

## Data Flow

The expected v1 data flow is:

1. App Discovery scans and normalizes managed apps.
2. Layout Guard computes current health and update readiness.
3. SparkleAdapter reports update availability and metadata for supported apps.
4. The user opens the app's update explanation view and confirms.
5. Update Session Coordinator runs the controlled update session.
6. Verifier and Repair validates the result and repairs limited known drift where safe.
7. UI and History present the final outcome.

## Update Strategy

The recommended v1 product approach is:

- primary path: layout-aware update assistant
- fallback path: post-update repair for limited known breakage

This avoids two bad extremes:

- blindly wrapping every updater type,
- waiting for breakage and only fixing after the user is confused.

The product should prefer controlled, layout-aware updates, while still retaining a narrow recovery path if the original updater already disrupted the layout.

## Failure Model

The failure strategy should be explicit and conservative.

### 1. Block Before Risky Updates

Do not start an update if preflight detects:

- missing external drive
- non-writable real bundle or parent directory
- immutable or otherwise locked app state
- broken or incomplete symlink-backed structure
- unsupported updater family

Users should see a plain-language explanation before any destructive step occurs.

### 2. Keep a Recoverable Path During Update

The update flow should never assume success before verification.

Requirements:

- avoid breaking the entry path up front
- avoid deleting the last working version before the new version is in a verifiable state
- keep track of which state can be restored if the next step fails

### 3. Verify Before Success

Do not report success until all of the following are true:

- the installed version changed to the expected new version
- the `/Applications` entry path still resolves correctly
- the app still executes from the external-drive-backed target
- no unintended local replacement bundle remains in place of the managed entry

If verification fails, the session should be marked `Needs repair` or `Failed`, not `Completed`.

## Product Language

Primary user-facing surfaces should avoid implementation terms unless the user opens a lower-priority detail view.

Prefer:

- "stored on your external drive"
- "keeps your current setup"
- "currently locked"
- "can't update safely right now"

Avoid in the main flow:

- bundle
- symlink
- mount point
- replacement directory
- volume identifier

Technical details can exist in a secondary "details" view for troubleshooting.

## Acceptance Criteria for v1

The first release is successful if it can:

1. detect managed apps in the two supported layout types
2. identify Sparkle-backed apps among them
3. explain update risk and expected behavior in plain language
4. block obviously unsafe updates before execution
5. complete a supported update flow while preserving the external-drive layout
6. detect and clearly report when an update falls out of the supported path
7. verify the final result before calling the update complete

## Risks

### Product Risks

- some apps may use Sparkle in ways that still need app-specific handling
- external-drive writability and macOS file flags can differ across user machines
- users may expect "all apps" support if the product messaging is too broad

### Design Risks

- exposing too much low-level detail will make the app feel like a developer tool
- hiding too much detail will make failures feel mysterious
- broadening v1 beyond Sparkle will reduce reliability sharply

## Deliberate Non-Goals

The product is not, in v1:

- a general-purpose app installer
- a migration wizard for moving apps to external drives
- a package manager
- a background auto-updater for every updater family
- a fleet-management tool

## Recommended Next Step

The next phase should create an implementation plan for a menu bar app with:

- discovery and layout classification
- Sparkle-backed app identification
- preflight safety engine
- single-app update session orchestration
- verification and history

That plan should keep the adapter surface open for future updater families, but scope the first implementation strictly to Sparkle.
