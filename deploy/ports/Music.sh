#!/bin/bash
# ArkOS port entry: Music (/roms/music)
if [ "$(id -u)" -ne 0 ]; then exec sudo -- "$0" "$@"; fi
exec systemd-run --unit=music-port --collect --quiet /roms/ports/apps/run-app.sh music
