# Mumla for Mac 1.0.1 (54) - Instant Mic And Middle Mouse Beta

## New

- Middle mouse button dictation trigger (from #20). Turn it on in Settings under
  Mittenknapp på musen. It works alongside the trigger key: hold the button to
  dictate and release it to paste. A short click is passed on to the app, and
  clicks away from text go straight through. Capturing the click needs
  Accessibility; without it the button still dictates but clicks also reach the
  app. The settings are now grouped under Activation. It is off by default.
- Instant Mic (AirPods), in Settings next to Mikrofon. On a Mac with macOS 26 or
  later on Apple silicon and AirPods that support Stereo HFP, it switches the
  AirPods to Stereo HFP and keeps the microphone warm, so dictation starts
  faster and music keeps its stereo image while the microphone is in use. It
  uses a little battery. It is **off by default**.

## Safe by default

With Instant Mic off, Mumla behaves exactly as in build 53: it makes no
Bluetooth format changes, holds no microphone open, and follows the system
default input or your pinned microphone. With it on, a pinned microphone still
wins. If the AirPods are not supported, are already playing audio, or the switch
fails, Mumla records from the Mac's built-in microphone instead of AirPods, so
music stays in high-quality mode. Turning the setting off, disconnecting the
AirPods or quitting Mumla returns the AirPods to their normal format, and the
next launch restores it after a crash. The AirPods' previous volume is restored.
Existing recordings, settings and models are not changed.

## Install And Test

Choose Check for Updates in the direct Mac app, or quit Mumla and replace it
with the downloaded notarized app. Avoid running multiple Mumla copies at once.

Middle mouse: enable it, click in a text field, hold the middle button while
speaking, then release it to paste.

Instant Mic: with AirPods connected, turn on Instant Mic (AirPods), dictate, and
check the dictation starts quickly and the audio stays stereo. Turn it off and
check the AirPods return to normal. Report volume jumps, a missing microphone,
or changed behaviour of the AirPods stem press.

The Swift suite executes 409 tests with nine existing optional model/hardware
skips and no failures. New tests use fakes for the switching state machine,
restore paths, fallback selection and the off-by-default gate. Stereo HFP uses
private Bluetooth audio properties and has **not been tested with real AirPods**
before this beta; it can change with macOS updates, and a failed switch falls
back to the built-in microphone. Based on Airband (MIT, Kaeden Murphy); see
the licenses in About. Updater installation/relaunch remains a target-Mac
acceptance check. This is not a new iOS or sandboxed Mac TestFlight build.
