#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
shasum -a 256 -c SOURCES.sha256
build_id="2F2-MONEY-REPEAT-$(shasum -a 256 SOURCES.sha256 | cut -c1-16)"
sdk_path="$(xcrun --sdk iphoneos --show-sdk-path)"
switch_src=../energy-switch-probe
framework_name=YYGFriendlyObservation
provider_dir=build/link/EnergySwitch.framework
mkdir -p "$provider_dir" build/first build/repeat "dist/$framework_name.framework"
xcrun --sdk iphoneos clang -target arm64-apple-ios15.6 -isysroot "$sdk_path" \
    -dynamiclib "$switch_src/EnergySwitch.c" -fvisibility=hidden \
    -Wl,-install_name,@rpath/EnergySwitch.framework/EnergySwitch \
    -Wl,-no_adhoc_codesign -o "$provider_dir/EnergySwitch"

for out in build/first build/repeat; do
    xcrun --sdk iphoneos clang -target arm64-apple-ios15.6 -isysroot "$sdk_path" \
        -fobjc-arc -fblocks -fvisibility=hidden -Os -Wall -Wextra -Werror -dynamiclib \
        -I "$switch_src" -F build/link "-DYYG_BUILD_ID=\"$build_id\"" \
        "-DYYG_FRIENDLY_BUILD_ID=\"$build_id\"" \
        ObservationMenu.m MoneyReader.c MoneyTrial.c ObservationEntry.c FriendlySwitchLog.c FriendlySwitchObserver-first.o \
        -framework EnergySwitch -framework UIKit -framework Foundation -framework CoreGraphics -lobjc \
        "-Wl,-install_name,@rpath/$framework_name.framework/$framework_name" \
        -Wl,-exported_symbol,_YYGFriendlyObserveOnce -Wl,-no_adhoc_codesign \
        -o "$out/$framework_name"
done
cmp "build/first/$framework_name" "build/repeat/$framework_name"
framework="dist/$framework_name.framework"
cp "build/first/$framework_name" "$framework/$framework_name"
python3 - "$framework" "$build_id" <<'PY'
import plistlib
from pathlib import Path
import sys
folder, build = Path(sys.argv[1]), sys.argv[2]
info = dict(CFBundleIdentifier="com.example.yyg.friendly-observation", CFBundleExecutable=folder.stem,
            CFBundleName=folder.stem, CFBundleInfoDictionaryVersion="6.0", CFBundlePackageType="FMWK",
            CFBundleShortVersionString="1.0", CFBundleVersion="1", MinimumOSVersion="15.6",
            CFBundleSupportedPlatforms=["iPhoneOS"], YYGProbeBuild=build)
(folder / "Info.plist").write_bytes(plistlib.dumps(info))
PY

{
    printf 'Build ID %s\nSDK ' "$build_id"
    xcrun --sdk iphoneos --show-sdk-version
    xcodebuild -version
    otool -L "$framework/$framework_name"
    xcrun --sdk iphoneos nm -gU "$framework/$framework_name"
    xcrun --sdk iphoneos nm -u "$framework/$framework_name" | awk '/YYG/ { print }'
} | tee dist/BUILD_AND_INSPECT.txt
grep -q '_YYGFriendlyObserveOnce$' dist/BUILD_AND_INSPECT.txt
grep -q '_YYGEnergySwitchGet$' dist/BUILD_AND_INSPECT.txt
grep -q '_YYGEnergySwitchSet$' dist/BUILD_AND_INSPECT.txt
(cd dist && shasum -a 256 "$framework_name.framework/$framework_name" "$framework_name.framework/Info.plist" BUILD_AND_INSPECT.txt > SHA256SUMS)
