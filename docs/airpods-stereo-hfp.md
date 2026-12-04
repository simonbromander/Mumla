# AirPods Stereo HFP: 2026-12-04

Mac dictation and meeting recording can keep AirPods sounding like AirPods while
the microphone is open. The approach is adapted from
[Airband](https://github.com/kaedendev/airband) (MIT, Copyright (c) 2026 Kaeden
Murphy); see `THIRD_PARTY_NOTICES.md`.

## Behaviour

Everything below is behind one setting, **Instant Mic (AirPods)** in Mikrofon
settings, off by default. While it is off, Mumla makes no Bluetooth format
changes, holds no input open, follows the system default input as in earlier
builds, and has no built-in microphone fallback. Turning it off restores A2DP
at once, or when the current recording ends.

- Before capture starts, `MicrophoneRouteCoordinator` resolves the input. A
  pinned microphone always wins.
- If the input is AirPods that report Stereo HFP support (`shsp`, `shen`, a
  settable `btfo`) on macOS 26 or later on Apple silicon, Mumla sends `btfo=1`,
  waits for `avcp` to report `tsco`, and restores the pre-switch volume.
- When the last recording ends, cancels, or fails, Mumla stops input IO, sends
  `btfo=0`, waits for `tacl`, and restores the volume. App quit sends `btfo=0`
  synchronously. A UserDefaults marker lets the next launch restore A2DP after a
  crash.
- With the setting on, Instant Mic also keeps the AirPods in Stereo HFP between
  recordings, so A2DP returns when the setting is turned off, the AirPods
  disconnect, or Mumla quits (a recording in progress restores when it ends).
- A headset already in HFP (for example during a call) is left as it is.
- If Stereo HFP is unavailable, output is already playing (`btfo=1` would land in
  24 kHz Low Stereo), or the request fails, and nothing is pinned, Mumla records
  from the built-in microphone so music stays in A2DP.
- `MicrophoneRecorder` no longer falls back silently to a Bluetooth system
  default. A failed start tries the built-in microphone first and reports the
  fallback.

## Instant Mic

Off by default. Turn it on under Settings > Instant Mic (AirPods); the toggle is
disabled on Macs without Stereo HFP support. The former hidden `MumlaInstantMic`
default is migrated into settings once and then removed. When enabled, Mumla keeps supported AirPods in Stereo HFP
with a silent zero-stream IOProc between recordings, so the microphone starts
faster. It is released when the AirPods disconnect, another microphone is pinned,
the setting is turned off, or the app quits.

## Verification

Unit tests in `Tests/MumlaMacTests/MicrophoneRouteTests.swift` cover the state
machine, restore paths, Instant Mic, and fallback selection with fakes. Real
AirPods behaviour is not verified yet: the BTAudioHAL properties are private and
can change with macOS updates, and volume and stem-press behaviour in `tsco` need
a hands-on check.
