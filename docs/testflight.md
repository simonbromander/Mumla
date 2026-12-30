# Mumla TestFlight Runbook

Mumla iOS and macOS use the preserved App Store bundle identity:

- Bundle ID: `com.mumla.app`
- Team ID: `PF2PWR4YG4`
- Version: `1.0.1`
- Preserved Watch companion ID: `com.mumla.app.watch`. App Store Connect rejects
  replacing this legacy companion identifier, even when earlier rebuilt iOS
  packages omitted the Watch app.

## Keyboard adaptation in build 41

Current source removes the keyboard's responder-chain app launcher from all
builds, retains the recorder as the default with Full Access, and provides local
ABC typing automatically without Full Access. Session start is in Mumla, its
widget or shortcut. See [the adaptation plan](ios-appstore-keyboard.md) for
verification and remaining physical-device acceptance. These changes are now
included in internal TestFlight build 41, recorded below.

## Verified iOS TestFlight 41: 2026-12-30

- App source `2095012703de7d83fda3934471deb7f936152864`, pushed on
  `codex/classic-style-and-coffee-tips`. The keyboard shows session instructions
  instead of opening Mumla, keeps the recorder as its default with Full Access,
  and offers local ABC typing automatically without Full Access. Landscape result
  previews retain the bottom controls. Classic/Rams is the single design style;
  System/Light/Dark and existing data remain. Optional coffee support is prepared,
  with unavailable products handled normally until App Store Connect setup.
- [Exact-source CI](https://github.com/simonbromander/Mumla/actions/runs/52728819869)
  passed its full-history secret scan, Swift tests, release-helper tests and native
  builds. Local checks passed 486 package tests (11 optional skips), 40 hosted iOS
  tests (one opt-in StoreKit skip), 35 release-helper tests and focused iPhone/iPad
  keyboard and setup UI tests. Device background audio, handoff and haptics still
  need physical-iPhone acceptance; no real recording or purchase was made here.
- Archive and exported IPA passed four-bundle signature, certificate/profile,
  version, device architecture and matching archive dSYM checks. The app,
  keyboard, widgets and preserved Watch companion are `1.0.1 (41)`, with
  debugging disabled. App/keyboard/widgets retain `group.com.mumla.app`; exported
  phone iCloud environment is Production. Model attribution is bundled. The
  keyboard's removed launcher and purchase client, the keyboard-host/session and
  coffee-tip fixture flags, and test StoreKit resources are absent from the
  audited Release payload.
- Apple accepted the upload at `2026-12-30T10:35:10Z`; processing completed at
  `2026-12-30T10:49:01Z`. Build `76fc2be9-0345-41b2-a3d3-712fe699b3a9`
  was independently verified VALID / IN_BETA_TESTING at
  `2026-12-30T10:49:36Z`. Existing internal Test and Friends groups both include
  it. No testers/groups were added, and no external review or public App Store
  submission was made. Swedish/English notes from
  `fastlane/testflight/ios-1.0.1-41.json` were saved and read back at
  `2026-12-30T10:49:32Z`.
- Apple returned nonblocking SDK warning 90725: uploads from April 2027 require
  iOS 27 SDK/Xcode 27 or later. This build uses iOS 26.5 SDK and was accepted.
  The first archive attempt stopped before upload on Fastlane's short build-settings
  timeout; the retry used a 60-second base timeout. Signing changes generated
  locally by Fastlane were restored, with no profile or credential committed.
- IPA SHA-256:
  `27be732c9ac2e66800d1ee6131730d47adede0f19f9ecddc0e4c6e88c7f454ae`.
  Artifacts and reports are preserved under `.build/ReleaseAuditIOS41-20261230/`;
  logs use `.build/ios41-*`. The previous local release artifacts were retained.

## Verified iOS Release 40: 2026-12-09

- Source `55c28417ca944ce4027bd5e8f8babaa230fc9962` is main after PR #27 (UI
  tidy-up: empty-state actions in History and Dictionary, Clear search, a
  readable keyboard waveform in dark mode, accent labels on main actions, and
  Mac-only pill and Settings changes). Same dictation-only keyboard as build 39,
  so internal TestFlight only. No new provider, permission or data sharing.
- Locally on the identical PR head tree, 481 package tests (12 optional skips)
  and the iOS Simulator build passed; PR #27 CI passed on its second run after
  one timing flake in `TranscriptMenuTests`. The Xcode UI test suites were not
  run. Empty-state keys were checked in the Simulator; device behaviour is not
  established by Simulator checks.
- Archive signature verified; app, keyboard and widget extensions are build 40
  with `get-task-allow=false`. Apple accepted the upload at
  `2026-12-09T12:17:52Z`; processing completed at `2026-12-09T12:19:57Z`.
  Build `f61bb2f5-b95f-4a4e-83e7-cabea2383c8a` was independently verified
  VALID / IN_BETA_TESTING at `2026-12-09T12:21:29Z`. Existing internal Test and
  Friends groups both include it, with no new audience. External review and a
  public App Store submission were not requested or made.
- Swedish/English notes from `fastlane/testflight/ios-1.0.1-40.json` were saved
  and read back at `2026-12-09T12:20:13Z`. IPA SHA-256:
  `ab28084614e18beca287bf9a004e18532a9784b02f5c004307a47bd72da7fe66`.
  Logs use `.build/ios40-*`. The first signed build attempt stopped before
  upload because the shell had no UTF-8 locale; the rerun used `LC_ALL=en_US.UTF-8`.

## Verified iOS Release 39: 2026-12-09

- Source `c9aa75d9f68d7e78b7c9a2cc43e2b8ac5306d608` is main after PR #24
  (dictation-only keyboard with the open-Mumla key, as build 38) and PRs #23
  and #25 (Mac Command Mode and paste fix; their shared code only adds
  functions, so iPhone behaviour is unchanged). Internal TestFlight only: the
  open-Mumla key uses the responder chain, which App Review guideline 4.4.1
  forbids. No new provider, permission or data sharing.
