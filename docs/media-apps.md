# Media apps (Photos / Music / Ebook)

Three small LÖVE apps built with this kit, installed as ArkOS **Ports** so they
appear next to your games.

| Port | Folder | Controls |
|---|---|---|
| **Photos** | `/roms/photos` (jpg/png/bmp/gif/webp) | ←/→ prev/next · ↑/↓ zoom (fit/1×/2×) · A slideshow · START exit |
| **Music** | `/roms/music` (mp3/ogg/wav/flac) | ↑/↓ or L1/R1 track · A play/pause · B stop · ←/→ seek 5s · START exit |
| **Ebook** | `/roms/ebooks` (.txt/.md/.srt, UTF-8) | ↑/↓ select · A open · ←/→ page · ↑/↓ line · B back to list · START exit |

All three return to EmulationStation automatically when they exit.

## Install

```bash
R36S_HOST=ark@192.168.1.121 deploy/install-media-apps.sh
```

This builds the three `.love` files, copies them to `/roms/ports/apps/`, installs
the port launchers (`/roms/ports/Photos.sh`, `Music.sh`, `Ebook.sh`), the shared
runner (`run-app.sh`) and the icons, then you just restart EmulationStation:

**EmulationStation → Ports → Photos / Music / Ebook**

## How they work

Each port script runs `run-app.sh <app>`, which:

1. stops EmulationStation (frees the display), 
2. runs `love /roms/ports/apps/<app>.love`,
3. restarts EmulationStation when the app exits (even on crash, via `trap`).

The launcher uses `systemd-run` so the app lives in its own cgroup and is not
killed when EmulationStation stops.

## Notes

- Files are read directly from `/roms/...` with `io.open` and wrapped in
  `love.filesystem.newFileData`, so no copying into the `.love` is needed.
- Ebook wraps text to 40 columns × 26 lines (8 px font on a 320×240 canvas).
  It is a plain-text reader — no EPUB/PDF.
- Music decodes with LÖVE's built-in decoders (mp3/ogg/wav/flac).
