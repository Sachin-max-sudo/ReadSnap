#!/bin/bash
set -eu
cd "$(dirname "$0")"
root="$PWD"
out="${1:-build}"
mkdir -p "$out/cache" "$out/qa"
out="$(cd "$out" && pwd -P)"
ln -shf "$root/Support/Voices" "$out/qa/Voices"
for test in VoiceTests CaptureTests PlaybackTests Tests; do
    swiftc -swift-version 5 -O -target arm64-apple-macos15.2 -module-cache-path "$out/cache" -import-objc-header c-api.h -L Support/Frameworks -lsherpa-onnx-c-api -Xlinker -rpath -Xlinker "$root/Support/Frameworks" Engine.swift Neural.swift Select.swift "$test.swift" -o "$out/qa/$test"
done
if [[ "${2:-}" != "compile" ]]; then
    cd "$out/qa"
    ./VoiceTests
    ./CaptureTests
    ./PlaybackTests
    ./Tests
fi