- Locally on this source, 481 package tests (12 optional skips) and the iOS
  Simulator build passed; PR #24 CI passed. The 7 keyboard UI tests passed on
  the PR head before the merge. Device recording, the way back with the system
  ◀ link and haptics are not established by Simulator checks.
- Archive signature verified. Apple accepted the upload at
  `2026-12-09T08:59:29Z`; processing completed at `2026-12-09T09:01:34Z`.
  Build `d6499a7c-e6f4-4e8c-979a-9f7df9584b9e` was independently verified
  VALID / IN_BETA_TESTING at `2026-12-09T09:02:52Z`. Existing internal Test and
  Friends groups both include it, with no new audience. External review and a
  public App Store submission were not requested or made.
- Swedish/English notes from `fastlane/testflight/ios-1.0.1-39.json` were saved
  and read back at `2026-12-09T09:01:50Z`. IPA SHA-256:
  `5f4526556a84a9bc179b07d6a02e9717e26592aa47997f7800818354b3dabdaf`.
  Logs use `.build/ios39-*`.

## Verified iOS Release 38: 2026-12-09

- Source `294c5e4e945c8bbcd940211fbc702d067458be42` (PR #24, not merged at
  upload) makes the keyboard dictation-only: one large key, return, an
  automatic space between dictations, and a key that opens Mumla with
  `mumla://keyboard/start` to start the session. The open-Mumla key uses the
  responder chain, which App Review guideline 4.4.1 forbids, so this build is
  for internal TestFlight only. No new provider, permission or data sharing.
- Locally, 468 package tests (11 optional skips), the iOS Simulator build and 7
  keyboard UI tests on an English iPhone 17 Simulator (iOS 26.4) passed. Device
  recording, the way back with the system ◀ link and haptics are not
  established by Simulator checks.
- Build 37 already existed in App Store Connect with no runbook entry, so this
  upload received build 38. Archive signature verified; the keyboard keeps
  `group.com.mumla.app` and `get-task-allow=false`.
- Apple accepted the upload at `2026-12-09T08:27:54Z`; processing completed at
  `2026-12-09T08:31:00Z`. Build `2678f5c3-2451-4f58-8dd8-43de09c6ba8d` was
  independently verified VALID / IN_BETA_TESTING at `2026-12-09T08:32:38Z`.
  Existing internal Test and Friends groups both include it, with no new audience.
  External review and a public App Store submission were not requested or made.
- Swedish/English notes from `fastlane/testflight/ios-1.0.1-38.json` were saved
  and read back at `2026-12-09T08:31:22Z`. IPA SHA-256:
  `3aee1513f0af1518d834d9a3575e1d67eaa8aa2129dc4175e5b2ecefdc060179`.
  Logs use `.build/ios37-*` (preflight, build, upload) and `.build/ios38-*`.

## Verified iOS Release 36: 2026-11-13

- Source `f392a705a761973dcdf9a6dd646f1d41dd40d220` adds Classic/Native styles
  independently of appearance. Existing installations keep Classic. Keyboard
  styling travels through its existing shared session snapshot, with backward
  decoding support. No new provider, permission or data-sharing feature.
  App code is unchanged from the Mac release source `56476a2`; the intervening
  changes are release documentation only.
- Exact-source CI `43382823890` passed. Locally, 359 package tests (nine
  optional skips), 35 release-helper tests, 22 hosted iOS Simulator tests and
  three Native UI tests passed. Device recording, keyboard handoff, haptics and
  older-platform materials are not established by Simulator checks.
- Archive and extracted IPA passed four-bundle signature, profile/certificate,
  version, dSYM and entitlement audits. App/keyboard/widget retain their App
  Group; the preserved Watch identity and companion, model manifest and licenses
  pass. Debug signing is disabled, exported iCloud environment is Production,
  and Mac runtimes and audio capture are absent from the extensions.
- Apple accepted the upload at `2026-11-13T07:20:13Z`; processing completed at
  `2026-11-13T07:22:47Z`. Build `b2bfd162-07b5-4836-87f7-1c2aa4d42142` was
  independently verified VALID / IN_BETA_TESTING at `2026-11-13T07:23:08Z`.
  Existing internal Test and Friends groups both include it, with no new audience.
  External review and a public App Store submission were not requested or made.
- Swedish/English notes from `fastlane/testflight/ios-1.0.1-36.json` were saved
  and read back at `2026-11-13T07:23:08Z`. IPA SHA-256:
  `6de70dbf318f01ce23eae55f371bce2546a8c1af5e32cf885fb537c2f2b74729`.
  Artifact, symbols, before/after audience reports and audits are preserved under
  `.build/ReleaseAuditIOS36-20261113/`; logs use `.build/ios36-*`.
- An updated Developer Program License Agreement initially blocked membership
  access. The Account Holder accepted it; API access recovered before signing.
  No new certificate, identity or security exception was needed. Mac direct
  build 50 is published separately. Physical-device acceptance remains required.

## Verified iOS Release 35: 2026-10-28

- iOS `1.0.1 (35)`, app source
  `062cc5b3889915a5684a30412c5e26eb97a9f835`. Maintenance refresh from current
  main, retaining build 34's compact recorder, context-guided formatting,
  separate summaries, typing keyboard and Watch Voice Notes. The new DJI
  Mic Mini button control and menu-bar branding are Mac-only features.
- All 256 shared/Mac tests completed with zero failures and four opt-in model
  tests skipped; all 35 release-helper tests passed with 84 assertions. The
  Release Simulator preflight and signed iOS/Watch archive/export passed.
  Phone/iPad UI and hosted suites were not rerun for this maintenance refresh;
  build 34's test coverage and device-acceptance limits are recorded below.
- Archive and extracted IPA signatures, profiles, certificates, version/build
  and dSYM UUIDs verified for all four bundles, with `get-task-allow=false`.
  App/keyboard/widget retain `group.com.mumla.app`; Watch retains the original
  `com.mumla.app.watch` identity and WatchConnectivity architecture. Exported
  phone iCloud environment is Production. Extension capture/runtime isolation,
  Watch model manifest and licenses were checked. No identities were changed.
