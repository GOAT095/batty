#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/Batty.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
OBJ_DIR="$BUILD_DIR/obj"
ICONSET_DIR="$OBJ_DIR/AppIcon.iconset"
ICNS_FILE="$ROOT_DIR/Batty/Resources/AppIcon.icns"

rm -rf "$APP_BUNDLE" "$OBJ_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR" "$OBJ_DIR"

echo "Generating AppIcon.icns..."
swift "$ROOT_DIR/scripts/generate_icon.swift" "$ICNS_FILE"

SDK_PATH="$(xcrun --show-sdk-path)"
TARGET="arm64-apple-macosx14.0"

echo "Compiling C/Objective-C bridge..."
clang -c "$ROOT_DIR/Batty/Bridge/SMCBridge.c" \
    -target "$TARGET" -isysroot "$SDK_PATH" -O2 \
    -o "$OBJ_DIR/SMCBridge.o"

clang -c "$ROOT_DIR/Batty/Bridge/PowerUIBridge.m" \
    -target "$TARGET" -isysroot "$SDK_PATH" -fobjc-arc -O2 \
    -o "$OBJ_DIR/PowerUIBridge.o"

echo "Compiling Swift sources..."
swiftc \
    -target "$TARGET" \
    -sdk "$SDK_PATH" \
    -import-objc-header "$ROOT_DIR/Batty/Bridge/Batty-Bridging-Header.h" \
    -O \
    -parse-as-library \
    -framework SwiftUI \
    -framework AppKit \
    -framework IOKit \
    -framework Foundation \
    -framework ServiceManagement \
    "$OBJ_DIR/SMCBridge.o" \
    "$OBJ_DIR/PowerUIBridge.o" \
    "$ROOT_DIR/Batty/Models/BatteryStatus.swift" \
    "$ROOT_DIR/Batty/Services/BatteryReader.swift" \
    "$ROOT_DIR/Batty/Services/ChargeController.swift" \
    "$ROOT_DIR/Batty/Views/MenuBarBatteryIcon.swift" \
    "$ROOT_DIR/Batty/Views/BatteryGaugeView.swift" \
    "$ROOT_DIR/Batty/Views/MenuBarPopoverView.swift" \
    "$ROOT_DIR/Batty/Views/DashboardWindowView.swift" \
    "$ROOT_DIR/Batty/BattyApp.swift" \
    -o "$MACOS_DIR/Batty"

cp "$ROOT_DIR/Batty/Resources/Info.plist" "$CONTENTS_DIR/Info.plist"
cp "$ICNS_FILE" "$RESOURCES_DIR/AppIcon.icns"
printf 'APPL????' > "$CONTENTS_DIR/PkgInfo"
xattr -cr "$APP_BUNDLE" 2>/dev/null || true

echo "Signing Batty.app (ad-hoc)..."
codesign --force --deep --sign - "$APP_BUNDLE"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP_BUNDLE" >/dev/null 2>&1 || true

echo "Built $APP_BUNDLE successfully."
