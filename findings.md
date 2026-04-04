# Findings

## 2026-04-01

- Existing user environment contains both supported layout families:
  - whole-app symlinks such as `/Applications/Telegram.app` -> `[External Storage]/AppData/Telegram.app`
  - shell bundles with internal symlinks such as `/Applications/Claude.app/Contents` -> `[External Storage]/AppData/Claude.app/Contents`
- Telegram uses Sparkle and currently fails during final installation because the real external-drive bundle has the `uchg` immutable flag, causing Sparkle's authorized move step to fail.
- The project repository was initialized as a standalone Swift package.
- Managed updates should ideally bypass the system's "Translocation" (app shivers) by performing all staging in a controlled local workspace.

## 2026-04-04

- For this unsigned local package, `ditto` with `--norsrc --noextattr --noqtn --noacl` produces a cleaner zip than the default resource-preserving archive settings.
- The current local package is an `arm64` build and is suitable for local/manual distribution on similar Apple Silicon Macs; this conversation did not produce a signed or universal binary.
- The `uchg` (immutable) flag on external-drive bundles is a primary cause of update failures; `FileManager.moveItem` fails unless this flag is cleared first.
- Restoring the `uchg` flag after update is essential for preserving user security preferences on managed layouts.
- Checking for running applications via `NSWorkspace` is a necessary preflight step to avoid file-locking errors during replacement.
- Managing `@MainActor` isolation in service classes requires systematic `async/await` updates in test suites to maintain buildability.
- Session manifests must be explicitly initialized during workspace preparation to ensure downstream services have a valid state to read.
- Version mismatch is an important stop condition: if post-install verification cannot confirm the expected version, the session is marked as failed even if files were moved.
- Sparkle update artifacts often contain multiple `.app` bundles (helpers, updaters); the extraction logic must intelligently select the primary application based on name matching and non-helper filtering.
- Many Electron-based apps (GitHub Desktop, Claude) use Squirrel.Mac (ShipIt) which stages updates in `~/Library/Caches`. These can be intercepted and applied via our managed installer to prevent them from breaking the symlink layout.
- Internationalization via `.xcstrings` is problematic for command-line `swift build` workflows; using standard `.lproj` folders with `Localizable.strings` provides much more robust localization in the final packaged bundle.
- Persistent state should store both application metadata and discovered update offers to ensure a "zero-wait" experience upon app launch.
- Applications often break their own symlinks during background self-updates; detecting these "drifted" apps and providing a one-click re-migration is essential for maintaining the external-drive layout.