- Apple accepted the upload at `2026-10-28T09:41:51Z`; processing completed at
  `2026-10-28T09:45:39Z`. Build
  `a31416fe-287f-4c55-b1c9-80847d7f2c54` was independently verified `VALID`
  and `IN_BETA_TESTING` at `2026-10-28T09:46:03Z`. Existing Test and Friends
  groups both include it, without audience changes. The read-only report is
  `.build/ios35-availability.json`.
- IPA SHA-256:
  `281d54488c881ee287031aeba2a4a030832bb571fcb1f1dfa8241e4cc69daf28`.
  IPA, dSYMs and signing audits are retained in
  `.build/ReleaseAuditIOS35-20261028/`. Build and upload logs:
  `.build/ios35-build.log` and `.build/ios35-upload.log`.
- Swedish/English testing notes from `fastlane/testflight/ios-1.0.1-35.json`
  were published and read back at `2026-10-28T09:46:00Z`. No external review or
  public App Store submission was made.
- Physical DJI control, phone keyboard background capture, haptics, Watch
  recording/paired delivery and model quality remain hardware acceptance
  checks. Phone dictation remains Swedish-only; Watch supports Swedish and
  English. Meetings and iCloud sync are not implemented. No cloud fallback.
  Mac direct build 42 is a separate notarized beta.

## Verified iOS Release 34: 2026-10-20

- iOS `1.0.1 (34)`, app source
  `de4ba094ed819216eccf2c07d7d32c78d78d9b67`. Includes compact glass controls,
  optional context for formatting previews and the Voice Notes inbox, with
  the new Watch-local recorder/transcriber companion. iOS text generation
  still uses Apple's eligible on-device system model; Qwen is Mac-only.
- The Watch explicitly downloads a pinned 150 MB Whisper base model and
  records up to 60 seconds in Swedish or English, transcribing locally before
  queueing audio/text for the paired iPhone. Watch recordings, transfer state
  and the iPhone inbox are separate from existing dictation history.
- The initial upload was rejected because the new Watch target used
  `com.mumla.app.watchkitapp`. Restored the preserved `com.mumla.app.watch`,
  matched its distribution profile and rebuilt before the accepted upload.
  The rejected candidate is not the released IPA. Phone, keyboard, widget,
  team, iCloud and App Group identities remain unchanged.
- 242 shared/Mac tests completed with zero failures and four opt-in model
  tests skipped; all 35 release-helper tests passed, with 84 assertions.
  Release Simulator preflight and the final signed archive/export passed.
- The initial phone run passed 20 hosted tests and 31 of 32 UI cases. The
  context case tapped a control covered by the software keyboard. Corrected
  only the test's visible-viewport scroll and async completion checks; the
  final context case passed on phone and iPad. All phone cases are covered
  across those runs, not a fresh zero-failure full-suite rerun.
- The iPad run passed all 20 hosted and ten focused UI cases, including
  portrait/landscape recorder and keyboard layouts, Voice Notes, summaries,
  appearance and preferences. The additional context case passed separately.
  Final Watch tests completed three cases with zero failures and one optional
  live-model test skipped. Selected phone/iPad screenshots were inspected.
- Final archive and IPA signatures, profiles, certificates, version/build and
  dSYM UUIDs verified for all four bundles. All have `get-task-allow=false`.
  Phone/keyboard/widget retain their App Group; the Watch uses WatchConnectivity
  rather than that App Group. Exported phone iCloud is Production. Neither
  keyboard nor widget links speech capture or model runtimes; MLX/Sparkle are
  absent from iOS/Watch. Watch manifest and license resources were verified.
- App Store Connect accepted upload at `2026-10-20T18:14:24Z`. Processing
  completed at `2026-10-20T18:26:12Z`. Build
  `3435cf9a-6a76-4a41-bf14-8b2315990ecf` was independently verified `VALID`
  and `IN_BETA_TESTING` at `2026-10-20T18:26:55Z`. Both existing Test and
  Friends groups include it. No audience changes, external review or public
  App Store submission were made.
- Swedish/English testing notes from `fastlane/testflight/ios-1.0.1-34.json`
  were published and read back at `2026-10-20T18:21:18Z`.
- Final IPA SHA-256:
  `a572473831e7833e55e22836d55b5894035c2e7897ae3bcbfadd0ed8cc3bef42`.
  Preserved IPA/dSYM/audits: `.build/ReleaseAuditIOS34-20261020/`. Evidence:
  `.build/ios34-build-final.log`, `.build/ios34-upload-final.log`,
  `.build/ios34-availability-verified.log`, `.build/ios34-phone.xcresult`,
  `.build/ios34-ipad.xcresult`, `.build/ios34-context-verified.xcresult`,
  `.build/ios34-ipad-context-verified.xcresult` and
  `.build/ios34-watch-final.xcresult`.
- No physical device was connected. Watch microphone capture, interruptions,
  actual paired WatchConnectivity delivery, performance, memory and battery
  limits remain unverified. Phone keyboard background audio, first-word
  capture and haptics also require device acceptance. Phone/Mac dictation
  remains Swedish-only; English speech recognition is specific to the Watch
  beta. Meetings and iCloud sync remain unimplemented. Mac direct build 41 is
  a separate notarized beta, not a sandboxed Mac TestFlight release.

## Verified iOS Release 33: 2026-10-14

- iOS `1.0.1 (33)`, app source
  `da6f00f3d3fd467c425d69720733fb1bfeaa849f`. This is a maintenance refresh
  from current `main`, not a new keyboard design. Keeps build 32's typing
  keyboard, local formatting and separate summaries. Shared settings decode
  the newer Mac-only preferences compatibly. Recent Mac microphone, window
  and Secure Input changes do not add iOS features.
- 209 shared/Mac tests completed with zero failures and one opt-in live-model
  test skipped; 31 release-helper tests passed with 74 assertions. Release
  Simulator preflight, signed archive/export and source CI passed, including
  the full-history secret scan.
