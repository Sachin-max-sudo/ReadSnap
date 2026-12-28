# ReadSnap 2.4.1

Native macOS utility for selecting text on screen and hearing it read aloud. The build targets Apple Silicon with macOS 15.2 or later. Hindi OCR depends on the languages supported by Apple Vision on your Mac. The tested Mac supports Hindi and English.

## Use

1. Open ReadSnap.app. You can keep it in a permanent location such as Applications before granting permission.
2. Press Shift + Command + 2 from any app. If direct selection is unavailable, choose a display in the macOS screen picker first. For direct selection, click Enable direct in the reader and grant ReadSnap access in Screen & System Audio Recording. Reopen the app if prompted. Settings lets you choose the picker even when direct selection is available.
3. Drag over the text on one display and release. Press Esc or right-click to cancel. Select a single paragraph or column for best results.
4. Auto-speak reads the result. Auto-copy replaces your clipboard with it. Switch either off independently. Click the menu bar icon for playback controls or to reopen the reader. Closing the window leaves shortcuts active. Command + Q quits the reader and hands the capture shortcut to ReadSnap Shortcut. It reopens the reader for area selection. Use Quit Shortcut Helper in the menu bar to stop it, or disable Keep shortcut active after Quit in Settings before quitting. No login item is installed. Open ReadSnap once after restarting your Mac.
5. Option + Command + S stops speech globally. Command + Return toggles speech in the app. The gear menu offers alternative capture shortcuts if another app has claimed the default.
6. Open image reads a local image. Paste accepts a copied image or text. Both work without Screen Recording access. Type or edit text and press Speak to read it. The Paste button replaces the reader contents. Command + V in the editor inserts text at the cursor.
7. In Settings → Voice or the reader menu, select a voice and use Preview. Rohan and Priyamvada use Indian speech models. Aman, Rishi, Tara and Lekha appear when installed. Rishi uses Roman transliteration for Hindi. For pronunciation corrections, add an entry such as `Pune = पुणे` under Settings → Pronunciations. Corrections apply to Rohan, Priyamvada and Lekha. They do not change the text or clipboard.
8. Choose a reading speed in the bottom right. Changing speed during neural playback does not restart the text.
9. Automatic recognition preserves Hindi support. English recognition uses a faster pass with a second pass for low-confidence results. First use may take longer while macOS prepares its models. The app prepares recognition on a synthetic sample and loads the selected voice in the background at launch.

## Privacy and limits

ReadSnap uses Apple Vision, ScreenCaptureKit and AVFoundation locally along with the bundled neural voice models. Mac voices can use temporary AIFF audio files removed after each render. It does not write screenshots or a capture history to disk. Clipboard sync and clipboard managers may retain copied text. Disable Auto-copy before reading sensitive material. macOS may need to download additional voices from Accessibility settings. Recognition can be imperfect for small type, mixed scripts, complex layouts and protected video. There is no translation feature.

## Rebuild

Install Apple Command Line Tools with a recent macOS SDK. From this folder run the following commands.

```sh
BOLSNAP_SIGN_ID="Apple Development" bash build.sh
open build/ReadSnap.app
```

To preserve the app identity across updates, build with the same Apple Development identity and bundle identifier.

Without BOLSNAP_SIGN_ID the script makes an ad-hoc test build. Its signing identity may change with each rebuild. Avoid replacing an authorized app with a test build. The development build is intended for local use.

If the macOS switch is enabled but direct selection is unavailable after a signature change, quit ReadSnap, remove only its stale entry from Screen & System Audio Recording, reopen the new copy and click Enable direct. A system picker authorization applies to a single selection in this app. The app requests no audio for the screenshot.

Run the repository setup steps in docs/BUILD.md before building. The preparation script creates the local speech data and libraries.

## Tests

```sh
bash test.sh
```

Tests use synthetic OCR samples and generate local voice examples under build/qa. They exercise muted playback, pause, resume, speed changes and stop. They need macOS audio and Vision services. No live screen content is captured by the tests.
