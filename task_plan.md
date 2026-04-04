# Task Plan

## Goal
Build a new windowed macOS app project that manages updates for external-drive, symlink-backed apps, with support for automatic post-update repair and background self-update interception.

## Workstream: Safe External-Drive Updates

### Phase 1: Managed Packaging & Verification (Completed)
- [x] Create a standalone Swift package project.
- [x] Implement local packaging script `package-local-app.sh`.
- [x] Configure bundle metadata and app icon.
- [x] Transition from Menu Bar to standard Windowed app.

### Phase 2: Core Update Engine (Completed)
- [x] Implement Sparkle adapter and executor.
- [x] Implement Squirrel (ShipIt) adapter for background updates.
- [x] Add logic to handle `uchg` immutable flags automatically.
- [x] Add pre-install checks for running applications.

### Phase 3: Layout Protection & Repair (Completed)
- [x] Implement "Drift Detection" for applications that break their own symlinks during update.
- [x] Add one-click re-migration to move updates back to external drives.
- [x] Implement transactional backup and rollback for failed installs.

### Phase 4: User Experience & i18n (Completed)
- [x] Localize the app into Simplified Chinese.
- [x] Simplify UI terminology for non-technical users.
- [x] Add a 1-Click "Update" orchestration button.
- [x] Implement persistent state caching for a "zero-wait" experience.

## Next action
- Final verification of the packaged app bundle and deployment to remote repository.
