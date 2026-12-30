# iOS 1.0.1 (42) — App Review submission

## Status

Apple received the signed IPA on 2026-12-30 at 12:24:53 UTC. Processing completed
and the delivery is `COMPLETE`, with no errors, warnings or informational issues.
Build 42 is `VALID` and `IN_BETA_TESTING` for the existing internal audience.
Swedish and English testing notes were published and read back successfully.
No external beta submission or new tester access was added.

The owner reported that build 42 works on iPhone and explicitly requested
App Store submission. Apple accepted the submission on 2026-12-30 at
13:13:46 UTC. Both the version and its single review item are
`WAITING_FOR_REVIEW`, independently verified through the browser and public API.

- [App Review submission](https://appstoreconnect.apple.com/apps/6759602919/distribution/reviewsubmissions/details/a6c3c4f7-7389-4756-8a60-b6e34ac91f29).
- Submission ID: `a6c3c4f7-7389-4756-8a60-b6e34ac91f29`.
- Selected version/build: **1.0.1 (42)**; public release remains **MANUAL**.
- The old approved build 22 was removed from the pending version before build
  42 was selected. No old binary was released.

Current Swedish/English listing text, subtitles, privacy/support links, review
instructions and all 22 new screenshots were applied and read back. Build 42
is awaiting Apple's decision and has not been publicly released.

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

## Runtime acceptance and test limits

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
anything. On 2026-12-30 the owner confirmed that build 42 works on iPhone and
authorized App Review submission. This is owner-reported physical-device
acceptance, not an instrumented microphone/background-continuity test by the
agent. It does not change the incomplete hosted SDK 27 Simulator test result.

## Store materials and final checks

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
were verified. In the authenticated browser, App Privacy already showed the
published **Data Not Collected** declaration and the correct privacy-policy URL;
no privacy-label change was needed. Apple's required new age-rating questions
were completed with no social media, age-restricted social media, shared
location or dating features. Existing other answers were retained; the calculated
rating remains **4+**, with no Kids category or age override.

The browser confirmed **1 Item Submitted** and then **Waiting for Review** for
1.0.1 (42). API readback at 13:14:50 UTC confirmed the matching submission,
one item, selected build 42 and `MANUAL` release mode. Private evidence is saved
as `appstore-review-submission.json` in the build 42 audit directory.

App Store Connect also reports that the app is currently removed from sale.
Restoring public availability is a separate step after approval; it was not
changed by this submission. China-mainland compliance notices remain visible;
no regional availability or regulatory declarations were changed.
No prices, agreements, bank details or tester access were changed. Do not upload
build 42 again or submit a duplicate review request.

## Availability follow-up — 2026-12-30

The owner requested restoring availability so the new app can be released after
approval. The authenticated availability page currently has **0 of 175 countries
or regions** enabled. A change was previewed for Sweden without saving. Apple's
confirmation says the app would become available there within **24 hours**;
the dialog offers no condition tied to approval of build 42.

Version 1.0 is still marked **Ready for Distribution**, while 1.0.1 (42) is
**Waiting for Review**. Restoring app-level territory availability now could
therefore expose the old approved version before build 42 is ready. The preview
was cancelled and the page still showed zero enabled territories. No availability
or release-mode change was saved.

The owner has been asked whether to wait for build 42's approval or accept
immediate restoration of the old version, and which countries to enable. Do not
treat the preview as a completed restoration. To avoid exposing the old app,
finish review and release the new approved version before enabling its intended
territories. Keep the existing submission and do not re-upload the binary.
