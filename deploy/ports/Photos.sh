#!/bin/bash
# ArkOS port entry: Photos (/roms/photos)
if [ "$(id -u)" -ne 0 ]; then exec sudo -- "$0" "$@"; fi
exec systemd-run --unit=photos-port --collect --quiet /roms/ports/apps/run-app.sh photos
