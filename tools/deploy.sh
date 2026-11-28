#!/usr/bin/env bash
# Copy a built .love to the handheld.
# usage: tools/deploy.sh <file.love> [user@host]
#   default host: ark@192.168.1.121  (override with R36S_HOST env)
set -euo pipefail
LOVE_FILE="${1:?usage: tools/deploy.sh <file.love> [user@host]}"
HOST="${2:-${R36S_HOST:-ark@192.168.1.121}}"
[ -f "$LOVE_FILE" ] || { echo "no such file: $LOVE_FILE"; exit 1; }

scp "$LOVE_FILE" "$HOST:/roms/love2d/"
ssh "$HOST" "ls -l /roms/love2d/$(basename "$LOVE_FILE")"
echo "done - restart EmulationStation (or press START > Quit) to rescan the Love2d list"
