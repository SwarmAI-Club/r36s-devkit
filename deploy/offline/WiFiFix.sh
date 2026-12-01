#!/bin/bash
# WiFi Fix / diagnostic - run from ES -> Ports -> WiFiFix.
# Writes everything to /roms/wifi-fix.log (readable on a PC).
if [ "$(id -u)" -ne 0 ]; then exec sudo -- "$0" "$@"; fi
LOG=/roms/wifi-fix.log
: > "$LOG"
exec >>"$LOG" 2>&1
echo "===== wifi fix $(date) ====="

echo "-- ALL usb devices (bus-port vendor:product name) --"
for d in /sys/bus/usb/devices/*/; do
  [ -f "$d/idVendor" ] || continue
  echo "$(basename "$d")  $(cat "$d/idVendor"):$(cat "$d/idProduct")  $(cat "$d/product" 2>/dev/null)"
done

echo "-- modules before --"; lsmod | grep -iE "8188|8723|8821|rtl" || echo none
echo "-- modprobe (8188fu is the R36S module) --"
for m in 8188fu 8188eu r8188eu 8723ds 8821cu 8812au; do
  modprobe "$m" 2>&1 && echo "modprobe $m OK" || true
done
sleep 3
echo "-- modules after --"; lsmod | grep -iE "8188|8723|8821|rtl" || echo none

echo "-- ALL usb devices after modprobe --"
for d in /sys/bus/usb/devices/*/; do
  [ -f "$d/idVendor" ] || continue
  echo "$(basename "$d")  $(cat "$d/idVendor"):$(cat "$d/idProduct")  $(cat "$d/product" 2>/dev/null)"
done

echo "-- regulators (wifi power) --"
for r in /sys/class/regulator/*/; do
  [ -f "$r/name" ] || continue
  n=$(cat "$r/name")
  case "$n" in *wifi*|*vcc*|*usb*) echo "$(basename $r) $n state=$(cat $r/state 2>/dev/null)";; esac
done

echo "-- gpio / wifi module bits --"
dmesg 2>/dev/null | grep -iE "wifi|vcc" | tail -10

echo "-- wifi-toggle persistent state --"
echo "blacklist WIFI-TOGGLE:"; grep -n "WIFI-TOGGLE" /etc/modprobe.d/blacklist.conf 2>/dev/null || echo "  none"
echo "disabled modules list:"; cat /etc/wifi_disabled_modules.list 2>/dev/null || echo "  none"
echo "wifi-usb-old-scheme.service:"; ls -l /etc/systemd/system/wifi-usb-old-scheme.service 2>/dev/null || echo "  none"
systemctl is-enabled wifi-usb-old-scheme.service 2>/dev/null || true
echo "dwc2 driver bind:"; ls -d /sys/bus/platform/drivers/dwc2/ff300000.usb 2>/dev/null || echo "  not bound"
echo "usbcore.old_scheme_first:"; cat /sys/module/usbcore/parameters/old_scheme_first 2>/dev/null

echo "-- rfkill --"; rfkill list 2>&1; rfkill unblock all 2>&1

echo "-- powersave off --"
mkdir -p /etc/NetworkManager/conf.d
printf '[connection]\nwifi.powersave = 2\n' > /etc/NetworkManager/conf.d/99-r36s-nopowersave.conf
systemctl restart NetworkManager
sleep 4

echo "-- radio --"; nmcli radio all 2>&1; nmcli radio wifi on 2>&1
echo "-- devices --"; nmcli device status 2>&1
echo "-- connections --"; nmcli -f NAME,TYPE,DEVICE,AUTOCONNECT con show 2>&1

echo "-- retry saved wifi connections --"
nmcli -t -f NAME,TYPE con show 2>/dev/null | grep ':wifi$' | cut -d: -f1 | while IFS= read -r c; do
  [ -z "$c" ] && continue
  echo "> $c"
  timeout 20 nmcli con up "$c" 2>&1 | tail -2
done

echo "-- ip --"; ip -4 addr 2>&1 | grep -E "inet |^[0-9]+:"
echo "-- dmesg (usb/wifi/hub, last 50) --"; dmesg 2>/dev/null | grep -iE "usb|8188|wlan|dwc|hub|phy" | tail -50
echo "===== done ====="
sync
