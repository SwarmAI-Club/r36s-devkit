#!/bin/bash
# ArkOS port entry: Controller Test (shows raw gamepad input)
if [ "$(id -u)" -ne 0 ]; then exec sudo -- "$0" "$@"; fi
exec systemd-run --unit=ctest-port --collect --quiet /roms/ports/apps/run-app.sh ctest
