#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
APP_NAME="HomelabLauncher"
VOLUME_NAME="Homelab"
VERSION="1.0.0"
APP_PATH="build/${APP_NAME}.app"
DMG_PATH="Homelab-${VERSION}.dmg"
LAYOUT="Resources/dmg/DS_Store"
MOUNT="/Volumes/${VOLUME_NAME}"

./scripts/build-app.sh

WORK="$(mktemp -d)"
trap 'hdiutil detach "$MOUNT" -quiet 2>/dev/null || true; rm -rf "$WORK"' EXIT

swift scripts/make-dmg-background.swift "$WORK/background.png" 1
swift scripts/make-dmg-background.swift "$WORK/background@2x.png" 2
tiffutil -cathidpicheck "$WORK/background.png" "$WORK/background@2x.png" -out "$WORK/background.tiff" >/dev/null 2>&1

make_staging() {
  local staging="$1"
  rm -rf "$staging"
  mkdir -p "$staging/.background"
  cp -R "$APP_PATH" "$staging/"
  ln -s /Applications "$staging/Applications"
  cp "$WORK/background.tiff" "$staging/.background/background.tiff"
  cp Resources/AppIcon.icns "$staging/.VolumeIcon.icns"
}

mount_image() {
  if [[ -d "$MOUNT" ]]; then
    hdiutil detach "$MOUNT" -quiet
  fi
  hdiutil create -quiet -srcfolder "$1" -volname "$VOLUME_NAME" -fs HFS+ -format UDRW -ov "$2"
  hdiutil attach -quiet -readwrite -noverify -noautoopen "$2"
  SetFile -a C "$MOUNT"
  SetFile -a V "$MOUNT/.VolumeIcon.icns"
}

generate_layout() {
  make_staging "$WORK/layout"
  mount_image "$WORK/layout" "$WORK/layout.dmg"

  osascript <<APPLESCRIPT
tell application "Finder"
  tell disk "${VOLUME_NAME}"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set bounds of container window to {200, 120, 800, 548}
    set viewOptions to the icon view options of container window
    set arrangement of viewOptions to not arranged
    set icon size of viewOptions to 112
    set text size of viewOptions to 13
    set background picture of viewOptions to file ".background:background.tiff"
    set position of item "${APP_NAME}.app" of container window to {160, 190}
    set position of item "Applications" of container window to {440, 190}
    update without registering applications
    delay 2
    close
  end tell
end tell
APPLESCRIPT

  for _ in $(seq 1 100); do
    if [[ -f "$MOUNT/.DS_Store" ]] && grep -q "backgroundImageAlias" "$MOUNT/.DS_Store"; then
      mkdir -p "$(dirname "$LAYOUT")"
      cp "$MOUNT/.DS_Store" "$LAYOUT"
      hdiutil detach "$MOUNT" -quiet
      echo "Zapisano układ okna: $LAYOUT"
      return
    fi
    sleep 0.1
  done

  echo "Finder nie zapisał układu okna. Sprawdź zgodę na sterowanie Finderem." >&2
  exit 1
}

if [[ "${1:-}" == "--layout" || ! -f "$LAYOUT" ]]; then
  generate_layout
fi

make_staging "$WORK/staging"
cp "$LAYOUT" "$WORK/staging/.DS_Store"
mount_image "$WORK/staging" "$WORK/rw.dmg"
sync
hdiutil detach "$MOUNT" -quiet

rm -f "$DMG_PATH"
hdiutil convert -quiet "$WORK/rw.dmg" -format UDZO -imagekey zlib-level=9 -o "$DMG_PATH"

echo "Gotowe: $(pwd)/$DMG_PATH"
