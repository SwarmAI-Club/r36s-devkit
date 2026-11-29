#!/usr/bin/env bash
# Build a .love package: stages the game + the SDK + the bitmap font.
# usage: tools/build.sh <game-dir> [output.love]
set -euo pipefail
GAME_DIR="${1:?usage: tools/build.sh <game-dir> [output.love]}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="${2:-$ROOT/dist/$(basename "$GAME_DIR").love}"
mkdir -p "$(dirname "$OUT")"
OUT="$(cd "$(dirname "$OUT")" && pwd)/$(basename "$OUT")"

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

cp -a "$GAME_DIR/." "$STAGE/"
cp "$ROOT/sdk/rg.lua" "$STAGE/rg.lua"
cp "$ROOT/assets/font8x8.png" "$STAGE/font8x8.png"
cp "$ROOT/assets/gbk.bin" "$STAGE/gbk.bin"
rm -rf "$STAGE/.git" "$STAGE"/.DS_Store
find "$STAGE" -maxdepth 1 -name '*.love' -delete

command -v zip >/dev/null || { echo "zip not found"; exit 1; }
( cd "$STAGE" && zip -qr9 "$OUT" . )
echo "built: $OUT ($(du -h "$OUT" | cut -f1))"
