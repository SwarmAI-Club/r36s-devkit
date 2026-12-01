#!/usr/bin/env bash
# Install a homebrew libretro core + ROM entry + cover onto an OLD R36S card.
#
# usage: install-game.sh <card-root> <libemu_x.so> <Name> [ChineseName] [Platform] [cover.png]
#   Platform defaults to FC (NES). The ROM file is created as <Name>.<ext>.
#
# What it updates (all with .bak backups):
#   cubegm/cores/<core>.so
#   cubegm/cores/config.xml     (core registration)
#   cubegm/cores/filelist.xml   (ROM -> core)
#   <Platform>/<Name>.<ext>     (4-byte dummy)
#   <Platform>/filelist.csv     (per-platform game list)
#   cubegm/allfiles.lst         (master index)
#   <Platform>/images/<Name>.png
set -euo pipefail

CARD="${1:?usage: install-game.sh <card-root> <libemu_x.so> <Name> [Chinese] [Platform] [cover.png]}"
SO="${2:?missing .so}"
NAME="${3:?missing game name}"
CN="${4:-$NAME}"
PLAT="${5:-FC}"
COVER="${6:-$(dirname "$SO")/cover.png}"

CORES="$CARD/cubegm/cores"
[ -f "$CORES/config.xml" ] || { echo "not an OLD R36S card ($CORES/config.xml missing)"; exit 1; }

declare -A EXT=( [FC]=nes [SFC]=sfc [MD]=bin [GB]=gb [GBC]=gbc [GBA]=gba [GG]=gg [SMS]=sms
                 [PCE]=pce [PS]=iso [MAME]=zip [ATARI]=a26 [NGPC]=ngpc [WSC]=ws )
ROME="$PLAT/$NAME.${EXT[$PLAT]:-bin}"

BASECORE="$(basename "$SO")"                 # libemu_mygame.so
COREID="${BASECORE%.so}"                     # libemu_mygame
[ -f "$SO" ] || { echo "no such .so: $SO"; exit 1; }

echo "== copying core"
cp -f "$SO" "$CORES/$BASECORE"

echo "== config.xml"
[ -f "$CORES/config.xml.bak" ] || cp "$CORES/config.xml" "$CORES/config.xml.bak"
if ! grep -q "$COREID" "$CORES/config.xml"; then
  {
    echo
    echo "<core>"
    echo "<emucore name=\"$COREID\" file=\"$BASECORE\" />"
    echo "<supported_extensions>${EXT[$PLAT]:-BIN}</supported_extensions>"
    echo "</core>"
  } >> "$CORES/config.xml"
fi

echo "== filelist.xml"
[ -f "$CORES/filelist.xml.bak" ] || cp "$CORES/filelist.xml" "$CORES/filelist.xml.bak"
grep -q "$ROME" "$CORES/filelist.xml" || \
  printf '<file name="%s" core="%s" />\n' "$ROME" "$BASECORE" >> "$CORES/filelist.xml"

echo "== rom placeholder"
mkdir -p "$CARD/$PLAT/images"
printf 'HB01' > "$CARD/$ROME"

echo "== per-platform filelist.csv"
CSV="$CARD/$PLAT/filelist.csv"
if [ -f "$CSV" ]; then
  [ -f "$CSV.bak" ] || cp "$CSV" "$CSV.bak"
  grep -q "^$NAME\.${EXT[$PLAT]}\," "$CSV" || printf '%s,%s,%s\n' "$NAME.${EXT[$PLAT]}" "$NAME" "$CN" >> "$CSV"
fi

echo "== allfiles.lst"
LST="$CARD/cubegm/allfiles.lst"
[ -f "$LST.bak" ] || cp "$LST" "$LST.bak"
if ! grep -q "^$ROME|" "$LST"; then
  UPPER="$(echo "$NAME" | tr '[:lower:]' '[:upper:]')"
  ABBR="$(echo "$NAME" | tr -cd 'A-Za-z' | cut -c1-5 | tr '[:lower:]' '[:upper:]')"
  printf '%s|%s|%s|%s|%s\n' "$ROME" "$NAME" "$UPPER" "$CN" "$ABBR" >> "$LST"
fi

echo "== cover"
if [ -f "$COVER" ]; then
  cp -f "$COVER" "$CARD/$PLAT/images/$NAME.png"
else
  echo "   (no cover.png found - skipped)"
fi

sync
echo "done: $COREID -> $ROME (cover: $PLAT/images/$NAME.png)"
