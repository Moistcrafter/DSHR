#!/bin/sh
set -eu
uikit_interface="$SDKROOT/System/Library/Frameworks/UIKit.framework/Modules/UIKit.swiftmodule/arm64-apple-ios-simulator.swiftinterface"
mkdir -p "$(dirname "$SCRIPT_OUTPUT_FILE_0")"
cat "$uikit_interface" "$SRCROOT/Support/UIKitMaterial.declarations" > "$SCRIPT_OUTPUT_FILE_0"