- The compact-iPhone run passed all 20 hosted and 29 UI tests. On iPad, all
  20 hosted tests and three portrait UI cases passed in the initial run.
  Two keyboard-extension cases initially failed on an ambiguous Settings
  selector; test-only commit `4c593b0add5faabb5e1f2bc32e317678f1f0d17a`
  scopes General navigation correctly. Both cases then passed on iPad and
  iPhone. This test-only change does not change the archived app source.
- Two iPad landscape assertions remain failed/unverified: the Simulator
  stayed in portrait after rotation was requested. Desktop inspection was
  unavailable while the host was locked. This is not a clean full iPad suite
  or verified landscape acceptance. Selected phone/iPad light, dark, keyboard,
  formatting and summary screenshots were inspected.
- Archive and extracted IPA signatures, embedded profiles and signed
  entitlements verified for app, keyboard and widget: matching version/build,
  expected team, certificate and App Group, with `get-task-allow=false`.
  Exported app has Production iCloud entitlements. Both extensions contain
  no ASR/text-model runtime, microphone capture or background-audio declaration.
  All three dSYM UUIDs match the exported binaries. Existing distribution
  profiles were reused.
- App Store Connect accepted the upload at `2026-10-14T11:58:22Z`;
  processing completed at `2026-10-14T12:01:28Z`. Build
  `ffa3a2e9-bf2a-4bbd-a14e-94ccf60ac7db` was verified `VALID` and
  `IN_BETA_TESTING` at `2026-10-14T12:01:43Z`. Existing Test and Friends
  groups both include the build, without audience changes.
- Swedish/English testing notes from `fastlane/testflight/ios-1.0.1-33.json`
  were published and read back at `2026-10-14T12:01:45Z`.
- IPA SHA-256:
  `999853a1b187b4c56430bf66611cf171f475df7f36486e05a8f0863e12a80aa2`.
  Preserved IPA, dSYM and signing audits:
  `.build/ReleaseAuditIOS33-20261014/`. Evidence: `.build/ios33-*.log`,
  `.build/ios33-phone.xcresult`, `.build/ios33-ipad.xcresult`,
  `.build/ios33-ipad-keyboard-final.xcresult` and
  `.build/ios33-phone-keyboard-final.xcresult`.
- No physical iPhone was connected. Background microphone continuity,
  first-word capture, haptics, iOS beta compatibility and actual Swedish model
  quality remain unverified. Start the keyboard session in Mumla and wait for
  SESSION READY before returning to the host app. This remains an experimental
  Swedish-only internal beta; English ASR, meetings and iCloud sync are not
  implemented. No Mac release, audience changes, external beta review or
  public App Store submission is included.

## Verified iOS Release 32: 2026-10-08

- iOS `1.0.1 (32)`, app source `8cdfff858e50fa12b1e3f451a57e931c957febfa`.
- Optional local formatting and separate summary previews with explicit
  acceptance, original restoration, and editable local style preferences.
  Includes the keyboard open-app attempt, prewarming and 15/60/120-minute
  session choices. Correctable transcript text wraps on compact screens.
- 190 shared/Mac tests completed with zero failures and one opt-in live-model
  test skipped; 31 release-helper tests passed. Hosted iOS tests and focused
  formatting/summary/preferences UI cases passed on phone and iPad. Screenshots
  were inspected. Fixtures do not establish real model quality or audio handoff.
- Final archive and extracted IPA signatures, profiles and signed entitlements
  verified for app, keyboard and widget: matching version/build, expected team,
  App Group and `get-task-allow=false`. Text-model runtime is not linked into
  either extension. Existing distribution profiles were reused.
- App Store Connect accepted upload at `2026-10-08T08:43:06Z`; processing
  completed at `2026-10-08T08:45:21Z`. Build
  `c9416845-a503-4481-b9a7-f2d1978e8db9` was `VALID` and `IN_BETA_TESTING` at
  `2026-10-08T08:46:23Z`. Existing Test and Friends groups include the build.
  No audience changes, external beta review or public App Store submission.
- Swedish/English testing notes were published and read back at
  `2026-10-08T08:46:25Z` from `fastlane/testflight/ios-1.0.1-32.json`.
- IPA SHA-256:
  `84a610de95d06070e4ab64885b617273de9874470284fc953faf2ee810eb16bc`.
  Local evidence: `.build/ios32-build-final.log`, `.build/ios32-upload.log`,
  `.build/ios32-archive-audit.json`, `.build/ios32-ipa-audit.json`,
  `.build/ReleaseAuditIOS32-20261008/`,
  `.build/LocalTextReleaseFinal-20261008.xcresult` and
  `.build/LocalTextIPadFinal-20261008.xcresult`.
- Apple Intelligence must be compatible, enabled and ready. Real Swedish
  summaries, latency and physical-device behavior remain unverified. Summaries
  stay experimental, with human review, and never replace or auto-paste over
  the original transcript. Swedish dictation only; meetings, English ASR and
  iCloud sync remain unimplemented. Mac direct build 37 is a separate beta.

## Verified iOS Release 31: 2026-10-06

- iOS `1.0.1 (31)`, source commit
  `bbaf0d6eebaf445f4a511a1119b62fcbc2d0a4d6`, pushed to `main`.
- Improves keyboard activation with payload-free local notifications after
  protected atomic writes, validated commands and polling as the fallback.
  Mic taps show arming/finishing acknowledgements instead of appearing missed.
  Recording is only shown after the app starts the clip. Setup shows permission,
  model-loading and microphone-startup stages and requires a real loaded model
  and foreground app before arming. The LCD has explicit VoiceOver status/value.
- Includes the everyday typing work from `e82e943`: capitalization, double-space
  punctuation, accents, spacebar cursor movement, local SV/EN suggestions,
  conservative autocorrect and correction undo. English ASR is not included.
