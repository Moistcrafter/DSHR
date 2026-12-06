#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
simulator="${1:-${SIM:-64A86C9F-43BB-4879-97AD-AE2208A7DC11}}"
build=$(mktemp -d "${TMPDIR:-/tmp}/trace-probe.XXXXXX")
app="$build/TraceProbe.app"
mkdir "$app"
cat > "$app/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.sloplang.TraceProbe</string>
<key>CFBundleExecutable</key><string>TraceProbe</string>
<key>CFBundleName</key><string>Trace Probe</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>MinimumOSVersion</key><string>26.0</string>
<key>LSRequiresIPhoneOS</key><true/>
<key>UIDeviceFamily</key><array><integer>1</integer></array>
<key>NSContactsUsageDescription</key><string>ChatKit looks up participants for the trace conversation.</string>
<key>UILaunchScreen</key><dict/>
<key>UIApplicationSceneManifest</key><dict>
 <key>UIApplicationSupportsMultipleScenes</key><false/>
 <key>UISceneConfigurations</key><dict>
  <key>UIWindowSceneSessionRoleApplication</key><array><dict>
   <key>UISceneConfigurationName</key><string>Messages</string>
   <key>UISceneDelegateClassName</key><string>TraceScene</string>
  </dict></array>
 </dict>
</dict>
</dict></plist>
PLIST
sdk=$(xcrun --sdk iphonesimulator --show-sdk-path)
xcrun --sdk iphonesimulator clang -isysroot "$sdk" \
  -target "$(uname -m)-apple-ios26.0-simulator" -fobjc-arc \
  -framework UIKit -framework Foundation -framework CoreGraphics -framework Contacts -framework QuartzCore \
  TraceProbe.m -o "$app/TraceProbe"
xcrun simctl install "$simulator" "$app"
echo "$app"
