# Progress

## 2026-04-01

- Created `/Volumes/SSD/Projects/SymlinkAppUpdater`.
- Initialized a new git repository and switched to `feature/symlink-app-updater`.
- Created a Swift package executable skeleton.
- Prepared project-local docs directories for specs and plans.
- Started migrating the approved design into the new project.
- Wrote the design spec to `docs/superpowers/specs/2026-04-01-symlink-app-updater-design.md`.
- Wrote the implementation plan to `docs/superpowers/plans/2026-04-01-symlink-app-updater-plan.md`.
- Added tested domain models for layouts, blockers, preflight, and update sessions.
- Added tested discovery logic for whole-app symlinks, shell bundles with symlinked `Contents`, Sparkle detection, missing targets, and immutable targets.
- Added tested layout guard and update session coordination.
- Replaced the placeholder executable with a SwiftUI `MenuBarExtra` app shell, observable store, and primary views for app list, detail, and managed update-plan review.
- Added `README.md` documenting MVP scope and safe local commands.
- Verification: `swift test` passed with 12 tests in 4 suites; `swift build` passed for the full package.

## 2026-04-02

- Extended managed app discovery to capture the current installed version from each bundle.
- Added domain models for managed update plans, staged steps, verification checks, and prepared workspaces.
- Implemented `ManagedUpdatePlanner`, `ManagedUpdateWorkspaceService`, and `ManagedUpdateVerifier`.
- Upgraded `UpdateSessionCoordinator` from a pure placeholder into a reviewable plan generator plus safe workspace-preparation path.
- Updated the SwiftUI detail and session surfaces to show plan summary, staged progress, baseline verification, and prepared workspace paths.
- Added tests for version discovery, managed update planning, workspace preparation, and layout verification drift detection.
- Verification: fresh `swift test` passed with 17 tests in 7 suites; fresh `swift build` passed for the full package.
- Added a scoped Sparkle handoff design and implementation plan in `docs/superpowers`.
- Implemented feed URL discovery, appcast parsing, typed update offers, and a `SparkleAdapter` with injected feed loading.
- Extended session coordination so a prepared Sparkle app can enter a `handoffReady` state with available-version metadata attached.
- Updated the store and SwiftUI surfaces to expose update status, available version, and Sparkle summary data.
- Added tests for feed URL discovery, appcast parsing, availability classification, and handoff-ready session output.
- Verification: fresh `swift test` passed with 21 tests in 8 suites; fresh `swift build` passed for the full package.
- Started the managed Sparkle execution sub-workstream and documented the controller-owned staging/replacement/rollback approach for temp fixtures in a new design spec.
- Wrote the managed Sparkle execution implementation plan in `docs/superpowers/plans/2026-04-02-sparkle-execution-plan.md`.
- Added managed execution domain types, artifact staging, bundle replacement with rollback, and an orchestrating `ManagedSparkleExecutor`.
- Extended verification with installed-version checks and session coordination with a completed managed-update path plus explicit runtime failure outcomes.
- Updated the store and SwiftUI surfaces to expose managed install wording and the controller-owned install action.
- Verification: fresh `swift test` passed with 30 tests in 9 suites; fresh `swift build` passed for the full package.
- Designed the post-update repair slice and wrote `docs/superpowers/specs/2026-04-02-post-update-repair-design.md`.
- Wrote the post-update repair implementation plan in `docs/superpowers/plans/2026-04-02-post-update-repair-plan.md`.
- Added repair domain types plus workspace quarantine support for post-update entry healing.
- Implemented `PostUpdateDriftClassifier` and `PostUpdateRepairService` for the four supported entry-drift cases across whole-app symlinks and shell bundles with symlinked `Contents`.
- Extended `UpdateSessionCoordinator` so a managed update that lands the new version but drifts the `/Applications` entry can be auto-repaired, re-verified, and surfaced as a repaired completion instead of a generic failure.
- Added targeted tests for drift classification, quarantine-backed repair actions, and repair-aware session outcomes.
- Verification: fresh `swift test --filter UpdateSessionCoordinatorTests` passed, fresh `swift test` passed with 38 tests in 10 suites, and fresh `swift build` passed for the full package.

## 2026-04-04

- Started a dedicated local packaging workstream for this project.
- Added `scripts/package-local-app.sh` to build a release executable, assemble a menu bar `.app` bundle, and archive it into a local zip package.
- Added bundle metadata for local distribution, including version/build values, bundle identifier, minimum macOS version, and `LSUIElement` menu bar behavior.
- Updated `.gitignore` and `README.md` so local packaging output is repeatable and documented.
- Produced local artifacts at `dist/Symlink App Updater.app` and `dist/SymlinkAppUpdater-0.1.0-20260404.1-macos-arm64-local.zip`.
- Verified the packaged app bundle metadata with `plutil`, confirmed the zip contents, and smoke-tested the packaged executable by launching it from the built `.app` and observing it remained running until terminated.
- Diagnosed and fixed a critical update failure caused by the `uchg` (immutable) flag on external-drive app bundles.
- Implemented automatic `uchg` flag clearing and restoration in `ManagedBundleInstaller`.
- Added a pre-install check to ensure target apps are not running before attempting an update.
- Implemented actual symbolic link repair logic in `PostUpdateRepairService` and fixed manifest generation in `ManagedUpdateWorkspaceService`.
- Aligned `ManagedUpdateVerifier` and `PostUpdateDriftClassifier` with the current project layout models.
- Refactored the entire test suite to support `@MainActor` isolation and `async/await` concurrency.
- Added comprehensive support for Squirrel.Mac (ShipIt) based apps (e.g., GitHub Desktop, Claude, Netcatty).
- Implemented `SquirrelDetector`, `SquirrelAdapter`, and `ManagedSquirrelExecutor` to detect and install background-staged updates from `~/Library/Caches/...ShipIt`.
- Transitioned the app from a Menu Bar app to a standard Windowed macOS app for better visibility.
- Simplified the UI by replacing developer jargon ("STAGES", "VERIFICATION", "Immutable Flag") with consumer-friendly terminology ("Auto-Update Ready", "App Locked").
- Orchestrated the update process into a single 1-Click "Update" button, hiding the complex verification phases behind an advanced details toggle.
- Verification: `swift test` passed with 39 tests in 10 suites; `swift build` passed for the full package.
