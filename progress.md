# Progress

## 2026-04-01

- Initialized a new git repository for the Symlink App Updater project.
- Created a Swift package executable skeleton.
- Prepared project-specific spec and plan documents for external-drive app management.
- Implemented `AppDiscoveryService` to scan `/Applications` for symlinked app bundles.
- Implemented `LayoutGuard` to detect blockers like the `uchg` immutable flag.
- Implemented `SparkleAdapter` to discover available updates via appcast feeds.
- Implemented `ManagedUpdatePlanner` to generate 4-step safe update plans.
- Implemented `ManagedUpdateWorkspaceService` to prepare staged installation environments.
- Implemented `ManagedSparkleExecutor` and `ManagedBundleInstaller` for transactional app replacement.
- Implemented `ManagedUpdateVerifier` to confirm the external layout remains intact after update.
- Implemented `UpdateSessionCoordinator` to manage the end-to-end update lifecycle.
- Implemented `PostUpdateDriftClassifier` and `PostUpdateRepairService` to detect and fix broken symlinks.
- Created a SwiftUI-based Menu Bar interface (`RootMenuView`, `AppDetailView`, `UpdateSessionView`) for managing updates.
- Established a comprehensive test suite with 38 tests covering discovery, planning, execution, and repair.

## 2026-04-04

- Started a dedicated local packaging workstream for this project.
- Added `scripts/package-local-app.sh` to build a release executable, assemble a windowed `.app` bundle, and archive it into a local zip package.
- Added bundle metadata for local distribution, including version/build values, bundle identifier (`com.7caifei.SymlinkAppUpdater`), and custom app icon.
- Updated `.gitignore` and `README.md` so local packaging output is repeatable and documented.
- Produced local artifacts in the `dist/` directory.
- Verified the packaged app bundle metadata and smoke-tested the packaged executable.
- Diagnosed and fixed a critical update failure caused by the `uchg` (immutable) flag on external-drive app bundles.
- Implemented automatic `uchg` flag clearing and restoration in `ManagedBundleInstaller`.
- Added a pre-install check to ensure target apps are not running before attempting an update.
- Implemented actual symbolic link repair logic in `PostUpdateRepairService` and fixed manifest generation in `ManagedUpdateWorkspaceService`.
- Aligned `ManagedUpdateVerifier` and `PostUpdateDriftClassifier` with the current project layout models.
- Refactored the entire test suite to support `@MainActor` isolation and `async/await` concurrency.
- Added comprehensive support for Squirrel.Mac (ShipIt) based apps (e.g., GitHub Desktop, Claude, Netcatty).
- Implemented `SquirrelDetector`, `SquirrelAdapter`, and `ManagedSquirrelExecutor` to detect and install background-staged updates from `~/Library/Caches/...ShipIt`.
- Transitioned the app from a Menu Bar app to a standard Windowed macOS app for better visibility.
- Simplified the UI by replacing developer jargon with consumer-friendly terminology.
- Orchestrated the update process into a single 1-Click "Update" button, hiding the complex verification phases behind an advanced details toggle.
- Implemented full Internationalization (i18n) support for English and Simplified Chinese using standard `.lproj` resources.
- Added persistent state caching to store application metadata and update offers, ensuring immediate UI responsiveness on launch.
- Implemented "Drift Detection" to identify when applications have replaced their own symlinks during background updates, providing a one-click re-migration tool.
- Verification: `swift test` passed with 39 tests in 10 suites; `swift build` passed for the full package.
