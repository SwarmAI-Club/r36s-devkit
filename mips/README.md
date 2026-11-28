# Star Blaster - MIPS libretro game core for the OLD R36S

The old white-label R36S runs a closed frontend (`hcprojector`) on **MIPS32**
(Buildroot 2021.05). Its emulators are plain **libretro cores** loaded from
`cubegm/cores/`, registered in two text files on the SD card:

```
cubegm/cores/config.xml     <- core registry (name / file / extensions)
cubegm/cores/filelist.xml   <- ROM -> core mapping
```

That means you can ship your own game as a libretro core: no need to modify the
closed UI, no need to replace the OS.

## What's here

| File | Purpose |
|---|---|
| `starblaster.c` | the game (C, no libc, no FP, 320x240 XRGB8888) |
| `libretro.h` | official libretro API header |
| `Makefile` | builds a static-ish `libemu_starblaster.so` for mipsel |
| `frontend_test.c` | tiny frontend used to test the core under `qemu-mipsel` |
| `install-starblaster.sh` | installs the core + cover on a mounted SD card |
| `install-starblaster.ps1` | same thing for Windows (auto-detects the card) |

## Build

```bash
sudo apt install gcc-mipsel-linux-gnu qemu-user-static
make                 # -> libemu_starblaster.so (ELF32 MIPS, no NEEDED libs)
make test            # runs 900 frames under qemu, prints state
```

The core is compiled with `-nostdlib -ffreestanding -fvisibility=hidden` and
ships its own `memcpy`/`memset`, so it has **no shared-library dependencies** at
all — it cannot break on the old unit's ancient glibc.

## Install (SD card)

1. Power off the old handheld, take out the SD card, plug it into a PC.
2. Linux: `./install-starblaster.sh /mnt/card`
   Windows: right-click `install-starblaster.ps1` -> Run with PowerShell.
   (The script finds the card by looking for `cubegm\cores\config.xml`.)
3. It adds:
   - `cubegm/cores/libemu_starblaster.so`
   - a `<core>` block to `config.xml` (backup: `config.xml.bak`)
   - a `<file ... core="libemu_starblaster.so" />` line to `filelist.xml` (backup: `filelist.xml.bak`)
   - `MYG/mygame.myg` (dummy data file) + `MYG/images/mygame.png` (cover)
4. Put the card back and boot: the frontend shows a new **MYG** entry with the
   Star Blaster cover.

## Controls

| Button | Action |
|---|---|
| D-pad / stick left-right | move |
| D-pad down | duck (tighter) |
| B (bottom face button) | fire |
| START | restart after game over |

## Game rules

Shoot the falling enemies. Each hit scores 1 point. Enemies get faster as the
score rises. You have 3 lives; collisions cost one. High score is whatever you
manage in one run (save states work: `retro_serialize` dumps the whole game).

## Notes / limits

- The frontend passes the selected file path to `retro_load_game`; this core
  ignores the contents (`need_fullpath = 0`, any `.myg` file works).
- Video is 320x240 XRGB8888, audio 32 kHz stereo, 60 fps - the same values the
  stock cores report.
- Software rendering only (no GPU API on this device), which is plenty for 2D.
- If the frontend ever refuses to list the core, restore the `.bak` files.

## Writing your own

Copy `starblaster.c`, keep the `retro_*` exports, build with the same flags, and
rename the library to `libemu_<yourgame>.so`. Everything else is the same:
one `<core>` block + one `<file>` line.
