#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"

sdk_path="$(xcrun --sdk iphoneos --show-sdk-path)"
sdk_version="$(xcrun --sdk iphoneos --show-sdk-version)"
xcode_version="$(xcodebuild -version)"
if [[ "$sdk_version" != 27.2 || "$xcode_version" != $'Xcode 27.2\nBuild version 27B52' ]]; then
    printf 'Unexpected build environment (%s; SDK %s)\n' "$xcode_version" "$sdk_version" >&2
    exit 1
fi
shasum -a 256 -c SOURCES.sha256

mkdir build dist
root=dist/payload
framework="$root/Stage0NCtor.framework"
binary="$framework/Stage0NCtor"
mkdir -p "$framework"

xcrun --sdk iphoneos clang -target arm64-apple-ios15.6 \
    -isysroot "$sdk_path" -Os -Wall -Wextra -Werror -dynamiclib \
    -Wl,-install_name,@rpath/Stage0NCtor.framework/Stage0NCtor \
    -Wl,-no_adhoc_codesign \
    src/constructor.c src/os_log_adapter.c -o "$binary"
cp Info.plist "$framework/Info.plist"
cp -p "$binary" "$root/libstage0n_ctor_oslog.dylib"

xcrun --sdk iphoneos nm -n "$binary" > build/symbols.txt
xcrun --sdk iphoneos nm -u "$binary" > build/imports.txt
python3 verify_artifact.py "$root" build/symbols.txt build/imports.txt > "$root/INSPECTION.json"
{
    printf '%s\nSDK %s\n' "$xcode_version" "$sdk_version"
    xcrun --sdk iphoneos clang --version
    xcrun --sdk iphoneos otool -l "$binary"
    xcrun --sdk iphoneos otool -tvV "$binary"
    cat build/symbols.txt build/imports.txt
} > "$root/BUILD_AND_INSPECT.txt"

(
    cd "$root"
    shasum -a 256 Stage0NCtor.framework/Stage0NCtor Stage0NCtor.framework/Info.plist \
        libstage0n_ctor_oslog.dylib INSPECTION.json BUILD_AND_INSPECT.txt > SHA256SUMS
)
tar -C "$root" -czf dist/stage0n-ios-arm64.tar.gz \
    Stage0NCtor.framework libstage0n_ctor_oslog.dylib INSPECTION.json BUILD_AND_INSPECT.txt SHA256SUMS
(cd dist && shasum -a 256 stage0n-ios-arm64.tar.gz > stage0n-ios-arm64.tar.gz.sha256)
cat "$root/INSPECTION.json"
