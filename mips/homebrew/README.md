# R36S Homebrew Kit (old MIPS handheld / "cubegm" firmware)

Write your own games in C and run them on the old white-label R36S.
The firmware's menu (`rkgame`) loads emulator cores from `cubegm/cores/` using
the **standard libretro API** — so a game is just another core.

```
your game.c ──(mipsel gcc)──► libemu_mygame.so
        └── install-game.sh ──► SD card (core + list entries + cover)
                                      │
                          boot → FC list → My Game
```

## Requirements

```bash
sudo apt install gcc-mipsel-linux-gnu     # cross compiler
sudo apt install qemu-user-static         # optional, for headless tests
```

## Quick start

```bash
# 1. scaffold a project
./new-game.sh ~/mygame starfall

# 2. write your game in game.c (update() / draw() / audio())

# 3. build
cd ~/mygame && make               # -> libemu_starfall.so

# 4. install on the card (card mounted, e.g. /media/card)
/path/to/install-game.sh /media/card libemu_starfall.so "Star Fall" "星隕" FC cover.png
```

`install-game.sh` updates everything the stock firmware expects:

| File | Change |
|---|---|
| `cubegm/cores/libemu_starfall.so` | the core |
| `cubegm/cores/config.xml` | `<core>` registration + extensions |
| `cubegm/cores/filelist.xml` | `FC/Star Fall.nes` → your core |
| `FC/Star Fall.nes` | 4-byte placeholder ROM (content ignored) |
| `FC/filelist.csv` | `Star Fall.nes,Star Fall,星隕` |
| `cubegm/allfiles.lst` | master index line |
| `FC/images/Star Fall.png` | cover (PNG 320×240) |

All modified files get a `.bak` copy the first time.

## Core specs

| Item | Value |
|---|---|
| Video | **320×240**, `RETRO_PIXEL_FORMAT_XRGB8888`, 60 fps (frontend scales to 640×480) |
| Audio | 32000 Hz stereo, `retro_audio_sample_batch()` |
| Input | `retro_input_state(0, RETRO_DEVICE_JOYPAD, 0, RETRO_DEVICE_ID_JOYPAD_*)` |
| Build | `-nostdlib -ffreestanding -fPIC -shared -march=mips32 -mabi=32` |
| Output | ELF32 MIPS, **no shared-lib dependencies** (ships its own memcpy/memset) |

Button ids: `UP DOWN LEFT RIGHT A B X Y START SELECT L R` (RETRO_DEVICE_ID_JOYPAD_*).
On the R36S, `A/B/X/Y` map to the physical buttons via the firmware.

## Covers

- PNG, exactly **320×240** (bigger images can show the wrong cover — per the wiki).
- Name must match the ROM basename: `FC/Star Fall.nes` → `FC/images/Star Fall.png`.

## BIOS / special cases

- **PS1** games need `SCPH1001.BIN` (or `SCPH5502.BIN`) in **`cubegm/lib/`**.
- The platform list is **hardcoded** in `rkgame`; you cannot add a new platform,
  so put homebrew in an existing one (`FC` works fine) and/or in `/roms` (the
  firmware lists that folder as **DOWNLOAD**).
- `/roms` entries get the icon of their extension (`.nes` → FC cartridge).
- Platform backgrounds are editable: `cubegm/UI_Res.cpd` is a **ZIP** containing
  `FC.raw`, `DOWNLOAD.raw`, `FAVORITE.raw`, … (640×480 BGRA).

## Testing without the handheld

`template/` contains a minimal core. Build it and (optionally) run the frontend
test from the parent folder under qemu:

```bash
cd ../ && make test        # runs the Star Blaster core 900 frames
```

## Reference

- API: <https://docs.libretro.com/development/cores/developing-cores/>
- Firmware notes: <https://github.com/LiamJ74/R36S-V2.6_Wiki>
