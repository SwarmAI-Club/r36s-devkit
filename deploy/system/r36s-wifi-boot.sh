#!/bin/sh
# Boot-time wifi self-heal (called by r36s-wifi-fix.service)
modprobe 8188fu 2>/dev/null
modprobe 8188eu 2>/dev/null
modprobe r8188eu 2>/dev/null
rfkill unblock all 2>/dev/null
sleep 4
nmcli radio wifi on >/dev/null 2>&1
sleep 3
for c in $(nmcli -t -f NAME,TYPE con show 2>/dev/null | grep ':wifi$' | cut -d: -f1); do
  nmcli con up "$c" >/dev/null 2>&1
done
exit 0
