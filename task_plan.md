# Task Plan

## Goal
Build a new menu bar macOS app project that manages updates for external-drive, symlink-backed apps, with the current sub-workstream focused on automatic post-update repair of supported `/Applications` entry drift after a managed update completes.

## Workstream
- Name: `feature/post-update-repair`
- Risk: Medium
- Verification target: targeted tests plus a safe local package build

## Phases
- [x] Create the new project repository and branch.
- [x] Move the design spec into the new project's docs structure.
- [x] Initialize planning files for the new project.
- [x] Write the implementation plan in `docs/superpowers/plans`.
- [x] Implement the package structure and core models/services.
- [x] Implement the SwiftUI menu bar shell and primary views.
- [x] Add targeted tests for discovery, layout classification, and preflight logic.
- [x] Run safe verification commands and summarize remaining gaps.
- [x] Write execution-engine design and implementation docs.
- [x] Add failing tests for artifact staging, managed replacement, and rollback.
- [x] Implement managed Sparkle execution services and coordinator integration.
- [x] Re-run safe verification and update docs.
- [x] Design the post-update repair slice and write the spec.
- [x] Write the post-update repair implementation plan.
- [x] Add failing tests for drift classification and repair.
- [x] Implement repair services and coordinator integration.
- [x] Re-run safe verification and update docs.

## Scope for This Turn
- Extend the existing standalone Swift package project under `/Volumes/SSD/Projects/SymlinkAppUpdater`
- Add docs under `docs/superpowers/specs` and `docs/superpowers/plans` for the post-update repair slice
- Define automatic repair behavior for supported entry drift on top of the existing managed execution flow

## Non-Goals for This Turn
- Packaging, signing, notarization, installer creation, or release validation
- Modifying installed apps on disk
- Supporting non-Sparkle updater families beyond classification
- Supporting `.dmg`, `.pkg`, delta updates, or Sparkle signature verification
- Repairing real bundle contents on the external target

## Risks
- A separate controller app cannot trivially hijack every native updater path, so the first implementation should emphasize discovery, preflight, explanation, and session orchestration rather than claiming universal update execution.
- SwiftUI menu bar app structure must remain buildable as a Swift package without relying on an Xcode project.
- Verification must avoid disturbing installed apps or bundle identities on this Mac.
- Replacement logic must be tested only on temporary fixture bundles in this conversation.
- Repair logic must stay narrowly scoped to supported entry drift or it will become too risky for automatic execution.

## Delivery Summary
- Outcome: The project now includes automatic post-update repair for supported `/Applications` entry drift, including drift classification, quarantined repair actions, and coordinator-level re-verification that can turn safe drift back into a completed session.
- Not done: Real installed-app execution still has not been exercised in this conversation, and the product still lacks persistent history, `.dmg`/`.pkg` handling, and broader repair coverage beyond supported entry drift.
- Files touched: package manifest, docs, README, domain models, services, SwiftUI app/store/views, and Swift Testing suites.
- Validation: Verified by test and build using fresh `swift test --filter UpdateSessionCoordinatorTests`, fresh `swift test`, and fresh `swift build`.
- Risks: The managed execution and repair paths are still only validated on temp fixtures, and automatic repair remains intentionally narrow to avoid unsafe bundle mutation.
- Next action for the user: Continue with the next workstream, ideally persistent session history or broader updater support.

## 2026-04-04 Packaging Slice

- Workstream: `release/local-package`
- Risk: Medium
- Verification target: release build, bundle structure validation, and local launch smoke test without installation

- [x] Add a repeatable local packaging script under `scripts/`.
- [x] Define bundle metadata for a menu bar `.app`, including `LSUIElement`.
- [x] Produce a local app bundle under `dist/`.
- [x] Produce a local zip archive for the app bundle under `dist/`.
- [x] Validate the generated `Info.plist` and bundle structure.
- [x] Smoke-test the packaged app by launching the bundled executable and confirming it stays alive briefly.
- [x] Update README and project records with local packaging instructions and boundaries.
