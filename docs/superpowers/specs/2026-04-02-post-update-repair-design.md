# Post-Update Repair Design

**Date:** 2026-04-02
**Workstream:** `feature/post-update-repair`
**Stage:** product -> design -> backend/test
**Audience:** advanced everyday macOS users who want the updater to keep their external-drive install layout intact without asking them to understand symlinks, bundle drift, or manual repair steps.

## Problem

The project can now complete a controller-owned managed update flow on temporary fixtures, but the product still has a structural gap after installation:

- a managed update can finish with the real bundle correctly updated while the `/Applications` entry has drifted
- that drift can appear as a local app copy occupying the entry path, a wrong symlink target, or a broken `Contents` symlink for shell-style layouts
- asking ordinary users to diagnose or repair those states manually would undercut the product promise

The next slice should automatically repair known-safe entry drift after a managed update completes.

## Approaches Considered

### 1. Rule-driven automatic repair

Pros:

- predictable and narrow
- easy to test against fixture layouts
- fits directly after final verification in the existing session flow

Cons:

- only covers explicitly defined drift cases

This is the recommended approach.

### 2. Generate a repair plan first, then auto-execute it

Pros:

- richer auditing
- a better long-term fit for history and operator views

Cons:

- larger scope than this workstream needs
- adds a planning/execution split before the basic repair rules exist

This is useful later, but not the right first step.

### 3. Rebuild the `/Applications` entry from scratch every time

Pros:

- simplest implementation

Cons:

- too aggressive
- risks unnecessary mutation even when the entry is already correct
- hard to justify as a default automatic behavior

This is not recommended.

## Outcome

This slice adds a post-update repair engine that:

1. classifies final verification failures into known-safe drift types
2. automatically repairs entry drift for the two supported layout families
3. quarantines replaced local entry artifacts instead of deleting them
4. re-runs verification after repair
5. reports whether the update completed cleanly, completed after repair, or still needs manual attention

## Scope

### Included

- automatic repair for supported entry-level drift after a managed update session
- support for both layout families:
  - whole-app symlink
  - shell bundle with symlinked `Contents`
- repair quarantine storage inside the managed workspace
- post-repair verification
- session result messaging for repaired vs unrepaired outcomes
- tests using temporary fixture bundles only

### Excluded

- modifying the real external-drive bundle contents
- repairing missing or corrupt real bundles
- handling immutable flags, permissions failures, or unavailable volumes beyond surfacing them as failures
- generic filesystem healing outside the supported layout families
- background repair jobs, persistence, or repair history UX

## Trigger Conditions and Safety Boundary

Automatic repair should only trigger when all of these are true:

1. the current session is a controller-owned managed update session
2. the managed install step has completed
3. final verification has failed
4. the failure is classified as a known-safe entry drift type

V1 supports automatic repair only for these drift classes:

- whole-app symlink entry replaced by a local app bundle
- whole-app symlink still present but targeting the wrong bundle
- shell bundle `Contents` entry replaced by a local directory
- shell bundle `Contents` symlink still present but targeting the wrong `Contents` path

V1 must not auto-repair these states:

- missing real bundle
- immutable or non-writable real bundle target
- unexpected installed version
- unsupported layout types
- any condition that would require mutating the real bundle contents

Repair is limited to restoring the entry structure under `/Applications`. If the engine cannot prove that the repaired entry will point back to the expected managed target, it must fail rather than guess.

## Design

### 1. Drift Classification

Add a `PostUpdateDriftClassifier` that reads:

- the managed app layout
- the final verification report
- the expected managed target path

It returns one of:

- `replaceWholeAppEntryWithSymlink`
- `retargetWholeAppSymlink`
- `replaceContentsEntryWithSymlink`
- `retargetContentsSymlink`
- `unsupported`

The classifier should stay small and deterministic. It should not mutate the filesystem.

### 2. Repair Applier

Add a `PostUpdateRepairService` that applies exactly one repair rule at a time.

Repair actions:

- `replaceWholeAppEntryWithSymlink`
  - move the current `/Applications/Foo.app` occupant into `workspace/repair-quarantine/`
  - recreate `/Applications/Foo.app` as a symlink to `realBundleURL`
- `retargetWholeAppSymlink`
  - remove the wrong symlink
  - recreate the correct symlink to `realBundleURL`
- `replaceContentsEntryWithSymlink`
  - move the current `Foo.app/Contents` occupant into `workspace/repair-quarantine/`
  - recreate `Foo.app/Contents` as a symlink to `realBundleURL/Contents`
- `retargetContentsSymlink`
  - remove the wrong `Contents` symlink
  - recreate the correct `Contents` symlink

All replaced entry artifacts must be quarantined inside the current session workspace. V1 should not delete them outright.

### 3. Verification Loop

The managed update flow should become:

1. install
2. final verification
3. optional repair classification
4. optional repair execution
5. post-repair verification

If repair runs, the second verification is authoritative. Only that second verification can mark the session as successfully completed after repair.

### 4. Session and User-Facing Results

The session should distinguish between:

- `Update completed`
- `Update completed and entry repaired`
- `Update couldn't be completed`
- `Update finished, but the app entry still needs repair`

Ordinary-user copy should stay result-focused. Repair detail belongs in the session detail view, not in first-screen status.

### 5. Testing Strategy

Tests should cover:

- whole-app local replacement repaired back to a symlink
- whole-app wrong-target symlink retargeted correctly
- shell-style `Contents` replacement repaired back to a symlink
- shell-style wrong-target `Contents` symlink retargeted correctly
- unsupported failures do not trigger repair
- post-repair verification determines final success

## Acceptance Criteria

This slice is successful if:

1. a managed update session can detect supported entry drift after install
2. supported whole-app drift can be repaired automatically in tests
3. supported shell-style `Contents` drift can be repaired automatically in tests
4. quarantined entry artifacts are preserved inside the workspace in tests
5. unsupported or unsafe drift does not trigger repair
6. session results clearly differentiate repaired success from unrepaired failure
7. `swift test` and `swift build` pass without touching installed apps

## Risks

- repair rules are intentionally narrow; stretching them too early would blur the safety boundary
- shell-style layouts require care so the outer `.app` shell remains intact while only `Contents` is repaired
- final-session wording needs to stay ordinary-user friendly even though the underlying logic is filesystem-specific
