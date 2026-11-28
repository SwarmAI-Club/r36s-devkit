#!/usr/bin/env bash
# Run a game locally with LÖVE (uses the same staging as build.sh).
# usage: tools/run.sh <game-dir>
set -euo pipefail
GAME_DIR="${1:?usage: tools/run.sh <game-dir>}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
command -v love >/dev/null || { echo "LÖVE not installed (https://love2d.org)"; exit 1; }

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
cp -a "$GAME_DIR/." "$STAGE/"
cp "$ROOT/sdk/rg.lua" "$STAGE/rg.lua"
cp "$ROOT/assets/font8x8.png" "$STAGE/font8x8.png"
love "$STAGE"
