#!/usr/bin/env python3
"""r36s-gp-exit - quit a fullscreen player when START+SELECT are pressed.

ArkOS runs mpv (Movies, YouTube ports) without any gamepad handling, which
leaves you stuck in a video. This tiny watcher reads the R36S gamepad directly
from /dev/input and terminates the target process on START+SELECT.

Usage:
  r36s-gp-exit.py --pid <pid>           # kill that pid on START+SELECT
  r36s-gp-exit.py --name mpv            # pkill -f mpv on START+SELECT
  r36s-gp-exit.py --dev /dev/input/event2 --pid 123

No third-party modules: only struct/select/os/signal.
"""
import argparse
import glob
import os
import select
import signal
import struct
import subprocess
import sys
import time

BTN_SELECT = 0x13A   # 314
BTN_START = 0x13B    # 315
BTN_MODE = 0x13C     # 316
BTN_THUMBL = 0x13D   # 317
# Some pads report START/SELECT as THUMBL/MODE; accept any two of these.
TRACKED = {BTN_SELECT, BTN_START, BTN_MODE, BTN_THUMBL}
EV_KEY = 0x01

# struct input_event: struct timeval (2 longs) + __u16 type + __u16 code + __s32 value
EVENT_FMT = "llHHi"
EVENT_SIZE = struct.calcsize(EVENT_FMT)


def find_device():
    patterns = [
        "/dev/input/by-path/platform-odroidgo3-joypad-event-joystick",
        "/dev/input/by-path/*joypad-event-joystick",
        "/dev/input/by-path/*gamepad-event-joystick",
    ]
    for pat in patterns:
        hits = glob.glob(pat)
        if hits:
            return hits[0]
    # fall back: any event device whose name contains Gamepad
    for path in sorted(glob.glob("/dev/input/event*")):
        try:
            with open("/sys/class/input/%s/device/name" % os.path.basename(path)) as f:
                if "gamepad" in f.read().lower():
                    return path
        except OSError:
            pass
    return None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--pid", type=int)
    ap.add_argument("--name")
    ap.add_argument("--dev")
    ap.add_argument("--hold", type=float, default=0.0,
                    help="seconds the combo must be held (default 0)")
    ap.add_argument("--flag", help="touch this file when the combo fires")
    ap.add_argument("--exec", dest="exec_cmd",
                    help="shell command to run when the combo fires")
    ap.add_argument("--debug-log",
                    help="log every key event (type,code,value) to this file")
    args = ap.parse_args()

    if not args.pid and not args.name and not args.exec_cmd and not args.debug_log:
        ap.error("need --pid or --name")

    dev = args.dev or find_device()
    if not dev:
        print("r36s-gp-exit: no gamepad found", file=sys.stderr)
        return 1

    try:
        fd = os.open(dev, os.O_RDONLY | os.O_NONBLOCK)
    except OSError as e:
        print("r36s-gp-exit: cannot open %s: %s" % (dev, e), file=sys.stderr)
        return 1

    held = {}
    combo_since = None
    dbg = None
    if args.debug_log:
        dbg = open(args.debug_log, "a")
        dbg.write("=== r36s-gp-exit debug %s ===\n" % dev)
        dbg.flush()

    while True:
        # exit if the target died (only when watching a specific pid)
        if args.pid:
            try:
                os.kill(args.pid, 0)
            except OSError:
                return 0

        r, _, _ = select.select([fd], [], [], 1.0)
        if not r:
            continue
        try:
            data = os.read(fd, EVENT_SIZE * 32)
        except OSError:
            continue
        for off in range(0, len(data) - EVENT_SIZE + 1, EVENT_SIZE):
            _, _, etype, code, value = struct.unpack(EVENT_FMT, data[off:off + EVENT_SIZE])
            if etype != EV_KEY:
                continue
            if dbg:
                dbg.write("KEY code=%d value=%d\n" % (code, value))
                dbg.flush()
            if code not in TRACKED:
                continue
            held[code] = value
            nheld = sum(1 for c in TRACKED if held.get(c))
            active = nheld >= 2
            if not active:
                combo_since = None
                continue
            if combo_since is None:
                combo_since = time.time()
            if time.time() - combo_since < args.hold:
                continue
            # fire
            if args.exec_cmd:
                subprocess.call(["/bin/sh", "-c", args.exec_cmd])
            if args.flag:
                try:
                    open(args.flag, "w").close()
                except OSError:
                    pass
            if args.pid:
                try:
                    os.kill(args.pid, signal.SIGTERM)
                except OSError:
                    pass
            else:
                subprocess.call(["pkill", "-f", args.name])
            return 0


if __name__ == "__main__":
    sys.exit(main())