- Passed 143 core/Mac tests, 31 release-helper tests (74 assertions) and 18 hosted
  iOS tests on compact phone and iPad. Seven phone UI cases are covered across
  regression runs; the initial arming accessibility assertion failed and was
  corrected, then all three final real-extension cases passed. Two final iPad
  UI cases passed. Screenshots were inspected. This is not a fresh complete
  zero-failure UI-suite run. Release preflight and signed archive/export passed.
- Archive and IPA signatures passed. App, keyboard and widget match
  `1.0.1 (31)`, the expected team, distribution certificate and App Group in
  signed entitlements/profiles, with `get-task-allow=false`. Both extensions
  contain no ASR-runtime, audio-engine/recorder/session class linkage or
  microphone/background-audio declarations. Existing profiles were reused.
- App Store Connect accepted the upload at `2026-10-06T13:27:30Z`;
  processing completed at `2026-10-06T13:30:07Z`.
- App `6759602919`, build ID `1e4a048e-208c-4492-8933-f8fd18ba4d4e`, verified
  `VALID` and `IN_BETA_TESTING` at `2026-10-06T13:30:45Z`. Existing `Test` and
  `Friends` groups both include it. No audience changes, external beta review
  or public App Store submission were made.
- Swedish and English notes from `fastlane/testflight/ios-1.0.1-31.json` were
  published and read back at `2026-10-06T13:30:42Z`.
- IPA SHA-256:
  `1494c6f7ac65bbe8251a7bd630114fe245324e5edd4a214dea8328fb528674db`.
  Preserved IPA, dSYM and signing audit:
  `.build/ReleaseAuditIOS31-20261006/`. Logs: `.build/ios31-*-20261006.log`.
- No physical device was connected. This remains an experimental keyboard
  beta: background microphone continuity in Messages/Mail/Notes, first-word
  capture, actual haptics and the reported iOS 27.2 beta remain unverified.
  Notifications cannot revive a suspended app. Start in Mumla, wait for
  SESSION READY, then manually return to the host app. No Mac release included.

## Verified iOS Release 30: 2026-10-06

- Experimental keyboard connection/activation update, iOS `1.0.1 (30)`, source
  commit `d84829044469aee934e0afb70d759a3d67a2f04d`.
- The explicitly started keyboard audio session now allows mixing with other
  apps' audio. The keyboard retains stale-session identity and termination
  reasons, distinguishing missing, expired and unresponsive sessions. Inactive
  mic guidance stays inside the keyboard; setup offers saved-clip recovery,
  confirmed discard and visible startup errors. The build 29 callback fix remains.
- Passed 132 core/Mac tests, 31 release-helper tests (74 assertions) and five
  hosted audio tests. The full signed Simulator run passed 18 of 19 UI cases;
  the remaining failure was an incorrect accessibility-type selector. After
  changing only that selector, the targeted case passed. All 24 cases are covered
  across those runs, not a single zero-failure full-suite run. Screenshots were
  inspected; Release compilation and signed archive/export passed.
- Archive and IPA signatures were verified. Main app, keyboard and widget have
  matching version/build, the expected team/certificate, signed and provisioned
  `group.com.mumla.app`, and `get-task-allow=false`. The extensions contain no
  FluidAudio, audio engine/recorder or microphone/background-audio declarations.
- App Store Connect accepted the upload at `2026-10-06T07:50:17Z`.
  Processing completed at `2026-10-06T07:52:26Z`.
- App `6759602919`, build ID `9dfb86e8-e488-4384-915e-f916a745417f`, verified
  `VALID` and `IN_BETA_TESTING` at `2026-10-06T07:53:13Z`. Existing `Test` and
  `Friends` groups both include it. No audience changes or external beta review
  submissions were made.
- Swedish and English notes from `fastlane/testflight/ios-1.0.1-30.json` were
  published and read back at `2026-10-06T07:52:58Z`.
- IPA SHA-256:
  `3fb7793009fec0e21689a384d24ec20d686ffc52d6ec2839aa4ee56d3ca7da3c`.
  Preserved IPA, dSYM and signing audit:
  `.build/ReleaseAuditIOS30-20261006/`. Logs: `.build/ios30-*-20261006.log`.
- Physical-iPhone session continuity is still unverified. No physical device
  was connected here, and Simulator fixtures do not capture audio or prove the
  background handoff to Messages/Mail/Notes. Retest on device and report the
  keyboard status and whether its Live Activity stays visible. No Mac build,
  external beta review or public App Store submission is included.

## Verified iOS Release 29: 2026-10-06

- Keyboard audio crash hotfix, iOS `1.0.1 (29)`, source commit
  `41d00ce2198e22d30f9e103ea87edf9bbd998ec3`.
- Fixes the main-actor isolation mismatch in the microphone tap reported in
  build 28. The signed Release callback was inspected against the original
  binary: build 28 contains the main-actor executor assertions, while build 29
  contains no actor-isolation calls in its audio callback. Executor checks were
  not disabled. See the regression analysis below.
- Passed 132 core/Mac tests, 31 release-helper tests (74 assertions), and all
  21 hosted/compact-iPhone tests: 4 real PCM callback regressions plus 17 UI
  tests. The final signed Simulator run has zero failures. Initial unsigned UI
  runs lacked the simulated App Group entitlement; they are not the final
  acceptance evidence. The Release preflight and signed archive/export passed.
- The archived app and exported IPA signatures passed. Main app, keyboard and
  widget have matching `1.0.1 (29)` versions, the expected team/certificate,
  signed and provisioned `group.com.mumla.app`, and `get-task-allow=false`.
  Neither extension links FluidAudio or has microphone/network entitlements.
- App Store Connect accepted the upload at `2026-10-06T05:42:01Z`; processing
  completed at `2026-10-06T05:44:14Z`.
- App `6759602919`, build ID `8b782324-6428-41b8-82fb-dccb1b6e9576`, verified
  `VALID` and `IN_BETA_TESTING` at `2026-10-06T05:45:22Z`. Existing `Test` and
  `Friends` groups both contain the build. No audience changes, external beta
  review or App Store release submission were made.
