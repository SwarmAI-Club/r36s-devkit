#!/bin/bash
# Gamepad debug - logs every evdev key code for 20s to /roms/gp-keys.log
if [ "$(id -u)" -ne 0 ]; then exec sudo -- "$0" "$@"; fi
LOG=/roms/gp-keys.log
: > "$LOG"
python3 /usr/local/bin/r36s-gp-exit.py --debug-log "$LOG" &
PID=$!
sleep 20
kill "$PID" 2>/dev/null
echo "=== end ===" >> "$LOG"
sync
