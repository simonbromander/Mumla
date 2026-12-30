# iOS keyboard adaptation for App Store review

Included in internal iOS TestFlight `1.0.1 (41)`; see the
[release receipt](testflight.md#verified-ios-testflight-41-2026-12-30).
Physical-iPhone acceptance remains pending.

## Scope

Keep the Rams recorder as the default keyboard surface when Full Access is on.
Remove the keyboard's responder-chain app launcher from all builds. Starting
a microphone session remains an explicit action in the containing Mumla app,
its widget or the Start Mumla keyboard shortcut. An inactive keyboard explains
those steps without navigating away from the writing app.

Apple's [keyboard rules](https://developer.apple.com/app-store/review/guidelines/#extensions)
also require keyboard input and useful operation without Full Access. Reuse the
existing local Swedish/English letter, number and symbol keyboard as a fallback:
show it automatically without Full Access and offer an ABC control from the
dictation surface. With Full Access, the user can switch back to dictation.
Full Access is required only for local communication with the containing app.
Typing must not read the shared session store or require a model or microphone.
Keep the bottom row inside the keyboard when a transcript preview appears in
landscape; that result state still uses compact controls.

This changes neither the audio engine nor the session protocol. The containing
app still owns audio capture and on-device transcription. Keep next-keyboard
selection, explicit recording, result claiming and one-time insertion intact.
No hidden capture, alternate review-only behavior, commerce in extensions,
App Store metadata changes or release upload are part of this work.

## Verification

- Exercise actual extension typing, editing and next-keyboard selection without
  Full Access, including local language and literal-field behavior.
- Exercise the default dictation surface, ABC switch, inactive/expired session
  instructions, permission changes and light/dark layouts in the UI harness.
- Exercise the real extension's session acknowledgement and exactly-once result
  insertion using a synthetic containing-app session, without recording audio.
- Build the extension with extension-safe APIs in Release. Check source and
  built extension for the removed dynamic app-launch selector.
- Run shared Swift tests and hosted iOS tests. Review the rendered keyboard,
  especially small screens, landscape, help and typing controls.

Use the [development guide's ad-hoc Simulator signing](development.md#ios-simulator)
for extension/session tests. Signing-disabled builds compile but do not grant
the App Group needed to verify communication between the app and keyboard.

## Review flow

Add the keyboard in Settings, leaving Full Access off to try local typing.
Letters (including å, ä and ö), numbers, symbols, space, delete and return are
available without a model or microphone session. The globe switches keyboards.

For dictation, download the model in Mumla, enable Full Access for local App Group
communication, and choose Start session in Mumla's keyboard setup. The widget and
Start Mumla keyboard shortcut are alternative explicit entry points. Switch back
to the writing app, choose Mumla and tap the microphone. The containing app owns
the microphone and model; the extension sends local commands and inserts text.
An inactive keyboard shows instructions instead of opening another app. ABC
opens typing; the waveform control switches back to the recorder.

## Local verification result

- Shared Swift tests: 486 executed, 11 optional skips, no failures.
- Hosted iOS tests: 40 executed, one opt-in StoreKit test skipped, no failures.
- Focused extension tests passed for local typing without Full Access, literal
  fields, acknowledgement before REC, exactly-once insertion and a stale session.
  Setup tests passed for duration persistence, the missing-model gate and explicit
  start links. No real microphone recording was made by these fixtures.
- Recorder and typing layouts were checked on iPhone 16e and iPad Pro simulators
  running iOS 26.5, in light and dark. iPad checks include a landscape launch,
  result preview, rotation in typing mode and switching modes while help is open.
- The arm64 iOS Simulator Release build passed. Its keyboard binary contains
  neither the removed launcher method nor its dynamic app-opening selector;
  the keyboard contains no coffee-tip purchase client. The Release app contains
  no keyboard-host test flag.

Simulator checks do not prove physical-iPhone background microphone continuity,
haptics or latency. Check a real device before submission and explain the session
flow in review notes. These changes address known guideline issues; Apple makes
the final review decision. The old pending App Store build must not be released
as a substitute for this source.
