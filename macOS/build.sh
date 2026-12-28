#!/bin/bash
set -eu
cd "$(dirname "$0")"
out="${1:-build}"
mkdir -p "$out/cache" "$out/ReadSnap.iconset"
out="$(cd "$out" && pwd -P)"
compile=(swiftc -swift-version 5 -target arm64-apple-macos15.2 -module-cache-path "$out/cache")
"${compile[@]}" Icon.swift -o "$out/icon"
"$out/icon" "$out/ReadSnap.iconset"
bundle="$out/ReadSnap.app"
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources"
cp Info.plist "$bundle/Contents/"
cp "$out/ReadSnap.icns" "$bundle/Contents/Resources/"
"${compile[@]}" -O -import-objc-header c-api.h -L Support/Frameworks -lsherpa-onnx-c-api -Xlinker -rpath -Xlinker @executable_path/../Frameworks Neural.swift Engine.swift HotKeys.swift Control.swift Select.swift Interface.swift App.swift -o "$bundle/Contents/MacOS/ReadSnap"
cp -R Support/Frameworks "$bundle/Contents/"
cp -R Support/Voices Support/Licenses "$bundle/Contents/Resources/"
identity="${BOLSNAP_SIGN_ID:--}"
helper="$bundle/Contents/Helpers/ReadSnap Shortcut.app"
mkdir -p "$helper/Contents/MacOS"
cp Shortcut.plist "$helper/Contents/Info.plist"
"${compile[@]}" -O HotKeys.swift Shortcut.swift -o "$helper/Contents/MacOS/ReadSnapShortcut"
codesign --force --timestamp=none --sign "$identity" "$helper"
for lib in "$bundle"/Contents/Frameworks/*.dylib; do
    codesign --force --timestamp=none --sign "$identity" "$lib"
done
codesign --force --timestamp=none --sign "$identity" "$bundle"
codesign --verify --deep --strict "$bundle"
echo "Built $bundle"
