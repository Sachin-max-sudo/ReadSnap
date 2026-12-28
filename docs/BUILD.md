# Build ReadSnap

Pick one platform. The three projects share the pronunciation data under [speech](../speech), but compile independently. Preparation copies files into ignored build directories. It needs no GitHub credentials or signing keys.

## 1. Gather the speech inputs

Read the [model notices](NOTICES.md) before obtaining the models. Only use resources you have permission to use.

1. In a Python 3.12 environment, install the conversion dependency with `python -m pip install onnx==1.24.0`.
2. In [Piper voices at the source revision](https://huggingface.co/rhasspy/piper-voices/tree/6992629d6fdfcf57cbf19cae34e747a532a390f6), locate the following model paths. Place each file and its companion `.onnx.json` in `vendor/models/`. Subfolders work too.
   - `hi/hi_IN/rohan/medium/hi_IN-rohan-medium.onnx`
   - `hi/hi_IN/priyamvada/medium/hi_IN-priyamvada-medium.onnx`
   - `en/en_US/lessac/medium/en_US-lessac-medium.onnx`
3. Copy the complete `piper_tts/espeak-ng-data` directory from [piper-tts 1.9.2](https://pypi.org/project/piper-tts/1.9.2/) into `vendor/espeak-ng-data/`. Verify that `vendor/espeak-ng-data/phontab` exists.

Run preparation from the repository root. Use `--models`, `--espeak` and `--runtime` to point at existing local directories instead. The script converts model metadata and builds the local token files. It makes no network requests.

## 2. Prepare your platform

### macOS 15.2+ · Apple Silicon

Install Apple Command Line Tools. From the Apple Silicon [sherpa-onnx-core 1.13.8 wheel](https://pypi.org/project/sherpa-onnx-core/1.13.8/), copy `libonnxruntime.dylib` and `libsherpa-onnx-c-api.dylib` from `sherpa_onnx/lib` into `vendor/macOS/`.

```sh
python tools/prepare.py macOS
cd macOS
bash build.sh
open build/ReadSnap.app
```

See [signing, capture and tests](../macOS/README.md). The default build uses ad-hoc signing. Voice tests expect Aman, Rishi, Tara and Lekha to be installed.

### Windows 10 or 11 · x64

Install .NET 10 SDK. Collect these archives in `vendor/Windows/` without unpacking them.

| Dependency | Local file |
| --- | --- |
| [sherpa-onnx-core](https://pypi.org/project/sherpa-onnx-core/1.13.8/) | Windows x64 wheel, version 1.13.8 |
| [MSVC runtime](https://pypi.org/project/msvc-runtime/14.51.36231/) | One win_amd64 wheel, tested with cp312 |
| [Tesseract](https://www.nuget.org/packages/Tesseract/5.2.0) | `tesseract.5.2.0.nupkg` |
| [English](https://www.npmjs.com/package/@tesseract.js-data/eng) and [Hindi](https://www.npmjs.com/package/@tesseract.js-data/hin) OCR data | npm archives v1.0.0 renamed to `eng.tgz` and `hin.tgz` |

```sh
python tools/prepare.py Windows
cd Windows
dotnet publish ReadSnap.csproj -c Release -r win-x64 --self-contained true -o publish
```

Read the [Windows shortcuts and testing notes](../Windows/README.md).

### Android 10+

Install JDK 17 and Android SDK platform 35. Set ANDROID_HOME. Use the [sherpa-onnx 1.13.8 release](https://github.com/k2-fsa/sherpa-onnx/releases/tag/v1.13.8) Android AAR with TTS support as `vendor/Android/sherpa.aar`.

```sh
python tools/prepare.py Android
cd Android
./gradlew :app:assembleDebug
```

On Windows use `gradlew.bat`. The first Gradle run needs network access for build dependencies. Find the debug APK under `app/build/outputs/apk/debug/`. Use your own signing setup for release builds. See [capture permissions](../Android/README.md).

## 3. Smoke test

Paste a mixed Hindi and English sentence. Check Preview, Speak, Pause and Stop. Make a fresh selection and verify that the text matches the selected area. Turn off Auto-copy and check that the previous clipboard contents remain unchanged.
