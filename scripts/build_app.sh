#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

echo "Building SiliconFitApp and siliconfit CLI (release)..."
swift build -c release --product SiliconFitApp
swift build -c release --product siliconfit

BIN_DIR="$(swift build -c release --show-bin-path)"
APP_DIR="$ROOT_DIR/dist/SiliconFit.app"
CONTENTS="$APP_DIR/Contents"
MACOS="$CONTENTS/MacOS"
RESOURCES="$CONTENTS/Resources"

rm -rf "$APP_DIR"
mkdir -p "$MACOS" "$RESOURCES"

cp "$BIN_DIR/SiliconFitApp" "$MACOS/SiliconFitApp"
cp "$BIN_DIR/siliconfit" "$ROOT_DIR/dist/siliconfit"
if [ -d "$BIN_DIR/SiliconFit_SiliconFitCore.bundle" ]; then
  cp -R "$BIN_DIR/SiliconFit_SiliconFitCore.bundle" "$RESOURCES/"
fi

swift "$ROOT_DIR/scripts/generate_icon.swift" "$RESOURCES/AppIcon.icns"

cat > "$CONTENTS/Info.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>SiliconFitApp</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>dev.synapse.siliconfit</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>SiliconFit</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>0.1.1</string>
    <key>CFBundleVersion</key>
    <string>2</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
EOF

ditto -c -k --sequesterRsrc --keepParent "$APP_DIR" "$ROOT_DIR/dist/SiliconFit-macOS-arm64.zip"

echo "App bundle created at: $APP_DIR"
echo "Release archive created at: $ROOT_DIR/dist/SiliconFit-macOS-arm64.zip"
echo "Run with: open \"$APP_DIR\""
