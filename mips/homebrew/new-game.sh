#!/usr/bin/env bash
# Scaffold a new libretro game project for the old MIPS R36S.
# usage: new-game.sh <target-dir> [name]
set -euo pipefail
DIR="${1:?usage: new-game.sh <target-dir> [name]}"
NAME="${2:-mygame}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[ -e "$DIR" ] && { echo "$DIR already exists"; exit 1; }
mkdir -p "$DIR"
cp "$HERE/template/game.c" "$HERE/template/libretro.h" "$DIR/"
sed "s/NAME ?= mygame/NAME ?= $NAME/" "$HERE/template/Makefile" > "$DIR/Makefile"
echo "created $DIR"
echo "next:"
echo "  cd $DIR && make            # builds libemu_$NAME.so"
echo "  ../install-game.sh /path/to/card libemu_$NAME.so \"My Game\" \"我的遊戲\""
