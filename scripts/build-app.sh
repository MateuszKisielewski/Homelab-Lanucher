#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
APP_NAME="HomelabLauncher"
DISPLAY_NAME="Homelab"
BUNDLE_ID="local.homelab.launcher"
VERSION="1.0.0"
APP_DIR="build/${APP_NAME}.app"

swift build -c release --arch arm64 --arch x86_64 2>/dev/null \
  || swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"

rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"
cp "$BIN_DIR/$APP_NAME" "$APP_DIR/Contents/MacOS/$APP_NAME"

if [[ ! -f Resources/AppIcon.icns ]]; then
  ./scripts/make-icns.sh
fi
cp Resources/AppIcon.icns "$APP_DIR/Contents/Resources/AppIcon.icns"
mkdir -p "$APP_DIR/Contents/Resources/en.lproj" "$APP_DIR/Contents/Resources/pl.lproj"
printf '"NSLocalNetworkUsageDescription" = "Homelab checks whether your services on the local network respond.";\n' > "$APP_DIR/Contents/Resources/en.lproj/InfoPlist.strings"
printf '"NSLocalNetworkUsageDescription" = "Homelab sprawdza, czy Twoje usługi w sieci lokalnej odpowiadają.";\n' > "$APP_DIR/Contents/Resources/pl.lproj/InfoPlist.strings"

cat > "$APP_DIR/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>${DISPLAY_NAME}</string>
    <key>CFBundleDisplayName</key><string>${DISPLAY_NAME}</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundleExecutable</key><string>${APP_NAME}</string>
    <key>CFBundleIdentifier</key><string>${BUNDLE_ID}</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>${VERSION}</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>CFBundleDevelopmentRegion</key><string>en</string>
    <key>CFBundleLocalizations</key><array><string>en</string><string>pl</string></array>
    <key>LSMinimumSystemVersion</key><string>15.0</string>
    <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSLocalNetworkUsageDescription</key>
    <string>Homelab checks whether your services on the local network respond.</string>
    <key>NSAppTransportSecurity</key>
    <dict>
        <key>NSAllowsLocalNetworking</key><true/>
        <key>NSAllowsArbitraryLoads</key><true/>
    </dict>
</dict>
</plist>
PLIST

codesign --force --options runtime --sign - "$APP_DIR" >/dev/null
touch "$APP_DIR"
echo "Gotowe: $(pwd)/$APP_DIR"

if [[ "${1:-}" == "--install" ]]; then
  rm -rf "/Applications/${APP_NAME}.app"
  cp -R "$APP_DIR" /Applications/
  echo "Zainstalowano w /Applications/${APP_NAME}.app"
fi