- Swedish and English notes from `fastlane/testflight/ios-1.0.1-29.json` were
  published and read back at `2026-10-06T05:44:34Z`.
- IPA SHA-256:
  `7a3cf81bcc6283aa179e341b1a4582a695ea36d62f2ecb96a963c7bb4683011d`.
- Preserved IPA, dSYM, signing and callback audits:
  `.build/ReleaseAuditIOS29-20261006/`. Final test evidence is
  `.build/keyboard-hotfix-signed-tests-20261006.xcresult`; release logs are
  `.build/ios29-*-20261006.log`.
- Physical-iPhone acceptance is still pending, especially session startup on
  the reported iOS 27.2 beta, actual recording, background transitions and
  haptics. This remains an experimental internal keyboard beta. No Mac release
  was built or uploaded in this run.

## Verified iOS Release 28: 2026-10-06

- iOS `1.0.1 (28)`, source commit
  `65d26f24e328670a1fa4dcff209a887616bd883c`.
- Includes the Rams-inspired icon, persistent System / Light / Dark controls,
  Mumla keyboard, local dictation sessions and the Live Activity. This is an
  experimental internal keyboard beta; physical-iPhone acceptance is pending.
- The Account Holder assigned the keyboard identifier to `group.com.mumla.app`.
  Regenerated its App Store profile and verified that the app and both extensions
  contain the group in their signed entitlements and embedded profiles.
- All three bundles have matching `1.0.1 (28)` versions, distribution signatures
  for team `PF2PWR4YG4`, and `get-task-allow=false`. The main app has production
  iCloud entitlements; neither extension links FluidAudio or carries microphone
  or network entitlements. Archive and exported-IPA signatures passed inspection.
- Reran 132 core/Mac tests and 31 release-helper tests (74 assertions), all
  passing. The iOS Release simulator preflight and signed archive/export passed.
  The prior 17 iPhone UI tests cover this unchanged app source; they were not
  rerun as part of this provisioning-only release attempt.
- App Store Connect accepted the upload at `2026-10-06T04:50:10Z`; processing
  completed at `2026-10-06T04:53:24Z`.
- App `6759602919`, build ID `67e14905-2b06-4cde-8178-34dd8a86f843`, verified
  `VALID` and `IN_BETA_TESTING` at `2026-10-06T04:54:10Z`. Existing internal groups
  `Test` and `Friends` both contain the build. No audience changes, external beta
  review or App Store release submission were made.
- Swedish and English notes from `fastlane/testflight/ios-1.0.1-28.json` were
  published and read back successfully at `2026-10-06T04:53:44Z`.
- IPA SHA-256:
  `cfe4cc272e439be25cd5d91003dfc233d4a7c04c152c5835f6ddb6851eda78c9`.
- Preserved IPA and signing audit: `.build/ReleaseAuditIOS28-20261006/`.
  Preflight, archive, upload, notes and final status logs are
  `.build/ios28-*-20261006.log`.
- Real-device background audio, insertion, interruptions and haptics still need
  the checklist in `docs/keyboard-plan.md`. Meetings, English routing and iCloud
  sync remain unimplemented. No Mac release was built or uploaded in this run.

## Keyboard Build Prerequisites

The keyboard ships in iOS build 28 as an experimental internal beta. Before each
signed archive, verify the extension identifiers and App Group capability:

- `com.mumla.app.keyboard`: keyboard extension, new identifier.
- `com.mumla.app.widgets`: keyboard Live Activity, preserved identifier.
- Both extensions and `com.mumla.app` require `group.com.mumla.app`.
- All three targets must have matching version/build numbers, distribution
  signatures and profiles for team `PF2PWR4YG4` with `get-task-allow=false`.
- Audit the embedded `.appex` bundles as well as the containing app. Neither
  extension should link FluidAudio or have microphone/network entitlements.
- Run the physical-iPhone checklist in [keyboard-plan.md](keyboard-plan.md).
  Unsigned device builds, Simulator tests and fixtures do not prove background
  audio, Neural Engine transcription or physical haptics.

### Keyboard Audio Callback Regression: 2026-10-06

- Device incident `E552FCE6-7D58-4FC9-86CC-57DB5E65739C` is from iOS build 28.
  Its image UUID `0991E59F-D827-33FD-BF34-74E7451421AE` matches the archived
  dSYM. The crashing frame resolves to the tap closure in
  `KeyboardAudioCapture.startSession()`.
- The closure inherited the main actor from `startSession()`, but AVAudioEngine
  invokes it on its audio queue. The shipped callback calls
  `swift_task_isCurrentExecutor` and `swift_task_reportUnexpectedExecutor`;
  the device trapped at the executor check before processing the buffer.
- The tap factory is now explicitly `nonisolated` and returns an `@Sendable`
  closure. Capture processing remains synchronous on the audio queue, with
  writer/error/meter state protected by the existing lock. Engine and audio
  session lifecycle operations remain on the main actor. No executor checks
  were disabled and no buffers are dispatched asynchronously to the UI actor.
- The new hosted `MumlaIOSTests` suite invokes the production callback with PCM
  buffers from a background queue, constructs it off-main, checks empty/loud
  buffers and verifies safe late invocation after capture deallocation.
  A negative control with a main-actor factory fails Swift 6 compilation.
- Hosted and keyboard UI tests need normal Simulator entitlements. Use
  `CODE_SIGN_IDENTITY=-`, not `CODE_SIGNING_ALLOWED=NO`: the latter removes the
  simulated App Group entitlement and prevents the session fixture from sharing
  data with the keyboard. The unsigned Release preflight remains valid as a
  compilation check, not an App Group runtime check.
- After a keyboard permission change, the UI tests explicitly terminate and
  relaunch the host with fixture arguments. This is test isolation only, not a
  production permission workaround.
- The submitted build 28 IPA, dSYM and original callback disassembly are
  preserved under `.build/ReleaseAuditIOS28-20261006/`. Physical-iPhone session
  startup, recording and background behavior still need retesting on build 29.

