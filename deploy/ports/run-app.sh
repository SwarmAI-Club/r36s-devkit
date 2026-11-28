#!/bin/bash
# Runs one of the media apps fullscreen and returns to EmulationStation afterwards.
# usage: run-app.sh <photos|music|ebook>
APP="${1:?usage: run-app.sh <photos|music|ebook>}"
export LD_LIBRARY_PATH="/opt/love2d/lib:${LD_LIBRARY_PATH:-}"

restore() { systemctl start emulationstation.service; }
trap restore EXIT INT TERM

systemctl stop emulationstation.service
sleep 2
chvt 1 2>/dev/null
cd /opt/love2d || exit 1
./love "/roms/ports/apps/${APP}.love"
