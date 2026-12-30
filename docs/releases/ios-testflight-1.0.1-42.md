# iOS 1.0.1 (42) — SDK 27 candidate upload

## Status

Apple received the signed IPA on 2026-12-30 at 12:24:53 UTC. Processing completed
and the delivery is `COMPLETE`, with no errors, warnings or informational issues.
Build 42 is `VALID` and `IN_BETA_TESTING` for the existing internal audience.
Swedish and English testing notes were published and read back successfully.
No external beta submission or new tester access was added.

The old approved build 22 was removed from the pending version. The App Store
version now selects build 42 in `PREPARE_FOR_SUBMISSION`, with `MANUAL` public
release. Current Swedish/English listing text, subtitles, privacy/support links,
review instructions and all 22 new screenshots were applied and read back.
Build 42 has not been submitted to App Review or publicly released.

## Build and verification

- App source: `5f4ff8901e4802429401b9b371d39784f1e83433`.
- [Successful unsigned candidate run](https://github.com/simonbromander/Mumla/actions/runs/52746180403).
- Xcode 27.3, build `27C47`; iOS/watchOS SDK 27.3. iOS minimum remains 17.0;
  Watch minimum remains 10.0. All four bundles use version 1.0.1, build 42.
- Package tests and the 35 release-helper tests passed. The unsigned candidate
  job does not run hosted iOS/UI tests or upload anything to Apple.
- Existing signing keys and validated distribution profiles stayed local.
  Local archive export succeeded. Strict signatures, matching profiles, App
  Groups, production iCloud, disabled debugging and matching dSYM UUIDs passed
  the export audit for app, keyboard, widget and Watch.
- SDK 27 was verified in the Mach-O build commands as well as bundle metadata.
  UUIDs and all file-backed code/data section hashes match the original unsigned
  archive after signing/export. No runtime libraries were substituted.
- Model attribution resources are bundled; DEBUG fixtures, StoreKit test files
  and the former keyboard app-launch bypass are absent from the release.
- Coffee tips are disabled for every normal build while products remain
  unconfigured. Their DEBUG test fixtures and implementation are retained.

IPA SHA-256:
`4af53390639eefbfe1cac36d28ecee72d2756edaac25ec553ccd19bbb487c2b9`

Unsigned archive SHA-256:
`7855bc0d3664790293265fe8fb4d389df1300cf4d633c7fe58d4752fa137fff6`

## Runtime acceptance still outstanding

The [full SDK 27 CI run](https://github.com/simonbromander/Mumla/actions/runs/52739220238)
passed package/release-helper tests and iOS, Mac and Watch build checks, then
stalled while preparing hosted iOS/keyboard UI tests. It was cancelled, and is
not counted as passing those tests. The hosted image has a reported Simulator
regression: [runner-images #15553](https://github.com/actions/runner-images/issues/15553)
and [#15609](https://github.com/actions/runner-images/issues/15609). This is a
suspected infrastructure cause, not a measured diagnosis of the remote host.
Hosted iOS/UI checks are now explicitly opt-in in Contributor CI while the
image is affected; package and native build checks remain mandatory.

Focused store-surface/support-visibility UI checks passed on local iPhone and
iPad Simulators running iOS 26.5. Real screenshots in Swedish/English, light/dark
appearance and the preserved Watch UI were captured without recording or buying
anything. Physical-phone microphone/session continuity with build 42 remains
unverified. Keep App Review on hold until the outstanding SDK 27 runtime
acceptance has actual evidence.

## Prepared store materials and continuation

- Localized listing/review text: `fastlane/appstore/ios-1.0.1.json`. It accurately
  describes Swedish iOS dictation, explicit app-started keyboard sessions,
  optional Apple Intelligence tools and Watch-originated voice notes on iPhone.
- Screenshot manifest: `fastlane/appstore/ios-1.0.1-screenshots.json`; 22 real,
  unmodified Simulator images. No old paywall screens are reused. The old 26
  store images and metadata were backed up before any replacement.
- Prepared TestFlight notes: `fastlane/testflight/ios-1.0.1-42.json`.
- Private local evidence: `.build/ReleaseAuditIOS42-20261230/`, including the
  signed/unsigned archives, IPA, symbols, signature/fidelity reports and store
  asset backups. No signing material is included in GitHub artifacts.

TestFlight availability, the existing internal audience, testing notes, selected
build 42, listing, subtitles, review notes and all screenshot processing/order
were verified. Browser sign-in is still needed to inspect Apple's
privacy/compliance forms; the public API did not expose the privacy questionnaire.
SDK 27 physical-phone/runtime acceptance is also outstanding before App Review.
No prices, agreements, bank details, tester access or public availability were
changed. Do not upload build 42 again; continue with the already processed build.
