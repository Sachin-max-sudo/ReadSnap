# ReadSnap for Windows 1.2

Open ReadSnap-Windows-x64.exe on a 64-bit Windows 10 or 11 PC with an Intel or AMD processor. This is a portable personal build. It includes .NET, the voice engines and offline OCR models. Keep about 1 GB of free space. The first launch unpacks dependencies into the per-user .NET cache and can take longer than later launches. There is no installer. This application is unsigned.

## Select and listen

1. Open a page with text. Press Ctrl + Shift + 2. The shortcut in the reader shows the active combination if the first choice is in use.
2. Draw a rectangle or circle around the words with the left mouse button. Release to read. The captured area is the rectangle enclosing the entire stroke. Use one display at a time. Right-click or press Esc to cancel.
3. With Auto-speak enabled, ReadSnap reads in the background. With Auto-copy enabled, it replaces the clipboard. Both can be disabled. Enable Show reader after screen selection in Settings to display the text automatically.
4. Press Ctrl + Alt + P to pause or resume and Ctrl + Alt + S to stop. If another program uses the same shortcut, the tray menu offers the same controls.
5. Double-click the ReadSnap icon in the notification area to reopen the reader. The icon can be under the up arrow. Closing the reader leaves the shortcuts enabled. To quit, right-click the tray icon and select Exit ReadSnap, or press Ctrl + Q in the reader.

## More ways to read

- Choose Open image for a local picture. Paste accepts text and images from the clipboard. You can also type text in the reader. Press Ctrl + Enter to speak or pause.
- The default Rohan voice uses the Indian pronunciation rules for Hindi, Hinglish and English. Use Preview to compare Priyamvada, Lessac and available Indian SAPI voices. Use Settings to override a word, for example Pune = पुणे. Changes affect speech only. Speed changes apply to upcoming phrases.
- For small type, zoom the page. Choose Hindi or English under Settings for a single-language selection. Protected windows or videos can appear blank. OCR can make mistakes, especially across multiple columns.
- ReadSnap processes selections on this computer. It keeps no screenshot files or reading history. Clipboard applications and Windows clipboard sync may retain copied text. Disable Auto-copy when reading sensitive information. Settings and personal pronunciations are stored in %LOCALAPPDATA%\BolSnap\options.json.

## Rebuilding from source

Use the .NET 10 SDK and run this in the project directory.

    dotnet publish ReadSnap.csproj -c Release -r win-x64 --self-contained true -o publish

The initial build needs the Microsoft targeting and runtime packs from NuGet. The runtime does not fetch models or make online speech requests. Keep the Data folder intact, including the matching version 1.13.8 of the sherpa-onnx C interface, model assets, Windows libraries and licenses. Review Data/Licenses and the voice model cards before any redistribution. This build is intended for personal use.

## Verification

Cross-compiled on macOS. The portable Windows bundle was checked for its GUI executable format, exported native functions, bundled runtimes, and the integrity of model and library files. The shared C# recognition and speech code was exercised using native macOS libraries, synthetic English and Hindi OCR inputs and all three voice models. Live Windows UI, global shortcuts and the Windows audio device have not been tested on a Windows PC.
