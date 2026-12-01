#!/bin/bash
# WiFi Enable (headless equivalent of Wifi-Toggle -> "2. Enable Wi-Fi")
# Removes the toggle blacklist and re-binds the dwc2 USB controller so the
# internal RTL8188FU module re-enumerates. Logs to /roms/wifi-enable.log
if [ "$(id -u)" -ne 0 ]; then exec sudo -- "$0" "$@"; fi
LOG=/roms/wifi-enable.log
: > "$LOG"
exec >>"$LOG" 2>&1
echo "===== wifi enable $(date) ====="

echo "-- before --"
ls /sys/bus/usb/devices/ 2>/dev/null | tr '\n' ' '; echo
lsmod | grep -iE "8188|dwc2" || true

echo "-- clear toggle blacklist --"
if [ -f /etc/modprobe.d/blacklist.conf ]; then
  cp -f /etc/modprobe.d/blacklist.conf /etc/modprobe.d/blacklist.conf.wifitoggle.bak 2>/dev/null || true
  sed -i '/# WIFI-TOGGLE START/,/# WIFI-TOGGLE END/d' /etc/modprobe.d/blacklist.conf 2>/dev/null || true
  for m in 8188fu 8188eu r8188eu; do
    sed -i "/^blacklist[[:space:]]\+$m\b/d" /etc/modprobe.d/blacklist.conf 2>/dev/null || true
  done
  echo "blacklist cleaned:"; grep -c . /etc/modprobe.d/blacklist.conf || true
fi

echo "-- rfkill / radio --"
rfkill unblock wifi 2>/dev/null || true
nmcli radio wifi on 2>/dev/null || true

echo "-- old USB enumeration scheme (as the toggle does) --"
[ -w /sys/module/usbcore/parameters/old_scheme_first ] && echo 1 > /sys/module/usbcore/parameters/old_scheme_first

echo "-- rebind dwc2 (this re-enumerates the internal hub) --"
if grep -q "^dwc2 " /proc/modules; then
  modprobe -r dwc2 2>/dev/null || true
  sleep 2
  modprobe dwc2 2>/dev/null || true
else
  if [ -e /sys/bus/platform/devices/ff300000.usb ] && [ -e /sys/bus/platform/drivers/dwc2/unbind ]; then
    echo ff300000.usb > /sys/bus/platform/drivers/dwc2/unbind 2>/dev/null || true
    sleep 2
    echo ff300000.usb > /sys/bus/platform/drivers/dwc2/bind 2>/dev/null || true
  fi
fi
udevadm settle 2>/dev/null || true
sleep 3

echo "-- modprobe wifi drivers --"
for m in 8188fu 8188eu r8188eu; do modprobe "$m" 2>&1 && echo "modprobe $m OK" || true; done
sleep 3

echo "-- after --"
echo "usb devices:"; for d in /sys/bus/usb/devices/*/; do [ -f "$d/idVendor" ] && echo "  $(basename $d) $(cat $d/idVendor):$(cat $d/idProduct) $(cat $d/product 2>/dev/null)"; done
echo "net:"; ip -4 addr 2>/dev/null | grep -E "inet |^[0-9]+:" 
echo "nmcli:"; nmcli device status 2>/dev/null

echo "-- try saved wifi --"
nmcli -t -f NAME,TYPE con show 2>/dev/null | grep ':wifi$' | cut -d: -f1 | while IFS= read -r c; do
  [ -z "$c" ] && continue
  echo "> $c"; timeout 20 nmcli con up "$c" 2>&1 | tail -1
done
echo "-- dmesg --"; dmesg 2>/dev/null | grep -iE "usb|8188|dwc|hub" | tail -25
echo "===== done ====="
sync
