# iOS SDK 27 and App Store submission

## Goal and scope

Build the current iOS app, keyboard, widget and preserved Watch companion with
Xcode 27.3 and the iOS/watchOS 27 SDKs. Keep existing deployment targets,
identities, Classic/Rams styling and local audio processing. Replace the old
pending build 22 only after the new signed build and current metadata are ready.
Do not publish that old build.

The local build host cannot run Xcode 27's minimum supported macOS version.
Use the documented GitHub `xcode-27` runner with Xcode 27.3 for compilation and
tests. Produce an unsigned device archive, source/toolchain manifest and dSYMs
with read-only repository permissions. No signing certificates, private keys or
App Store credentials are sent to Actions.

Download the exact successful run's archive and verify its source revision and
checksums. Try the established local Xcode/Fastlane export/signing flow with the
existing distribution identity and validated profiles. Verify that export keeps
the original SDK/build metadata and Mach-O/runtime UUIDs; do not relabel an old
SDK build. If the local exporter cannot safely export the newer archive, treat
that as a signing-environment blocker and preserve the verified unsigned result.

## App Store readiness

- The initial pending App Store version 1.0.1 selected build 22 and described
  KB-Whisper/OpenAI Whisper. It has now been replaced with build 42 and accurate
  Swedish/English metadata and screenshots for the rebuilt iOS app, including
  the keyboard session flow.
- No coffee-tip products are configured. Keep the optional support entry hidden
  for all normal builds until the StoreKit products and purchase acceptance are
  ready. Retain the implementation and DEBUG-only fixtures; no review-only or
  account-based switch is introduced. No prices or paid agreements are changed.
- Check privacy/support links, screenshots, review instructions and required
  App Store forms against the live account before changing the pending version.
- Keep App Store publication manual. Uploading or selecting a new build is
  separate from App Review approval and public availability.

## Verification

- Run package and release-helper tests and native builds with Xcode 27.3.
- Run hosted iOS tests and focused keyboard, appearance and support-visibility
  UI checks on a supported iOS 27 Simulator, with ad-hoc Simulator signing for
  App Group communication. Fixtures must not record real audio or buy anything.
- Build the unsigned device archive after package/release-helper tests pass.
  Record source, toolchain, SDK, version/build and archive checksum in the
  artifact manifest. Creating an unsigned artifact is not a release approval.
- Audit signed/exported app, extensions and Watch: signatures, profiles, team,
  App Group, production iCloud, versions, device architectures and dSYM UUIDs.
  Confirm genuine SDK 27 metadata, matching runtime libraries, bundled licenses,
  no debug fixtures/StoreKit test resources and no keyboard app-launch bypass.
- Read back Apple processing, testing notes and build availability. For the
  App Store version, read back the selected new build and submission state.
- Physical-iPhone microphone/background continuity and real purchase acceptance
  remain distinct from Simulator tests. Do not mark them complete without evidence.

### Hosted Simulator infrastructure

The December `xcode-27-arm64` image has a reported Simulator regression that
can overload the host and stall unrelated compiler commands after boot:
[runner-images #15553](https://github.com/actions/runner-images/issues/15553)
and [#15609](https://github.com/actions/runner-images/issues/15609). Selecting
the available iOS 27.2 runtime follows the maintainer's recommendation, but is
not proof that a particular run is unaffected.

Contributor CI keeps package/release-helper tests and all native build checks
mandatory. The newly added hosted iOS/UI step is explicitly requested with
`ios_runtime_checks` while the hosted image is affected; it is not represented
as passing when skipped. A release still needs recorded runtime acceptance.

`SDK 27 iOS candidate` separately runs package/release-helper tests and archives
without booting a Simulator. It uses no credentials and performs no upload to
Apple. It preserves a candidate for local signing and internal device testing
even when the full Contributor CI Simulator job is blocked. Do not describe the
separate candidate job as passing the hosted iOS/UI gates. Keep App Review on
hold until the outstanding SDK 27 runtime acceptance has actual evidence.

## Store materials

`fastlane/appstore/ios-1.0.1.json` contains the proposed Swedish/English listing
and review instructions. It describes the implemented Swedish iOS recognizer,
the foreground-started keyboard session and the optional Apple Intelligence
tools. It does not promise English iOS speech recognition, cloud sync or iPhone
call recording. Keep the existing review contact rather than putting personal
contact details in source control.

`AppStoreScreenshotTests` captures the real recorder, history, voice-note and
dictionary views with local sample data in both languages and both appearances.
Run it on an iPhone Pro Max and a 13-inch iPad Simulator. Capture the preserved
Watch companion's real idle view separately, without recording or downloading
a model. Export the XCTest attachments with `xcresulttool export attachments`.
The images remain unmodified; no generated device mockups or DEBUG keyboard
preview shell are used. The versioned screenshot manifest records their source,
dimensions and checksums; generated images and result bundles stay in the local
release evidence directory rather than adding large binaries to Git history.

Before applying the listing, preserve the current App Store metadata and old
screenshot identifiers. Replace the old pending version's paywall/library
screenshots only after the new candidate is processed. Read back the selected
build, all locale text, screenshot processing and manual release setting. A
browser sign-in may still be needed for Apple's privacy/compliance forms; an
API upload alone does not establish that the version is ready for review.

## Submission result — 2026-12-30

The owner confirmed physical-iPhone acceptance of build 42 and authorized
submission. The authenticated browser showed the existing published
**Data Not Collected** privacy declaration; required new age-rating questions
were completed and the calculated rating remains **4+**. Apple accepted the
single-item iOS submission at 13:13:46 UTC. Browser and API readback confirmed
**1.0.1 (42)** is **WAITING_FOR_REVIEW**, with **MANUAL** public release.
The hosted SDK 27 Simulator test gap above remains recorded, not marked passed.
See the [build 42 release receipt](releases/ios-testflight-1.0.1-42.md) for
the submission link, evidence and public-availability limits.
