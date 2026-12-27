# Mumla for Mac 1.0.1 (57) - Clearer Feedback Beta

## New

- Undo for deleted words. When you delete a word in Dictionary, an Undo
  ("Ångra") row takes its place until you add a word or leave the page.
- Jump to live ("Hoppa till live"). When you scroll up in a live meeting
  transcript, it stays where you are reading. Click the button, or scroll to
  the end, to follow the meeting again.

## Fixed

- The recorder pill keeps its last content while it fades out. Before, it showed
  the idle recorder for a moment after each paste.
- The pill stays on the display where it appeared. Before, it could jump to
  another display when the pointer moved there.
- When you close the download pill, it stays closed while the model downloads.
  Press the dictation key to see it again.
- The recording light is easier to see on the green display, most of all in
  dark mode. So is the Command Mode hint when no text is selected.
- "Copied" shows only for the text you copied, and clears after a moment.
- Escape closes the transcript, About, Format and Text preferences panels.
- Seven pill messages that were always in English now also exist in Swedish.

## Improved

- Settings are grouped: Activation, Text, Audio, Display, Meetings and System.
- The main action in each group, such as Copy, stands out.
- Clicks pass through the pill as soon as it starts to fade.
- The meeting prompt fades in instead of appearing at once. Reduce Motion is
  respected.
- The empty History page now says that the latest 100 dictations are saved. The
  limit itself has not changed.

## Install And Test

Choose Check for Updates in the direct Mac app, or quit Mumla and replace it
with the downloaded notarized app. Do not run more than one Mumla at a time.

1. Dictate into any app. After the paste, the pill fades without changing.
2. Delete a word in Dictionary and click "Ångra". The word returns to its place.
3. Start a meeting and scroll up while text arrives, with a trackpad and with a
   mouse wheel. The transcript stays still. Click "Hoppa till live".

All audio and text processing stays on your Mac. The Swift suite runs 485
tests: 473 pass, 12 optional model or hardware tests skip, and 0 fail. The iOS,
Mac and Watch builds pass. These interface changes were not checked by hand
before the build was made.
