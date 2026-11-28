#!/usr/bin/env bash
# Install the gamepad quit watcher and patch the Love2d launcher so that
# START+SELECT exits ANY .love game back to EmulationStation.
# usage: deploy/patch-love-exit.sh [user@host]
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HOST="${1:-${R36S_HOST:-ark@192.168.1.121}}"

scp "$ROOT/deploy/bin/r36s-gp-exit.py" "$HOST:/tmp/r36s-gp-exit.py"
ssh "$HOST" 'sudo cp /tmp/r36s-gp-exit.py /usr/local/bin/r36s-gp-exit.py
sudo chmod +x /usr/local/bin/r36s-gp-exit.py

LOVE=/usr/local/bin/love.sh
[ -f "$LOVE.orig" ] || sudo cp "$LOVE" "$LOVE.orig"

if grep -q "r36s-gp-exit" "$LOVE"; then
  echo "love.sh already patched"
  exit 0
fi

# wrap the foreground love call with a watcher
sudo python3 - "$LOVE" <<"PY"
import re, sys
p = sys.argv[1]
s = open(p).read()
pat = re.compile(r'^(\s*)\./love\s+"\$1"\s*$', re.M)
m = pat.search(s)
if not m:
    sys.exit("love call not found")
ind = m.group(1)
block = (
    f'{ind}./love "$1" &\n'
    f'{ind}LOVEPID=$!\n'
    f'{ind}python3 /usr/local/bin/r36s-gp-exit.py --pid "$LOVEPID" &\n'
    f'{ind}WATCHPID=$!\n'
    f'{ind}wait "$LOVEPID"\n'
    f'{ind}kill "$WATCHPID" 2>/dev/null\n'
)
s = s[:m.start()] + block + s[m.end():]
open(p, "w").write(s)
print("patched", p)
PY
sudo bash -n "$LOVE" && echo "syntax OK"
'
echo "done. START+SELECT now exits any Love2d game."
