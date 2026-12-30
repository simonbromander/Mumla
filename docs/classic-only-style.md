# One Mumla Style

## Decision

Retire the Apple Native design mode on Mac, iPhone and the keyboard. Mumla keeps
its Classic/Rams identity: tactile controls, recorder display, stereo mode keys
and monospaced typography. System, Light and Dark appearance remain independent
and available. Recording, models, paste, history, meetings and other settings
are unchanged. This change does not authorize publishing a release.

## Compatibility

Remove the style picker from Mac and iOS Settings. Normalize the old `native`
preference to `classic`, without resetting appearance or any unrelated setting.
Normalize explicit environment overrides and palettes too, including a keyboard
snapshot written by an older app version. There must be no intermediate Native
frame while migration runs.

The legacy raw enum value remains decodable for compatibility with existing
preferences and snapshots, but is no longer an available design mode. Storage,
palette construction and environment propagation all resolve it to Classic.
The earlier native rendering branches are retained as unreachable compatibility
implementation; no selection or saved value can activate them.

## Acceptance

- Regression tests cover legacy/unknown preference reads, legacy writes,
  palette/environment normalization and independent appearance persistence.
- The keyboard renders Classic from a legacy shared snapshot without changing
  its session, request or transcript payload.
- Mac/iPhone Settings no longer expose a style selector. System/Light/Dark and
  other controls remain. Old Native users receive the stereo navigation and
  recorder controls, with their history intact.
- Verify light/dark, large text, keyboard and compact/wide presentation using
  isolated synthetic fixtures, never private recordings or permission changes.

## Verification

- 486 Swift package tests ran with 11 explicit model/hardware skips and no
  failures. They cover Mac rendering, legacy preference migration, explicit
  legacy palette/environment values and appearance independence.
- 40 hosted iOS tests ran with one explicit StoreKit-integration skip and no
  failures. Ten focused UI tests passed, including retiring Native navigation,
  preserving history/dark appearance across relaunch, fitting the light and
  accessibility-sized recorder, support states and the existing About flow.
- Actual Mac settings snapshots in light/dark and iPhone Simulator captures
  show Classic controls, the retained appearance choices and no style picker.
  Private evidence is retained under ignored `.build/ClassicOnlyEvidence/` and
  `.build/classic-only-*`. No production app or private history was opened.
- iOS checks use Simulator fixtures; they do not establish device recording,
  haptics, real StoreKit payments or App Store acceptance. Mac UI XCTest
  execution was not performed for this change. No release was published.
- The arm64 iOS Simulator Release build passes. It initially found an existing
  cross-module opaque SwiftUI `task` type leak in the copied-mark helper. A
  private `ViewModifier` now keeps that task type inside MumlaUI while retaining
  its cancellation/timing behavior. The voice-note playback/copy/delete UI
  regression passes after this repair; the full Swift suite was rerun too.
  The optimized app has no style picker or DEBUG tip implementation, no test
  StoreKit configuration and no credential files. Neither extension contains
  the tip client. This is a local Simulator build, not a signed device upload.
