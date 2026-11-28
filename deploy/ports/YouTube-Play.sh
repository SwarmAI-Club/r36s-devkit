#!/bin/bash
# Downloads each URL in youtube-list.txt and plays it, with START+SELECT to quit.
LOG=/roms/ports/youtube.log
exec >>"$LOG" 2>&1
echo "===== $(date) start ====="
LIST=/roms/ports/youtube-list.txt
YTDLP=/roms/tools/yt-dlp
TMP=/roms/.yt-tmp
mkdir -p "$TMP"
[ -s "$LIST" ] || printf "%s\n" "https://www.youtube.com/watch?v=aqz-KE-bpKQ" > "$LIST"

restore() { systemctl start emulationstation.service; }
trap restore EXIT INT TERM
systemctl stop emulationstation.service
sleep 2
chvt 1 2>/dev/null

while IFS= read -r url; do
  [ -z "$url" ] && continue
  case "$url" in \#*) continue;; esac
  rm -f "$TMP/cur.mp4" /tmp/yt-quit
  echo "=== $url ==="
  "$YTDLP" -q --no-warnings --no-part \
    -f "bv[height<=480][vcodec^=avc1]+ba[acodec^=mp4a]/b[height<=480]" \
    --merge-output-format mp4 -o "$TMP/cur.mp4" "$url"
  [ -s "$TMP/cur.mp4" ] || { echo DL_FAIL; continue; }

  /usr/bin/mpv --fullscreen --geometry=640x480 --hwdec=auto --vo=drm \
      --audio-buffer=0.6 --really-quiet --msg-level=all=warn \
      --input-ipc-server=/tmp/mpvsocket "$TMP/cur.mp4" &
  MPV=$!
  python3 /usr/local/bin/r36s-gp-exit.py --pid "$MPV" --flag /tmp/yt-quit &
  WATCH=$!
  wait "$MPV"
  kill "$WATCH" 2>/dev/null
  if [ -f /tmp/yt-quit ]; then echo "user quit"; break; fi
done < "$LIST"

rm -f "$TMP/cur.mp4"
echo "===== $(date) end ====="