### iOS Build 28 Preparation: 2026-10-05

- Core tests: 130 passed. Compact iPhone Simulator: all 16 UI tests passed,
  including the actual keyboard's typing and single transcript insertion.
- Release tooling: 31 Ruby tests passed. An integration check on a temporary
  generated project verified all three explicit Release profiles without
  changing Debug or Mac configurations. The downloaded main-app profile passed
  the real entitlement/certificate check; the keyboard failed only membership.
- Release preflight passed. The initial automatic archive failed because
  Xcode provisioning authentication failed for the new keyboard identifier.
- Registered `com.mumla.app.keyboard` and enabled App Groups through Apple's
  API. The keyboard still needs membership in the existing `group.com.mumla.app`:
  Apple Developer -> Identifiers -> Mumla Keyboard -> App Groups -> Configure
  -> select that group -> Save.
- The explicit-profile retry confirmed that missing membership: it stopped at
  the profile validation gate before archiving. No iOS build 28 was uploaded.
- Created App Store profiles for the existing app and widget using the valid
  local distribution certificate. The previous profiles referenced a different
  certificate without its private key on this Mac.
- The iOS build lane now validates each target's profile, local certificate,
  bundle identity, distribution entitlements, App Group and main-app production
  iCloud capability. Only generated Release configurations use manual profiles;
  Debug and both Mac release lanes retain their existing setup.
- After saving keyboard membership, regenerate only its profile and archive:
  `fastlane ios build refresh_keyboard_profile:true`. Audit the signed IPA
  before `fastlane ios upload`, then publish the versioned testing notes and
  refresh `fastlane ios beta_status`.
- Notes are prepared in `fastlane/testflight/ios-1.0.1-28.json`. Physical-device
  keyboard/background-audio acceptance remains pending; this is an experimental
  internal beta, not evidence of the stable-release acceptance gate.

### Appearance and Icon Follow-Up: 2026-10-05

- Source now includes the new Rams-inspired icon and System / Light / Dark
  controls at the top of iPhone Settings. The preference persists across
  launches, sheets and keyboard session packets. System is the default.
- All 132 core/Mac tests, 31 release-helper tests and 17 final compact-iPhone UI
  tests passed. The final unsigned iOS Release simulator preflight also passed.
- UI test isolation was improved after rerun failures around extension-access
  changes and persistent custom-keyboard selection; no runtime workaround or
  permission bypass was added. Real-device keyboard acceptance remains pending.
- The current signed keyboard profile still lacks `group.com.mumla.app`.
  Apple Developer UI access is blocked by the locked build Mac. Complete the
  association above, then regenerate its profile using the documented lane.
- No new signed iOS archive or upload was made. Testing notes for build 28 now
  include the new icon and appearance selection. The notarized direct Mac 36
  release is separate from iOS and sandboxed Mac TestFlight.
- Evidence: `.build/appearance-ui-release-isolated.xcresult`,
  `.build/appearance-ios-release-preflight.log` and `docs/light-appearance.md`.

## macOS Release 29: 2026-10-01

- macOS `1.0.1 (29)`, source commit `7bfe96c` (recorder rendering fix from
  `b151913`).
- App Store Connect accepted the package at `2026-10-01T07:46:30Z`.
  Processing completed at `2026-10-01T07:49:42Z`.
- Build ID: `b026878f-4e70-428a-9e69-5651e8174b82`; verified `VALID` and
  `IN_BETA_TESTING` at `2026-10-01T07:51:06Z`. Both existing internal groups
  `Test` and `Friends` include the build. No audience changes or external beta
  review submissions were made; external state is `READY_FOR_BETA_SUBMISSION`.
- All 67 core/Mac tests and the Mac release preflight passed, including native
  panel-rendering checks for recording, short transcripts, and long transcripts.
  Archive/export passed. Exported app and installer signatures were verified
  against team `PF2PWR4YG4`; the app is universal arm64/x86_64, hardened,
  sandboxed, and has microphone/network entitlements without debugging access.
  The distribution profile expires `2027-07-03T11:46:39Z`.
- Fixes square bottom-edge artifacts and clips the mini recorder to transparent,
  rounded corners without making the panel focusable.
- Full unrestricted cross-app paste/learning still requires the direct Mac
  build, not the standard TestFlight sandbox. This release does not establish
  live auto-paste acceptance or resolve the sandbox limitation.
- Swedish and English testing notes from `fastlane/testflight/macos-1.0.1-29.json`
  were published and read back successfully at `2026-10-01T07:50:51Z`.
- Package SHA-256:
  `0358880b3791a5dfe4ef48e739521de873fe482acd4a8960b9921d162d60bf46`.
- Artifact: `.build/TestFlightMac/Mumla.pkg`; preserved package, expanded app,
  and entitlement/profile audit under `.build/ReleaseAudit29/`. Validation and
  upload logs are under `.build/release29-*.log`.
- iOS remains at its verified build 27; no iOS upload is part of this Mac release.

## macOS Release 28: 2026-09-30

- macOS `1.0.1 (28)`, source commit `7ff8af8` (paste changes from `1b674ef`).
- App Store Connect accepted the package at `2026-09-30T16:32:35Z`.
  Processing completed at `2026-09-30T16:34:43Z`.
- Build ID: `36b9e22c-8252-48db-ac79-d709b26119b8`; verified `VALID` and
  `IN_BETA_TESTING` at `2026-09-30T16:35:41Z`. Both existing internal groups
  `Test` and `Friends` include the build. No audience changes or external beta
  review submissions were made; external state is `READY_FOR_BETA_SUBMISSION`.
- 65 core/Mac tests and the Mac release preflight passed. Archive/export passed.
  The exported package's app and installer signatures were checked against team
  `PF2PWR4YG4`. The app is universal arm64/x86_64, hardened, sandboxed, and has
  microphone/network entitlements without a debugging entitlement. The embedded
  distribution profile expires `2027-07-03T11:46:39Z`.
