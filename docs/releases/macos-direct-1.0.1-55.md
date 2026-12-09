# Mumla for Mac 1.0.1 (55) - AirPods Sound And Guided Setup Beta

## New

- High-quality AirPods sound, from Airband. Mumla keeps AirPods in 48 kHz
  stereo while the microphone is open, so music does not drop to call quality
  while you dictate. Turn it on in Settings under "Hög ljudkvalitet i AirPods",
  or in the menu bar under AirPods. Choose one of 3 modes: Balanced, Always
  Ready or Battery Saver. It is off by default. You no longer need the separate
  Airband app. If Airband is running, the AirPods menu can quit it.
- The microphone starts when you press the dictation key, not after the hold
  delay. The first word is kept. A tap or a shortcut such as Ctrl+C deletes the
  early audio. The orange microphone dot can show for a moment on a tap.
- A "Get started" card on the Dictate screen shows the 4 things dictation
  needs: the speech model, the microphone, the dictation key and Accessibility.
  Each row has one button. The card closes itself when all 4 are done.
- The Dictate screen shows the 3 gestures: hold the key and talk, press it
  twice for hands-free, and Escape to cancel.
- Opening Mumla again from Finder, Launchpad or Spotlight shows its window. The
  window opens on the desktop you are on.

## Improved

- The sidebar says "Behörighet saknas" until all permissions are granted.
- Settings rows explain what they do. The microphone row shows "Tillåten" when
  access is granted.
- Dictionary: Return saves a word, and the empty screen gives an example.
- History: the empty screen and a search with no results explain what to do.

## Changed From Build 54

The "Instant Mic (AirPods)" setting from build 54 is replaced by "Hög
ljudkvalitet i AirPods". If you turned Instant Mic on, turn the new setting on.
The middle mouse button trigger is unchanged.

## Install And Test

Choose Check for Updates in the direct Mac app, or quit Mumla and replace it
with the downloaded notarized app. Do not run more than one Mumla at a time.
Quit the Airband app if you use it.

1. Open Mumla. If the "Get started" card shows, complete each row.
2. Hold the dictation key in a text field, speak, and release the key. The text
   is pasted.
3. With AirPods connected, turn on "Hög ljudkvalitet i AirPods". Play music and
   dictate. The music stays in stereo.

The Swift suite runs 445 tests: 435 pass, 10 optional model or hardware tests
skip, and 0 fail. The release-helper tests and the iOS, Mac and Watch builds
pass. Live checks on a Mac covered the setup card, permissions, Dictionary,
History search, AirPods settings, reopening the window and the key-press start
time (55 ms with a warm microphone). A full spoken dictation into another app
was not checked for this build. High-quality AirPods sound uses private
Bluetooth audio properties and can change with macOS updates. Based on Airband
(MIT, Kaeden Murphy); see the licenses in About.
