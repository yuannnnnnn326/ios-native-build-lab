set -euo pipefail

export COPYFILE_DISABLE=1

sdk="$(xcrun --sdk iphoneos --show-sdk-path)"
app="Payload/ProbeHost.app"
fw="$app/Frameworks"

mkdir -p "$fw/EnergySwitch.framework"
mkdir -p "$fw/SwitchConsumer.framework"
mkdir -p host-dist

xcrun --sdk iphoneos clang \
  -target arm64-apple-ios15.6 -isysroot "$sdk" \
  -std=c11 -Wall -Wextra -Werror \
  -fvisibility=hidden -dynamiclib EnergySwitch.c \
  -Wl,-install_name,@rpath/EnergySwitch.framework/EnergySwitch \
  -Wl,-no_adhoc_codesign \
  -o "$fw/EnergySwitch.framework/EnergySwitch"

xcrun --sdk iphoneos clang \
  -target arm64-apple-ios15.6 -isysroot "$sdk" \
  -std=c11 -Wall -Wextra -Werror \
  -fvisibility=hidden -dynamiclib SwitchConsumer.c \
  -F "$fw" -framework EnergySwitch \
  -Wl,-install_name,@rpath/SwitchConsumer.framework/SwitchConsumer \
  -Wl,-no_adhoc_codesign \
  -o "$fw/SwitchConsumer.framework/SwitchConsumer"

xcrun --sdk iphoneos clang \
  -target arm64-apple-ios15.6 -isysroot "$sdk" \
  -fobjc-arc -Os -Wall -Wextra -Werror \
  -F "$fw" \
  -framework EnergySwitch -framework SwitchConsumer \
  -framework UIKit -framework Foundation \
  -Wl,-rpath,@executable_path/Frameworks \
  -Wl,-no_adhoc_codesign \
  SwitchHost.m -o "$app/ProbeHost"

python3 - <<'PY'
import plistlib
from pathlib import Path

app = Path("Payload/ProbeHost.app")
identifier = "com.example.energy-switch-probe"

common = {
    "CFBundleInfoDictionaryVersion": "6.0",
    "CFBundleVersion": "1",
    "CFBundleShortVersionString": "1.0",
    "CFBundleSupportedPlatforms": ["iPhoneOS"],
    "MinimumOSVersion": "15.6",
}

host = dict(common,
    CFBundleIdentifier=identifier,
    CFBundleExecutable="ProbeHost",
    CFBundleName="SwitchProbe",
    CFBundleDisplayName="Switch Probe",
    CFBundlePackageType="APPL",
    UIDeviceFamily=[1],
    UILaunchScreen={},
    UIApplicationSceneManifest={
        "UIApplicationSupportsMultipleScenes": False,
        "UISceneConfigurations": {
            "UIWindowSceneSessionRoleApplication": [{
                "UISceneConfigurationName": "Default",
                "UISceneDelegateClassName": "ProbeHostScene"
            }]
        }
    }
)

(app / "Info.plist").write_bytes(plistlib.dumps(host))

for name in ("EnergySwitch", "SwitchConsumer"):
    framework = dict(common,
        CFBundleIdentifier=identifier + "." + name,
        CFBundleExecutable=name,
        CFBundleName=name,
        CFBundlePackageType="FMWK"
    )
    path = app / "Frameworks" / (name + ".framework") / "Info.plist"
    path.write_bytes(plistlib.dumps(framework))
PY

plutil -lint "$app/Info.plist"
plutil -lint "$fw/EnergySwitch.framework/Info.plist"
plutil -lint "$fw/SwitchConsumer.framework/Info.plist"

{
  xcodebuild -version
  otool -L "$app/ProbeHost"
  otool -L "$fw/SwitchConsumer.framework/SwitchConsumer"
} | tee host-dist/HOST_BUILD.log

zip -qr host-dist/SwitchProbe-unsigned.ipa Payload

(cd host-dist && shasum -a 256 SwitchProbe-unsigned.ipa HOST_BUILD.log > SHA256SUMS)

echo "HOST BUILD COMPLETE"
