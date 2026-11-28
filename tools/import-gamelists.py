"""Generate gamelist.xml (with cover images) for the R36S ROM folders.

Usage: ROMS_ROOT=/mnt/easyroms CSV_DIR=/tmp/oldcsv python3 tools/import-gamelists.py
"""
import csv, os, sys
from xml.sax.saxutils import escape

ROOT = os.environ.get("ROMS_ROOT", "/mnt/easyroms")
CSVD = os.environ.get("CSV_DIR", "/tmp/oldcsv")
MAP = [("FC","nes"),("SFC","snes"),("MD","megadrive"),("PS","psx"),("MAME","mame"),
       ("GBA","gba"),("GB","gb"),("GBC","gbc"),("GG","gamegear"),("SMS","mastersystem"),
       ("PCE","pcengine"),("WSC","wonderswancolor"),("NGPC","ngpc"),("ATARI","atari2600")]

def read_csv(path):
    d = {}
    if not os.path.exists(path):
        return d
    with open(path, newline="", encoding="utf-8-sig", errors="replace") as f:
        for row in csv.reader(f):
            if len(row) >= 2 and row[0]:
                d[row[0].strip().lower()] = (row[1].strip(), row[2].strip() if len(row) > 2 else "")
    return d

for old, new in MAP:
    d = os.path.join(ROOT, new)
    if not os.path.isdir(d):
        print("skip", new); continue
    names = read_csv(os.path.join(CSVD, old + ".csv"))
    imgdir = os.path.join(d, "images")
    imgs = {}
    if os.path.isdir(imgdir):
        for f in os.listdir(imgdir):
            imgs[os.path.splitext(f)[0].lower()] = f
    roms = [f for f in os.listdir(d) if os.path.isfile(os.path.join(d, f))
            and not f.lower().endswith((".xml", ".csv", ".txt", ".png", ".jpg"))]
    roms.sort(key=lambda s: s.lower())
    withimg = 0
    out = ['<?xml version="1.0"?>', "<gameList>"]
    for f in roms:
        base = os.path.splitext(f)[0]
        title, chtitle = names.get(f.lower(), ("", ""))
        disp = title or base
        img = imgs.get(base.lower())
        out.append("  <game>")
        out.append("    <path>./%s</path>" % escape(f))
        out.append("    <name>%s</name>" % escape(disp))
        if img:
            withimg += 1
            out.append("    <image>./images/%s</image>" % escape(img))
            out.append("    <thumbnail>./images/%s</thumbnail>" % escape(img))
        if False and chtitle:
            out.append("    <desc>%s</desc>" % escape(chtitle))
        out.append("  </game>")
    out.append("</gameList>")
    with open(os.path.join(d, "gamelist.xml"), "w", encoding="utf-8") as fh:
        fh.write("\n".join(out) + "\n")
    print("%-16s roms=%-5d with_image=%-5d (%d%%)" % (new, len(roms), withimg,
          (100 * withimg // len(roms)) if roms else 0))
