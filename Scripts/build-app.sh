#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${1:-0.2.2-beta}"
DIST_DIR="$ROOT_DIR/dist"
APP_DIR="$DIST_DIR/Diver.app"
ZIP_PATH="$DIST_DIR/Diver-v${VERSION}-macOS-arm64.zip"

cd "$ROOT_DIR"

# Auto-select MacOSX26.5.sdk if CLT MacOSX27.sdk lacks SwiftUIMacros
if [[ -z "${SDKROOT:-}" && -d "/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk" && ! -d "/Applications/Xcode.app" ]]; then
  export SDKROOT="/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk"
fi

echo "Building Diver (release)..."
swift build -c release

BIN_PATH="$(swift build -c release --show-bin-path)/Diver"
if [[ ! -x "$BIN_PATH" ]]; then
  echo "Error: release binary not found at $BIN_PATH" >&2
  exit 1
fi

echo "Assembling $APP_DIR..."
rm -rf "$APP_DIR" "$ZIP_PATH"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources/Assets"

cp "$BIN_PATH" "$APP_DIR/Contents/MacOS/Diver"
cp "$ROOT_DIR/Assets/Diver.icns" "$APP_DIR/Contents/Resources/Diver.icns"
cp "$ROOT_DIR"/Assets/DiverIcon*.png "$APP_DIR/Contents/Resources/Assets/"
cp "$ROOT_DIR/Scripts/diver" "$APP_DIR/Contents/Resources/diver"
chmod +x "$APP_DIR/Contents/Resources/diver"

cat > "$APP_DIR/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>Diver</string>
    <key>CFBundleIconFile</key>
    <string>Diver</string>
    <key>CFBundleIdentifier</key>
    <string>com.mumeez.diver</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Diver</string>
    <key>CFBundleDisplayName</key>
    <string>Diver</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSSupportsAutomaticGraphicsSwitching</key>
    <true/>
    <key>NSDesktopFolderUsageDescription</key>
    <string>Diver needs access to your Desktop folder to browse and manage your files.</string>
    <key>NSDocumentsFolderUsageDescription</key>
    <string>Diver needs access to your Documents folder to browse and manage your files.</string>
    <key>NSDownloadsFolderUsageDescription</key>
    <string>Diver needs access to your Downloads folder to browse and manage your files.</string>
    <key>NSRemovableVolumesUsageDescription</key>
    <string>Diver needs access to removable volumes to browse and manage files on external drives.</string>
    <key>CFBundleDocumentTypes</key>
    <array>
        <dict>
            <key>CFBundleTypeName</key>
            <string>Folder</string>
            <key>CFBundleTypeRole</key>
            <string>Viewer</string>
            <key>LSItemContentTypes</key>
            <array>
                <string>public.folder</string>
            </array>
        </dict>
    </array>
</dict>
</plist>
EOF

echo "Ad-hoc signing Diver.app..."
codesign --force --deep --sign - "$APP_DIR"

echo "Zipping $ZIP_PATH..."
ditto -c -k --sequesterRsrc --keepParent "$APP_DIR" "$ZIP_PATH"

echo "Done! Built:"
echo "  App: $APP_DIR"
echo "  Zip: $ZIP_PATH"
