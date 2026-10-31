# Symlink App Updater

<!-- badges:start -->
[![License](https://img.shields.io/github/license/monkey-sking/SymlinkAppUpdater?style=flat-square)](https://github.com/monkey-sking/SymlinkAppUpdater/blob/feature/symlink-app-updater/LICENSE) [![Last commit](https://img.shields.io/github/last-commit/monkey-sking/SymlinkAppUpdater?style=flat-square)](https://github.com/monkey-sking/SymlinkAppUpdater/commits/feature/symlink-app-updater) [![Swift](https://img.shields.io/github/languages/top/monkey-sking/SymlinkAppUpdater?style=flat-square)](https://github.com/monkey-sking/SymlinkAppUpdater/search?l=Swift) [![views](https://hits.sh/github.com/monkey-sking/SymlinkAppUpdater.svg?style=flat-square&label=views&color=0e75b6)](https://github.com/monkey-sking/SymlinkAppUpdater) [![Stars](https://img.shields.io/github/stars/monkey-sking/SymlinkAppUpdater?style=flat-square)](https://github.com/monkey-sking/SymlinkAppUpdater/stargazers) [![Forks](https://img.shields.io/github/forks/monkey-sking/SymlinkAppUpdater?style=flat-square)](https://github.com/monkey-sking/SymlinkAppUpdater/network/members)
<!-- badges:end -->

Symlink App Updater is a macOS menu bar app project for managing apps that live on an external drive but are exposed through `/Applications` using symlink-backed layouts.

## Current MVP

This implementation currently covers:

- discovery of managed apps under `/Applications`
- classification of two supported layouts:
  - whole-app symlink
  - shell bundle with symlinked `Contents`
- Sparkle updater family detection
- current installed version detection from the managed bundle
- Sparkle feed URL discovery from managed bundles
- Sparkle appcast parsing and update-offer selection
- preflight blocker detection for:
  - missing real bundle
  - immutable real bundle
  - non-writable real bundle or parent directory
- a SwiftUI menu bar shell for reviewing managed apps
- a managed update plan with user-facing stages, recovery intent, and expected verification goals
- safe workspace preparation for a managed session, including a local session manifest
- baseline layout verification that can detect local replacement drift before a real update handoff
- a handoff-ready session state that carries feed-backed update metadata into the UI
- a controller-owned managed execution path for Sparkle offers that can:
  - stage direct `.app` artifacts
  - extract `.zip` artifacts that contain one `.app`
  - back up the current real bundle into recovery
  - replace the real bundle target
  - verify the installed version and managed layout
  - roll back if replacement fails after backup
  - auto-repair supported `/Applications` entry drift after install by:
    - classifying safe whole-app and `Contents`-level drift
    - quarantining displaced local entry items
    - restoring the expected symlink structure
    - re-verifying the session before reporting success

## Current Execution Boundary

The current codebase now includes a real managed execution engine in source, but this workstream has only verified it against temporary fixture bundles.

What is implemented:

- controller-owned Sparkle artifact staging
- managed bundle replacement and recovery handling
- post-install verification for version and layout
- post-update repair for supported entry drift under `/Applications`
- SwiftUI/store wiring for a managed install action

What is still intentionally out of scope for this conversation:

- touching installed third-party apps on this Mac
- `.dmg`, `.pkg`, and Sparkle delta updates
- signature validation and privileged installation paths
- repair beyond the supported `/Applications` entry drift cases
- persistent history and recovery UX polish

## Project Structure

- `Sources/SymlinkAppUpdater/App`
  - app entry and observable store
- `Sources/SymlinkAppUpdater/Domain`
  - layouts, blockers, updater family, sessions, and preflight models
- `Sources/SymlinkAppUpdater/Services`
  - discovery, Sparkle detection, layout guard, artifact staging, managed installation, verification, and session coordination
- `Sources/SymlinkAppUpdater/UI`
  - menu bar SwiftUI views
- `docs/superpowers/specs`
  - approved product/design spec
- `docs/superpowers/plans`
  - implementation plan

## Safe Local Commands

Build:

```bash
swift build
```

Run tests:

```bash
swift test
```

Run the app from the package:

```bash
swift run
```

Create a local unsigned app bundle and zip package:

```bash
APP_VERSION=0.1.0 BUILD_VERSION=20260404.1 ./scripts/package-local-app.sh
```

The packaging script writes:

- `dist/Symlink App Updater.app`
- `dist/SymlinkAppUpdater-<version>-<build>-macos-<arch>-local.zip`

## Notes

- The project is a standalone Swift package initialized in its own git repository.
- Verification in this workstream intentionally avoids modifying installed apps on the machine.
- The menu bar UI now exposes a managed install action in code, but this conversation only validated the execution and repair engines on temporary fixture bundles.
- The local package is currently unsigned and intended for local distribution or manual trust on similar Macs.
