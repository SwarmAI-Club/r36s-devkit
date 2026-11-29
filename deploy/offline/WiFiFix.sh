#!/bin/bash
# WiFi Fix / diagnostic - run from ES -> Ports -> WiFiFix.
# Reloads the RTL8188EU driver, brings the radio up, tries every saved
# connection, and writes everything to /roms/wifi-fix.log (readable on a PC).
if [ "$(id -u)" -ne 0 ]; then exec sudo -- "$0" "$@"; fi
LOG=/roms/wifi-fix.log
: > "$LOG"
exec >>"$LOG" 2>&1
echo "===== wifi fix $(date) ====="

echo "-- usb (8188eu) --"
for d in /sys/bus/usb/devices/*/; do
  [ -f "$d/idVendor" ] || continue
  v=$(cat "$d/idVendor"); p=$(cat "$d/idProduct")
  case "$v:$p" in 0bda:8179|0bda:0179|0bda:818b|0bda:a811|0bda:8176|0bda:8178) echo "found $v:$p at $d";; esac
done

echo "-- modules before --"; lsmod | grep -iE "8188|rtl8|cfg80211" || echo none
echo "-- modprobe --"; modprobe 8188eu 2>&1; modprobe r8188eu 2>&1; modprobe 8189es 2>&1
sleep 2
echo "-- modules after --"; lsmod | grep -iE "8188|rtl8|cfg80211" || echo none

echo "-- radio --"; nmcli radio all 2>&1
nmcli radio wifi on 2>&1
echo "-- devices --"; nmcli device status 2>&1
echo "-- connections --"; nmcli -f NAME,UUID,TYPE,DEVICE,AUTOCONNECT con show 2>&1

echo "-- retry saved connections --"
nmcli -t -f NAME con show 2>/dev/null | while IFS= read -r c; do
  [ -z "$c" ] && continue
  echo "> $c"
  timeout 15 nmcli con up "$c" 2>&1 | tail -2
done

echo "-- ip --"; ip -4 addr 2>&1 | grep -E "inet |^[0-9]+:"
echo "-- dmesg --"; dmesg 2>/dev/null | tail -25
echo "===== done ====="
sync
