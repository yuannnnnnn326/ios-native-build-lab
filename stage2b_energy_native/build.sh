#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"

sdk_path="$(xcrun --sdk iphoneos --show-sdk-path)"
sdk_version="$(xcrun --sdk iphoneos --show-sdk-version)"
xcode_version="$(xcodebuild -version)"
if [[ "$sdk_version" != 27.2 || "$xcode_version" != $'Xcode 27.2\nBuild version 27B52' ]]; then
    printf 'Unexpected toolchain: %s, SDK %s\n' "$xcode_version" "$sdk_version" >&2
    exit 1
fi

shasum -a 256 -c SOURCES.sha256
source_hash="$(shasum -a 256 SOURCES.sha256 | cut -d' ' -f1)"
build_id="2B-W-${source_hash:0:16}"
filename=libstage2b_energy_single_write.dylib
mkdir -p build/first build/repeat dist

xcrun --sdk macosx clang -std=c11 -Wall -Wextra -Werror EnergyTrial.c test_energy_trial.c -o build/test_energy_trial
build/test_energy_trial > build/trial.txt

for output in build/first build/repeat; do
    xcrun --sdk iphoneos clang -target arm64-apple-ios15.6 -isysroot "$sdk_path" \
        -fobjc-arc -fblocks -fvisibility=hidden -Os -Wall -Wextra -Werror -dynamiclib \
        "-DYYG_BUILD_ID=\"$build_id\"" NativeMenu.m EnergyReader.c EnergyTrial.c \
        -framework UIKit -framework Foundation -framework CoreGraphics -lobjc \
        "-Wl,-install_name,@rpath/$filename" -Wl,-no_adhoc_codesign \
        -o "$output/$filename"
done

binary="build/first/$filename"
cmp "$binary" "build/repeat/$filename"
xcrun --sdk iphoneos nm -n "$binary" > build/symbols.txt
xcrun --sdk iphoneos nm -u "$binary" > build/imports.txt
python3 verify_artifact.py "$binary" "$build_id" --symbols build/symbols.txt \
    --imports build/imports.txt > dist/INSPECTION.json
cp "$binary" dist/

{
    printf '%s\nSDK %s\nBuild ID %s\nSource manifest SHA-256 %s\n' \
        "$xcode_version" "$sdk_version" "$build_id" "$source_hash"
    xcrun --sdk iphoneos clang --version
    shasum -a 256 "$binary" "build/repeat/$filename"
    cat build/trial.txt
    xcrun --sdk iphoneos otool -l "$binary"
    cat build/imports.txt
} > dist/BUILD_AND_INSPECT.txt

(cd dist && shasum -a 256 "$filename" INSPECTION.json BUILD_AND_INSPECT.txt > SHA256SUMS)
cat dist/INSPECTION.json
