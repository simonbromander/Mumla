# Mumla

Private, Swedish-first dictation for macOS and iOS. Native Swift apps, on-device
speech recognition, and a tactile, recorder-inspired interface.

[Website](https://mumla.app) | [Mac betas](https://github.com/simonbromander/Mumla/releases)
| [Contributing](CONTRIBUTING.md) | [Development](docs/development.md)

## What Works Today

- Swedish dictation with Pianissimo running locally through CoreML and FluidAudio.
- A Mac menu-bar recorder, configurable hold/double-tap hotkey, clipboard-preserving
  paste, and a manual-copy fallback when insertion cannot be confirmed.
- iPhone/iPad recording, local history, transcript copy/share, and a replacement dictionary.
- An iOS keyboard with Swedish/English typing assistance and an explicit dictation-session flow.
- Classic/Rams tactile controls, monospaced typography and iPhone haptics.
  Choose System / Light / Dark appearance in Settings. Earlier Native choices
  automatically resolve to Classic without changing data or appearance.
- Optional Mac text formatting and summaries with Qwen3.5 4B running locally through MLX.
  Download the verified 3.1 GB text model in Settings. Requires Apple Silicon and
  macOS 14+, without Apple Intelligence. The model uses about 3 GB of memory after
  first use. Each suggestion requires explicit acceptance.
  iOS text formatting continues to use Apple's system model on eligible devices.

**This is an early-stage app.** English speech recognition, automatic model routing,
and iCloud sync are not implemented yet. Swedish/English keyboard
typing assistance is not English speech recognition. The accuracy and latency
targets still need evaluation on real, consented recordings.

### Mac Meetings (Experimental Beta)

The direct Mac beta includes experimental meeting recording with live, on-device Swedish
transcription. Open Meetings from the menu bar or recorder and start recording
explicitly. The default source is System audio + microphone: your microphone and
all Mac output are recorded as separate tracks. Other apps' sounds may also be
included. Select a specific meeting app to limit output capture, or choose
Microphone only. Audio is saved in short chunks while the transcript updates. Pause/resume, per-meeting
speaker names, text corrections, clip playback, and text/Markdown/JSON export are
available. No meeting summary or chat model is required or contacted.

The current source opens Meetings on a searchable library grouped by date. Open
one meeting to read its complete transcript, or copy/export the whole transcript
directly from its header. Passage filters never trim copied or exported text.
See the [library workflow and verification](docs/meeting-library.md).

Opt-in Slack/Teams microphone-activity
suggestions ask before starting a recording. Optional local Calendar access can
supply the meeting title; no calendar data is uploaded or changed. Call detection
is a heuristic, not proof that a meeting has started. See
[meeting suggestions and acceptance checks](docs/meeting-detection.md).

Optional speaker separation uses a separately downloaded, verified 45 MB LS-EEND
model. Without it, source labels distinguish microphone and computer audio.
You can turn live transcription off and transcribe the saved recording later.
Audio is retained for seven days after transcription, or deleted when it finishes,
depending on the recording's retention choice. Pending audio remains available
until transcription succeeds or you delete it explicitly.

This implementation needs real Zoom/Teams/Meet and device/permission acceptance
before a public meeting-support claim. Synthetic speech, disk-backed two-hour
fixtures, and successful builds are not real-call quality measurements. See the
[implementation and remaining acceptance gates](docs/meetings-build-plan.md).

Audio and transcripts are not sent to a transcription service. Model downloads
and user-requested Mac update checks use the network; there is no analytics backend.
Models are downloaded after installation, not committed or bundled in this repo.

The full Mac hotkey/paste workflow uses the direct-download build and requires
Microphone, Input Monitoring, and Accessibility permissions. The sandboxed Mac
App Store/TestFlight variant has different restrictions; open source does not
bypass macOS security. See [Mac distribution](docs/mac-app-store-compatibility.md).

## Build And Test

Use a Mac with **Xcode 26.4.1 or later**, its command-line tools, Metal Toolchain, and Swift 6.3.
The apps target macOS 14+ and iOS 17+. Apple silicon is recommended for model work.
XcodeGen is needed only to regenerate the checked-in Xcode project.

```bash
git clone https://github.com/simonbromander/Mumla.git
cd Mumla
swift test
ruby -e 'Dir.glob("fastlane/tests/*_test.rb").sort.each { |path| require File.expand_path(path) }'
open Mumla.xcodeproj
```

Choose `Mumla` for iOS, `MumlaMacDirect` for the full Mac workflow, or `MumlaMac`
for the sandboxed Mac variant. No release certificates or App Store Connect
credentials are needed for package tests or Simulator builds.

[The development guide](docs/development.md) contains signing-free build commands,
Simulator tests, model setup, and instructions for using your own signing identities
on a physical iPhone. Do not change the official bundle IDs or signing settings in
a contribution.

## iOS Keyboard

Add Mumla in Settings > General > Keyboard > Keyboards. The recorder is the
default surface with Full Access; ABC opens a local Swedish/English keyboard.
Without Full Access, typing is available automatically, without a model or
microphone session. Full Access is needed for dictation's **local App Group
communication**, not cloud transcription. Mumla adds a space between dictations.

Download the model and explicitly start a session in Mumla, its widget or the
Start Mumla keyboard shortcut. Choose 15 minutes, one hour (default) or two hours,
switch back to your writing app and select Mumla with the globe key. The keyboard
shows instructions when a session is missing; it never opens Mumla. See the
[App Store adaptation and verification plan](docs/ios-appstore-keyboard.md).

The containing app owns the microphone and transcription; the keyboard inserts
the result directly without the clipboard. iOS does not provide a supported
automatic app-and-back hop. Background audio, real keyboard handoff, and haptics
need physical-device testing, separate from Simulator checks.

## Architecture

| Directory | Responsibility |
| --- | --- |
| `Sources/MumlaCore` | Shared contracts, local storage, dictionary, hotkey gestures, keyboard protocol, evaluation |
| `Sources/MumlaAudio` | Microphone capture, verified model installation, local transcription |
| `Sources/MumlaUI` | Shared recorder controls, appearance, keyboard UI, licensing notices |
| `Sources/MumlaMac` | Menu bar, global hotkey, Accessibility, paste, floating recorder, direct updates |
| `Apps/iOS` | iOS app, custom keyboard extension, Live Activity |
| `Tests` | Package, native hosted, and UI tests |
| `Configuration` | Pinned model revisions, sizes, and SHA-256 checksums |

This is a fresh implementation, not the old Mumla cloud architecture.
There is no cloud transcription fallback, account system, or paywall backend.

## Contribute

Bug reports, accessibility improvements, native-platform fixes, Swedish quality
work, and design polish are welcome. Start with [CONTRIBUTING.md](CONTRIBUTING.md),
then open an [issue](https://github.com/simonbromander/Mumla/issues) or a focused PR.
For vulnerabilities, use [private reporting](SECURITY.md), not public issues.

- [Implementation plan](docs/implementation-plan.md)
- [Mac meeting recording and transcript build plan](docs/meetings-build-plan.md) (development)
- [Design system](docs/design-system.md) and [light appearance](docs/light-appearance.md)
- [Keyboard architecture and acceptance checks](docs/keyboard-plan.md)
- [Phase 0 evaluation](docs/phase-0-evaluation.md)
- [Maintainer release runbook](docs/testflight.md)

The example `.wav` files are text placeholders for manifest-validation tests,
not speech recordings. Private evaluation audio must stay outside Git.

## License And Credits

Mumla's original code and assets are available under the [MIT License](LICENSE).
Third-party components and downloaded model weights retain their own licenses:
FluidAudio uses Apache 2.0; Sparkle includes MIT/BSD and other notices; Pianissimo,
its CoreML conversion, and the NVIDIA Parakeet base model use CC BY 4.0.
See [third-party notices](THIRD_PARTY_NOTICES.md). The model licenses are not replaced
by Mumla's MIT license.

Forks are welcome. Use your own signing identities and make it clear that your
build is not an official Mumla release.
