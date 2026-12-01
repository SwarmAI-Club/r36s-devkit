#!/bin/bash
# Offline installer - run from ES -> Ports -> OfflineInstall (no network needed)
# Payload lives in /roms/ports/offline/
if [ "$(id -u)" -ne 0 ]; then exec sudo -- "$0" "$@"; fi
B=/roms/ports/offline
LOG=/roms/offline-install.log
: > "$LOG"
exec >>"$LOG" 2>&1
echo "===== offline install $(date) ====="

echo "-- 1. gamepad quit watcher"
if [ -f "$B/r36s-gp-exit.py" ]; then
  cp -f "$B/r36s-gp-exit.py" /usr/local/bin/r36s-gp-exit.py
  chmod +x /usr/local/bin/r36s-gp-exit.py
  echo OK
else
  echo "MISSING r36s-gp-exit.py"
fi

echo "-- 2. patch love.sh (START+SELECT exits any Love2d game)"
python3 - <<'PY'
import os, re, shutil
p = '/usr/local/bin/love.sh'
s = open(p).read()
if 'r36s-gp-exit' in s:
    print('already patched'); raise SystemExit
if not os.path.exists(p + '.orig'):
    shutil.copy(p, p + '.orig')
m = re.search(r'^(\s*)\./love\s+"\$1"\s*$', s, re.M)
if not m:
    print('love call not found'); raise SystemExit(1)
i = m.group(1)
block = (f'{i}./love "$1" &\n'
         f'{i}LOVEPID=$!\n'
         f'{i}python3 /usr/local/bin/r36s-gp-exit.py --pid "$LOVEPID" &\n'
         f'{i}WATCHPID=$!\n'
         f'{i}wait "$LOVEPID"\n'
         f'{i}kill "$WATCHPID" 2>/dev/null\n')
open(p, 'w').write(s[:m.start()] + block + s[m.end():])
print('patched')
PY

echo "-- 2b. mpv smoothness flags (software decode tuning)"
python3 - <<'PY2'
p='/usr/local/bin/mediaplayer.sh'
s=open(p).read()
if '--framedrop' not in s:
    s=s.replace('--hwdec=auto', '--hwdec=no --vd-lavc-threads=4 --framedrop=decoder+vo --scale=bilinear --dither=no --deband=no --cache=yes --cache-secs=60')
    open(p,'w').write(s)
    print('mpv flags added')
else:
    print('mpv flags already set')
PY2

echo "-- 3. patch mediaplayer.sh (START+SELECT stops Movies)"
python3 - <<'PY'
import os, shutil
p = '/usr/local/bin/mediaplayer.sh'
s = open(p).read()
if 'r36s-gp-exit' in s:
    print('already patched'); raise SystemExit
if not os.path.exists(p + '.orig'):
    shutil.copy(p, p + '.orig')
s = s.replace('sudo systemctl start mpv\n',
              'sudo systemctl start mpv\npython3 /usr/local/bin/r36s-gp-exit.py --name mpv &\n', 1)
s = s.replace('sudo systemctl stop mpv\n',
              'pkill -f r36s-gp-exit.py 2>/dev/null\nsudo systemctl stop mpv\n', 1)
open(p, 'w').write(s)
print('patched')
PY

echo "-- 4. YouTube port (with quit)"
[ -f "$B/YouTube.sh" ] && install -m 755 "$B/YouTube.sh" /roms/ports/YouTube.sh && echo YouTube.sh OK
[ -f "$B/YouTube-Play.sh" ] && install -m 755 "$B/YouTube-Play.sh" /roms/tools/YouTube-Play.sh && echo YouTube-Play.sh OK

echo "-- 4b. refresh media apps"
for a in photos music ebook ctest; do
  [ -f "$B/$a.love" ] && install -m 755 "$B/$a.love" "/roms/ports/apps/$a.love" && echo "$a.love OK"
done

echo "-- 5. Controller Test port"
mkdir -p /roms/ports/apps /roms/ports/images
[ -f "$B/ctest.love" ] && install -m 755 "$B/ctest.love" /roms/ports/apps/ctest.love && echo ctest.love OK
[ -f "$B/CTest.sh" ] && install -m 755 "$B/CTest.sh" /roms/ports/CTest.sh && echo CTest.sh OK
[ -f "$B/CTest.png" ] && cp -f "$B/CTest.png" /roms/ports/images/CTest.png && echo icon OK