- The package includes offline About/license notices and the paste-confirmation,
  clipboard-restoration, and successful-pill-dismissal changes. Full unrestricted
  cross-app paste/learning still requires the direct Mac build, not the standard
  TestFlight sandbox. Live cross-app device acceptance remains unverified.
- Swedish and English testing notes from `fastlane/testflight/macos-1.0.1-28.json`
  were published and read back successfully at `2026-09-30T16:35:44Z`.
- Package SHA-256:
  `2ec82a0a07f7cf1649aa6c7a0e44c27faac395d07a93f9bd3bbc3cbef1817d6e`.
- Artifact: `.build/TestFlightMac/Mumla.pkg`; preserved package, expanded app,
  and entitlement/profile audit under `.build/ReleaseAudit28/`.
- iOS remains at its verified build 27; no iOS upload is part of this Mac release.

## Verified iOS and macOS Release: 2026-09-30

- Both platforms: `1.0.1 (27)`, source commit `5bf1474`.
- iOS build ID: `d9098b27-ea63-4fb4-b821-e25eb63de0ce`.
- macOS build ID: `4685aac4-c5a3-4f88-9abd-0f9c7f8902b1`.
- App Store Connect app `6759602919`; both builds verified `VALID` and
  `IN_BETA_TESTING` at `2026-09-30T13:48:44Z`.
- Both are included in the existing internal `Test` and `Friends` groups.
  No audience changes or external review submissions were made.
- English and Swedish notes were published and read back on both platforms.
- The release includes the fixed recorder console, orange mechanical mode keys,
  retro typography, compact transcript actions, and offline About/model credits.
- 53 core/Mac tests and 27 iPhone/iPad UI runs passed for this release.
  Exported distribution signatures and entitlements were checked; the Mac
  installer signature was verified and its app is universal arm64/x86_64.
- Physical haptics and microphone quality still require device acceptance.
- The Mac TestFlight app is sandboxed. Its unrestricted cross-app Accessibility
  insertion/learning workflow is not supported by that sandbox. See
  [the direct Mac build](mac-direct-release.md) for the full dictation version.
- Build 27 does **not** include the subsequent auto-paste changes. Do not present
  it as the auto-paste fix.

Release state is a dated snapshot; use `fastlane ios beta_status` to refresh it.

## Previous iOS and macOS Release: 2026-09-29

- Both platforms: `1.0.1 (26)`, source commit `768bdcc`.
- iOS build ID: `2f758716-3a5d-481c-ba24-3560c9fb9ba8`.
- macOS build ID: `d6256734-6a31-4b94-8d3e-ad0b246b7791`.
- App Store Connect app `6759602919`; both builds verified `VALID` and
  `IN_BETA_TESTING` at `2026-09-29T04:51:42Z`.
- Both are included in the existing internal `Test` and `Friends` groups.
  No audience changes or external review submissions were made.
- Both preflights and archives/exports passed. Exported app signatures,
  identities, and distribution entitlements were checked. The Mac installer
  signature was verified; the Mac app is universal arm64/x86_64 and sandboxed.
- 50 core/Mac tests and 14 iPhone/iPad UI runs passed for this release.
- English and Swedish testing notes were published and read back successfully;
  source notes are under `fastlane/testflight/*-1.0.1-26.json`.
- Physical haptics, microphone quality, and cross-app hotkey/paste behavior in
  the Mac TestFlight sandbox still need device acceptance.
- The fixed-console, orange-key, typography, and About changes after `768bdcc`
  are not included in build 26 until a subsequent release is uploaded.

## Previous macOS Release: 2026-09-28

- Build: `1.0.1 (25)`, native macOS, macOS 14 minimum.
- App Store Connect app: `6759602919`.
- Build ID: `d96538d7-d0b8-4115-a0ab-7dc5e328798e`.
- Live processing state: `VALID`; internal state: `IN_BETA_TESTING`.
- Existing internal groups `Test` and `Friends` both include this build through
  their automatic all-builds access. No testers or groups were added.
- External state: `READY_FOR_BETA_SUBMISSION`. No external review was submitted.
- App signature and Mac App Store installer-package signature verified.
  App Sandbox and microphone-input entitlements are present; debugging
  entitlement is absent.
- Archive/export, 28 core tests, and the Mac Debug build passed in the release
  run. Native UI screenshots were inspected. This does not establish successful
  installation or audio/Accessibility behavior on a tester's Mac.
- Swedish and English testing notes were published and verified, and are retained in
  `fastlane/testflight/macos-1.0.1-25.json`.

First launch downloads the Swedish model separately.

## Commands

```bash
xcodegen generate --spec project.yml
swift test
bundle exec fastlane ios preflight
bundle exec fastlane ios build
bundle exec fastlane ios upload
bundle exec fastlane ios mac_preflight
bundle exec fastlane ios mac_build
bundle exec fastlane ios mac_upload
```

If Bundler is not configured for this checkout, use the system Fastlane:

```bash
fastlane ios preflight
fastlane ios build
fastlane ios upload
fastlane ios mac_preflight
fastlane ios mac_build
fastlane ios mac_upload
```

## Evidence To Record

- Preflight result: team, bundle ID, App Store Connect record status.
- Artifact result: `.build/TestFlight/Mumla.ipa`,
  `.build/TestFlight/Mumla.app.dSYM.zip`, and
  `.build/Mumla-fastlane.xcarchive`.
- Signature: `codesign --verify --deep --strict --verbose=2` on the archived
  `.app`.
- Entitlements: app and embedded provisioning profile, especially
  `application-identifier` and `get-task-allow=false`.
- Upload result and TestFlight processing/availability separately.

## macOS Notes

- The native macOS target is `MumlaMac`.
- macOS TestFlight uses the existing App Store Connect app record for
  `com.mumla.app`; `com.mumla.mac` is not present in App Store Connect.
- macOS artifacts are written to `.build/TestFlightMac/` and
  `.build/MumlaMac-fastlane.xcarchive`.
