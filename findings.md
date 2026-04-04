# Findings

## 2026-04-01

- Existing user environment contains both supported layout families:
  - whole-app symlinks such as [`/Applications/Telegram.app`](/Applications/Telegram.app) -> [`/Volumes/SSD/AppData/Telegram.app`](/Volumes/SSD/AppData/Telegram.app)
  - shell bundles whose `Contents` directory is symlinked to an external-drive target
- Telegram uses Sparkle and currently fails during final installation because the real external-drive bundle has the `uchg` immutable flag, causing Sparkle's authorized move step to fail.
- A controlled update product should not assume update success simply because an app detects an update; it must model and surface layout blockers before execution.
- `/Volumes/SSD/Projects` was not a git repo, so a new standalone repo was created for this work under `/Volumes/SSD/Projects/SymlinkAppUpdater`.

## 2026-04-02

- Review sessions need a real Sparkle-backed fixture to exercise the supported path; a generic symlinked app fixture is correctly treated as unsupported.
- A safe intermediate milestone for this product is to prepare a managed local workspace and verify the current layout before any native updater handoff.
- JSON session manifests should be verified structurally in tests rather than by raw string matching, because escaped path separators are expected in encoded output.
- Feed-backed Sparkle update state can be integrated safely in this default conversation because it only reads bundle metadata and parses appcast data; it does not replace installed apps.
- The most useful next boundary after workspace preparation is a `handoffReady` state, not a fake `completed` state.
- Sparkle appcasts vary, so the initial parser should stay narrow and target the common enclosure-based format with `sparkle:version` and `sparkle:shortVersionString`.
- A separate controller app should not depend on the target app's in-process Sparkle updater for layout-preserving installs; the more defensible next step is a controller-owned execution path that reuses Sparkle metadata but owns staging, replacement, verification, and rollback.
- The safe implementation boundary for this conversation is a temp-fixture-only execution engine. It is acceptable to write generic code for real paths, but verification must only exercise temporary bundles under `/tmp` or equivalent fixture roots.
- `ditto` is a workable narrow implementation choice for local `.zip` fixture creation and extraction in this macOS-only SwiftPM project.
- For user-facing status, runtime execution failures need to be modeled separately from preflight blockers; a `failed(reason:)` outcome keeps the session honest without overloading the blocker state.
- The safest first repair boundary is entry-only healing under `/Applications`; v1 should not attempt to repair the real external bundle contents.
- Automatic repair should only run after a managed update finishes and only for known-safe drift classes that can be mapped to a single deterministic repair action.
- Version mismatch is an important stop condition: if post-install verification cannot confirm the expected version, the repair layer should not try to "fix" the entry path and pretend the update succeeded.
- Repair needs both classification and quarantine: replacing a drifted local entry without preserving the displaced artifact would make investigation and rollback harder than necessary.
- A SwiftPM executable target does not give this project a distributable `.app` bundle by itself; local packaging needs an explicit bundle assembly step with `Contents/MacOS`, `Info.plist`, and `PkgInfo`.
- For this unsigned local package, `ditto` with `--norsrc --noextattr --noqtn --noacl` produces a cleaner zip than the default resource-preserving archive settings.
- The current local package is an `arm64` build and is suitable for local/manual distribution on similar Apple Silicon Macs; this conversation did not produce a signed or universal binary.
- The `uchg` (immutable) flag on external-drive bundles is a primary cause of update failures; `FileManager.moveItem` fails unless this flag is cleared first.
- Restoring the `uchg` flag after update is essential for preserving user security preferences on managed layouts.
- Checking for running applications via `NSWorkspace` is a necessary preflight step to avoid file-locking errors during replacement.
- Managing `@MainActor` isolation in service classes requires systematic `async/await` updates in test suites to maintain buildability.
- Session manifests must be explicitly initialized during workspace preparation to ensure downstream services have a valid state to read.
