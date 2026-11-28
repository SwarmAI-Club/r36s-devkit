#!/bin/bash
# ArkOS port entry: Ebook (/roms/ebooks)
if [ "$(id -u)" -ne 0 ]; then exec sudo -- "$0" "$@"; fi
exec systemd-run --unit=ebook-port --collect --quiet /roms/ports/apps/run-app.sh ebook
