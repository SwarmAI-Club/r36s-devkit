#!/bin/bash
# ArkOS port entry: YouTube (yt-dlp + mpv, playlist in /roms/ports/youtube-list.txt)
if [ "$(id -u)" -ne 0 ]; then exec sudo -- "$0" "$@"; fi
exec systemd-run --unit=youtube-port --collect --quiet /roms/tools/YouTube-Play.sh
