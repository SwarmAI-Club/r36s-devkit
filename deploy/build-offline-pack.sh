#!/usr/bin/env bash
# Builds dist/r36s-offline-pack.zip - extract it at the ROOT of the SD card's
# EASYROMS partition (so a /roms/... tree appears), boot, then
# EmulationStation -> Ports -> OfflineInstall.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$ROOT/dist/r36s-offline-pack.zip"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

"$ROOT/tools/build.sh" "$ROOT/apps/ctest" "$ROOT/dist/ctest.love" >/dev/null

mkdir -p "$STAGE/roms/ports/offline" "$STAGE/roms/tools"
cp "$ROOT/deploy/offline/OfflineInstall.sh"      "$STAGE/roms/ports/OfflineInstall.sh"
for f in Photos.sh Music.sh Ebook.sh CTest.sh YouTube.sh; do
  cp "$ROOT/deploy/ports/$f" "$STAGE/roms/ports/$f"
done
cp "$ROOT/deploy/offline/WiFiFix.sh"  "$STAGE/roms/ports/WiFiFix.sh"
cp "$ROOT/deploy/offline/WiFiEnable.sh" "$STAGE/roms/ports/WiFiEnable.sh"
cp "$ROOT/deploy/offline/GPDebug.sh"  "$STAGE/roms/ports/GPDebug.sh"
mkdir -p "$STAGE/roms/ports/images"
cp "$ROOT"/assets/icons/*.png "$STAGE/roms/ports/images/"
cp "$ROOT/deploy/bin/r36s-gp-exit.py"            "$STAGE/roms/ports/offline/r36s-gp-exit.py"
cp "$ROOT/deploy/ports/YouTube.sh"               "$STAGE/roms/ports/offline/YouTube.sh"
cp "$ROOT/deploy/ports/YouTube-Play.sh"          "$STAGE/roms/ports/offline/YouTube-Play.sh"
cp "$ROOT/deploy/ports/CTest.sh"                 "$STAGE/roms/ports/offline/CTest.sh"
cp "$ROOT/dist/ctest.love"                       "$STAGE/roms/ports/offline/ctest.love"
for a in photos music ebook; do cp "$ROOT/dist/$a.love" "$STAGE/roms/ports/offline/$a.love"; done
cp "$ROOT/assets/icons/CTest.png"                "$STAGE/roms/ports/offline/CTest.png"
cp "$ROOT/deploy/system/r36s-hotkey.service"     "$STAGE/roms/ports/offline/r36s-hotkey.service"
cp "$ROOT/deploy/offline/WiFiFix.sh"             "$STAGE/roms/ports/offline/WiFiFix.sh"
cp "$ROOT/deploy/system/r36s-wifi-fix.service"   "$STAGE/roms/ports/offline/r36s-wifi-fix.service"
cp "$ROOT/deploy/system/r36s-wifi-boot.sh"       "$STAGE/roms/ports/offline/r36s-wifi-boot.sh"
cp "$ROOT/deploy/offline/GPDebug.sh"             "$STAGE/roms/ports/offline/GPDebug.sh"
printf "# line 1 = WiFi SSID  (2.4GHz only)\n# line 2 = WiFi password\n" > "$STAGE/roms/ports/offline/wifi.txt"
chmod +x "$STAGE/roms/ports/OfflineInstall.sh" "$STAGE/roms/ports/offline/"*.py "$STAGE/roms/ports/offline/"*.sh

mkdir -p "$ROOT/dist"
( cd "$STAGE" && zip -qr9 "$OUT" roms )
echo "built: $OUT"
unzip -l "$OUT"
