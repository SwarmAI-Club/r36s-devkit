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

echo "-- 5. Controller Test port"
mkdir -p /roms/ports/apps /roms/ports/images
[ -f "$B/ctest.love" ] && install -m 755 "$B/ctest.love" /roms/ports/apps/ctest.love && echo ctest.love OK
[ -f "$B/CTest.sh" ] && install -m 755 "$B/CTest.sh" /roms/ports/CTest.sh && echo CTest.sh OK
[ -f "$B/CTest.png" ] && cp -f "$B/CTest.png" /roms/ports/images/CTest.png && echo icon OK

echo "-- 6. syntax checks"
bash -n /usr/local/bin/love.sh && echo "love.sh syntax OK"
bash -n /usr/local/bin/mediaplayer.sh && echo "mediaplayer.sh syntax OK"
ls -l /usr/local/bin/love.sh.orig /usr/local/bin/mediaplayer.sh.orig 2>/dev/null

echo "-- 7. restart EmulationStation (detached)"
systemd-run --unit=offline-es-restart --collect --on-active=2 /bin/systemctl restart emulationstation.service
echo "===== offline install done ====="
