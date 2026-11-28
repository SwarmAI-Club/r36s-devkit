#!/usr/bin/env bash
# Build and install the Photos / Music / Ebook ports on an R36S running ArkOS.
# usage: deploy/install-media-apps.sh [user@host]
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HOST="${1:-${R36S_HOST:-ark@192.168.1.121}}"

for app in photos music ebook ctest; do
  "$ROOT/tools/build.sh" "$ROOT/apps/$app" "$ROOT/dist/$app.love"
done

ssh "$HOST" "mkdir -p /roms/ports/apps /roms/ports/images /roms/photos /roms/ebooks"
scp "$ROOT/dist/photos.love" "$ROOT/dist/music.love" "$ROOT/dist/ebook.love" "$ROOT/dist/ctest.love" "$HOST:/roms/ports/apps/"
scp "$ROOT/deploy/ports/run-app.sh" "$HOST:/roms/ports/apps/run-app.sh"
scp "$ROOT/deploy/ports/Photos.sh" "$ROOT/deploy/ports/Music.sh" "$ROOT/deploy/ports/Ebook.sh" "$ROOT/deploy/ports/CTest.sh" "$HOST:/roms/ports/"
scp "$ROOT/assets/icons/Photos.png" "$ROOT/assets/icons/Music.png" "$ROOT/assets/icons/Ebook.png" "$ROOT/assets/icons/CTest.png" "$HOST:/roms/ports/images/"

ssh "$HOST" "chmod +x /roms/ports/apps/run-app.sh /roms/ports/Photos.sh /roms/ports/Music.sh /roms/ports/Ebook.sh /roms/ports/CTest.sh"
echo "installed. restart EmulationStation to see Ports -> Photos / Music / Ebook / Controller Test"
