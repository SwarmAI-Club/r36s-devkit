#!/usr/bin/env bash
# Install the Star Blaster libretro core on the OLD (MIPS) R36S SD card.
# usage: ./install-starblaster.sh /mnt/card      (mount point or any dir that contains cubegm/cores)
set -euo pipefail
ROOT="${1:?usage: install-starblaster.sh <card-root>}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CORES="$ROOT/cubegm/cores"
CONF="$CORES/config.xml"
LIST="$CORES/filelist.xml"

[ -f "$CONF" ] || { echo "not a MIPS R36S card: $CONF missing"; exit 1; }

cp -f "$HERE/libemu_starblaster.so" "$CORES/libemu_starblaster.so"

mkdir -p "$ROOT/MYG/images"
printf 'SB01' > "$ROOT/MYG/mygame.myg"
[ -f "$HERE/cover.png" ] && cp -f "$HERE/cover.png" "$ROOT/MYG/images/mygame.png"

[ -f "$CONF.bak" ] || cp "$CONF" "$CONF.bak"
[ -f "$LIST.bak" ] || cp "$LIST" "$LIST.bak"

NL=$'\n'
if grep -q $'\r' "$CONF" 2>/dev/null; then NL=$'\r\n'; fi
if ! grep -q "libemu_starblaster" "$CONF"; then
  printf '%s' "${NL}<core>${NL}<emucore name=\"libemu_starblaster\" file=\"libemu_starblaster.so\" />${NL}<supported_extensions>MYG</supported_extensions>${NL}</core>${NL}" >> "$CONF"
  echo "config.xml updated"
else
  echo "config.xml already has starblaster"
fi

if ! grep -q "MYG/mygame.myg" "$LIST"; then
  printf '<file name="MYG/mygame.myg" core="libemu_starblaster.so" />\n' >> "$LIST"
  echo "filelist.xml updated"
else
  echo "filelist.xml already has mygame"
fi

sync
echo "installed. Put the card back and open the MYG entry on the old handheld."
