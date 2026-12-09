# Mumla for Mac 1.0.1 (56) - Dictation Modes And Command Mode Beta

## New

- Dictation modes. Choose how Mumla writes your dictation: Original, Clean
  ("Ren"), List ("Lista"), Message ("Meddelande") or Email ("E-post"). The
  recorder pill shows the 5 modes while you record. Click one to change the
  mode of this dictation.
- Automatic mode per app. Mumla remembers the mode you pick for each app, for
  example Message in Slack and Email in Mail. Settings lists these apps under
  "Lägen per app", where you can change or remove each one.
- Message and Email rewrite the text with the local text model. They remove
  filler words and shape the text as a chat message or an email body. A check
  keeps numbers, dates, links, names and negations such as "inte" and "not".
  If the rewrite fails the check, Mumla pastes your original words. History
  always keeps the original.
- Command Mode. Select text in any app, hold Shift and the dictation key, and
  say how to change the text, for example "gör det kortare" or "translate to
  English". Release the keys. The local text model edits the selection, and
  the paste replaces it. History keeps the original selection, and Cmd+Z in the
  app undoes the paste.

## Fixed

- Paste works again on Macs where the system-wide Accessibility lookup fails.
  Before this fix, Mumla found no text field on such a Mac and copied every
  dictation to the clipboard instead of pasting it. Now Mumla asks the app in
  front directly.
- Mumla now finds text fields in Slack, Claude, Teams, Notion and other
  Electron apps. It asks each app to build its Accessibility tree when the app
  comes to the front.

## Changed

- The "Formatera före inklistring" switch is replaced by "Standardläge". If the
  switch was on, the default mode is Clean. If it was off, the default mode is
  Original.

## Install And Test

Choose Check for Updates in the direct Mac app, or quit Mumla and replace it
with the downloaded notarized app. Do not run more than one Mumla at a time.

1. Hold the dictation key in a text field, speak, and release the key. The text
   is pasted.
2. Hold the dictation key in Slack and click "Meddelande" in the pill. Speak
   and release. The text is pasted as a short message.
3. Select a sentence, hold Shift and the dictation key, and say "gör det mer
   formellt". Release. The sentence is replaced.

All text processing stays on your Mac. The Swift suite runs 480 tests: 468
pass, 12 optional model or hardware tests skip, and 0 fail. The real local
text model passed 6 of 6 rewrite cases and 6 of 6 Command Mode cases. On the
release Mac, the owner checked paste and Command Mode by hand.