echo "-- 6. syntax checks"
bash -n /usr/local/bin/love.sh && echo "love.sh syntax OK"
bash -n /usr/local/bin/mediaplayer.sh && echo "mediaplayer.sh syntax OK"
ls -l /usr/local/bin/love.sh.orig /usr/local/bin/mediaplayer.sh.orig 2>/dev/null

echo "-- 6a. WiFiFix port"
[ -f "$B/WiFiFix.sh" ] && install -m 755 "$B/WiFiFix.sh" /roms/ports/WiFiFix.sh && echo WiFiFix.sh OK

echo "-- 6a1. wifi enable port"
[ -f "$B/WiFiEnable.sh" ] && install -m 755 "$B/WiFiEnable.sh" /roms/ports/WiFiEnable.sh && echo WiFiEnable.sh OK

echo "-- 6a2. gamepad debug port"
[ -f "$B/GPDebug.sh" ] && install -m 755 "$B/GPDebug.sh" /roms/ports/GPDebug.sh && echo GPDebug.sh OK

echo "-- 6b. global exit hotkey service (covers retroarch / love / mpv)"
if [ -f "$B/r36s-hotkey.service" ]; then
  cp -f "$B/r36s-hotkey.service" /etc/systemd/system/r36s-hotkey.service
  chmod 644 /etc/systemd/system/r36s-hotkey.service
  systemctl daemon-reload
  systemctl enable r36s-hotkey.service >/dev/null 2>&1
  systemctl restart r36s-hotkey.service
  systemctl is-active r36s-hotkey.service && echo "hotkey service active"
else
  echo "MISSING r36s-hotkey.service"
fi

echo "-- 6b2. wifi: powersave off + module 8188fu"
mkdir -p /etc/NetworkManager/conf.d
printf '[connection]\nwifi.powersave = 2\n' > /etc/NetworkManager/conf.d/99-r36s-nopowersave.conf
for m in 8188fu 8188eu r8188eu; do modprobe $m 2>/dev/null && echo "modprobe $m ok"; done
rfkill unblock all 2>/dev/null
systemctl restart NetworkManager 2>/dev/null

echo "-- 6c. wifi self-heal service"
[ -f "$B/r36s-wifi-boot.sh" ] && install -m 755 "$B/r36s-wifi-boot.sh" /usr/local/bin/r36s-wifi-boot.sh
if [ -f "$B/r36s-wifi-fix.service" ]; then
  cp -f "$B/r36s-wifi-fix.service" /etc/systemd/system/r36s-wifi-fix.service
  chmod 644 /etc/systemd/system/r36s-wifi-fix.service
  systemctl daemon-reload
  systemctl enable r36s-wifi-fix.service >/dev/null 2>&1
  systemctl restart r36s-wifi-fix.service
  echo "wifi-fix service enabled"
fi

echo "-- 7. optional WiFi profile (roms/ports/offline/wifi.txt: line1=SSID, line2=password)"
if [ -f "$B/wifi.txt" ]; then
  SSID=$(grep -v '^[[:space:]]*#' "$B/wifi.txt" | sed -n '1p' | tr -d '\r')
  PSK=$(grep -v '^[[:space:]]*#' "$B/wifi.txt" | sed -n '2p' | tr -d '\r')
  if [ -n "$SSID" ] && [ -n "$PSK" ]; then
    F="/etc/NetworkManager/system-connections/offline-wifi.nmconnection"
    {
      echo "[connection]"
      echo "id=offline-wifi"
      echo "type=wifi"
      echo "autoconnect=true"
      echo
      echo "[wifi]"
      echo "mode=infrastructure"
      echo "ssid=$SSID"
      echo
      echo "[wifi-security]"
      echo "key-mgmt=wpa-psk"
      echo "psk=$PSK"
      echo
      echo "[ipv4]"
      echo "method=auto"
      echo "[ipv6]"
      echo "method=auto"
    } > "$F"
    chmod 600 "$F"
    nmcli con reload 2>/dev/null
    nmcli con up id offline-wifi 2>&1 | tail -2
    echo "wifi profile installed for SSID=$SSID"
  else
    echo "wifi.txt empty - skipped"
  fi
else
  echo "no wifi.txt - skipped"
fi

echo "-- 8. restart EmulationStation (detached)"
systemd-run --unit=offline-es-restart --collect --on-active=2 /bin/systemctl restart emulationstation.service
echo "===== offline install done ====="
