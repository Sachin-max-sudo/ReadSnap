![ReadSnap — Select an area. Listen in your language.](docs/banner.svg)

<div align="center">

**[Build ReadSnap](docs/BUILD.md)**　 · 　**[Suggest an improvement](https://github.com/Sachin-max-sudo/ReadSnap/issues/new?template=suggestion.yml)**　 · 　**[Report a problem](https://github.com/Sachin-max-sudo/ReadSnap/issues/new?template=bug.yml)**

</div>

## Download ReadSnap

| Android 10+ | Windows 10 / 11 · x64 | macOS 15.2+ · Apple Silicon |
| :--- | :--- | :--- |
| **[Download APK · 1.3](https://github.com/Sachin-max-sudo/ReadSnap/releases/download/readsnap-desktop-mobile/ReadSnap-Android-1.3.apk)** | **[Download EXE · 1.2](https://github.com/Sachin-max-sudo/ReadSnap/releases/download/readsnap-desktop-mobile/ReadSnap-Windows-1.2-x64.exe)** | **[Download DMG · 2.4.1](https://github.com/Sachin-max-sudo/ReadSnap/releases/download/readsnap-desktop-mobile/ReadSnap-Mac-2.4.1-arm64.dmg)** |
| Open the signed APK on your phone. | Run the portable app. | Drag ReadSnap into Applications. |

[Release notes](https://github.com/Sachin-max-sudo/ReadSnap/releases/latest) · [SHA-256 checksums](https://github.com/Sachin-max-sudo/ReadSnap/releases/download/readsnap-desktop-mobile/SHA256SUMS.txt) · [All versions, including BolSnap](https://github.com/Sachin-max-sudo/ReadSnap/releases) · [Third-party notices](https://github.com/Sachin-max-sudo/ReadSnap/releases/download/readsnap-desktop-mobile/Third-Party-Notices.txt)

> [!IMPORTANT]
> The Windows executable is unsigned. The Mac build is ad-hoc signed and has no Apple notarization. Your operating system may block these downloads. Check the file against the published checksum before installation.

## From a screen selection to speech

Select a paragraph in a PDF, a screenshot or a web page. ReadSnap recognises the words, shows editable text and reads it aloud. You can also paste text or open an image without sharing your screen.

> **Try Hinglish**　“Kal subah meeting hai. Please check your email.”  
> Choose a voice, use **Preview**, then press **Speak**. If a name sounds wrong, add a pronunciation such as `Pune = पुणे`. The copied text keeps its original spelling.

| Platform | Source version | Start a selection | Voice options |
| --- | --- | --- | --- |
| [macOS](macOS/) | 2.4.1 · Apple Silicon | <kbd>⇧</kbd> <kbd>⌘</kbd> <kbd>2</kbd> | Settings → Voice or reader menu |
| [Windows](Windows/) | 1.2 · x64 | <kbd>Ctrl</kbd> <kbd>Shift</kbd> <kbd>2</kbd> | Reader dropdown and Preview |
| [Android](Android/) | 1.3 · Android 10+ | Quick Settings tile or app | Tap Voice, then Preview |

**Building from source**　This repository contains three native projects. The [setup guide](docs/BUILD.md) explains how to supply the third-party models and runtime files locally. Installers and bundled speech models are distributed through Releases, separate from the source tree. The Windows and Android builds still need playback testing on physical devices.

<p align="center">
  <img src="docs/mac.png" alt="ReadSnap on macOS with Hindi and English text in the reader" width="58%" />
  &nbsp;&nbsp;
  <img src="docs/android.png" alt="Android reader with a Quick Settings tile option" width="27%" />
</p>

<p align="center"><sub>Interface previews from macOS 2.4 and Android 1.2. Voice controls have since been updated.</sub></p>

### Reading controls

- **Listen in context.** Turn on Auto-speak and leave Show reader after capture off to stay on the page.
- **Compare voices.** Rohan and Priyamvada use local speech models. Additional voices depend on the operating system and installed languages.
- **Control the clipboard.** Turn off Auto-copy before selecting private content. Clipboard managers and device sync may retain copied text.

### Screen access

macOS offers a system picker and direct selection. Android offers standard screen sharing and an optional Accessibility shortcut on Android 11+. Only enable it if you understand what screen access allows. Protected windows may appear blank. ReadSnap uses local recognition and speech resources. Review your selected system voice provider before reading sensitive material.

## Feedback box

| 💡 Share a suggestion | 🐞 Report a bug |
| :--- | :--- |
| Want a new shortcut, a pronunciation fix or a different reading control? | Having trouble with selection, text recognition, playback or installation? |
| **[Open suggestion form →](https://github.com/Sachin-max-sudo/ReadSnap/issues/new?template=suggestion.yml)** | **[Open bug report →](https://github.com/Sachin-max-sudo/ReadSnap/issues/new?template=bug.yml)** |

हिंदी, Hinglish और English में लिख सकते हैं। **Reports are public.** Use sample text and remove sensitive details. [Browse existing reports](https://github.com/Sachin-max-sudo/ReadSnap/issues) before submitting.

---

[Build instructions](docs/BUILD.md) · [Third-party notices](docs/NOTICES.md) · [Contributing](CONTRIBUTING.md)
