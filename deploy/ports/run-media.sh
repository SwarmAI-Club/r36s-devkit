#!/bin/bash
# Play a video/URL with mpv fullscreen, with START+SELECT to quit.
# usage: run-media.sh <file-or-url> [extra mpv args...]
set -u
export LD_LIBRARY_PATH="/opt/love2d/lib:${LD_LIBRARY_PATH:-}"
restore() { systemctl start emulationstation.service; }
trap restore EXIT INT TERM

systemctl stop emulationstation.service
sleep 2
chvt 1 2>/dev/null

chmod 666 /dev/uinput 2>/dev/null
sudo /usr/bin/mpv --fullscreen --hwdec=auto --vo=drm --no-input-default-bindings \
     --really-quiet --geometry=640x480 "$@" &
MPV=$!
python3 /usr/local/bin/r36s-gp-exit.py --pid "$MPV" &
WATCH=$!
wait "$MPV"
kill "$WATCH" 2>/dev/null
