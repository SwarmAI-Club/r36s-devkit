#!/usr/bin/env bash
# Patch ArkOS' movie player (mediaplayer.sh) so START+SELECT stops the video
# and returns to EmulationStation.
# usage: deploy/patch-video-exit.sh [user@host]
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HOST="${1:-${R36S_HOST:-ark@192.168.1.121}}"

scp "$ROOT/deploy/bin/r36s-gp-exit.py" "$HOST:/tmp/r36s-gp-exit.py"
ssh "$HOST" 'sudo cp /tmp/r36s-gp-exit.py /usr/local/bin/r36s-gp-exit.py
sudo chmod +x /usr/local/bin/r36s-gp-exit.py

MP=/usr/local/bin/mediaplayer.sh
[ -f "$MP.orig" ] || sudo cp "$MP" "$MP.orig"

if grep -q "r36s-gp-exit" "$MP"; then
  echo "mediaplayer.sh already patched"
  exit 0
fi

sudo python3 - "$MP" <<"PY"
import sys
p = sys.argv[1]
s = open(p).read()
# start the watcher right after the mpv service starts
s = s.replace(
    "sudo systemctl start mpv\n",
    "sudo systemctl start mpv\npython3 /usr/local/bin/r36s-gp-exit.py --name mpv &\n", 1)
# stop the watcher after mpv returns
s = s.replace(
    "sudo systemctl stop mpv\n",
    "pkill -f r36s-gp-exit.py 2>/dev/null\nsudo systemctl stop mpv\n", 1)
open(p, "w").write(s)
print("patched", p)
PY
sudo bash -n "$MP" && echo "syntax OK"
'
echo "done. START+SELECT now stops Movies playback."
