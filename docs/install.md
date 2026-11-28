# Installing games on the R36S

## What you need

- An R36S running **ArkOS** (or a compatible ArkOS fork). ArkOS ships LÖVE 11.4
  at `/opt/love2d/love` and the EmulationStation system **Love2d** is already
  configured to run `/roms/love2d/*.love`.
- A way to write to the SD card: card reader, or WiFi + `scp`.

## Where games live

```
/roms/love2d/           <- put your .love files here
    snake.love
    mygame.love
    mari0.love
```

EmulationStation scans this folder at startup and lists every `.love` file under
the **Love2d** system. After adding files, refresh the list by restarting
EmulationStation (START → Quit → it relaunches) or simply reboot.

## Copying a game

### Option A – SD card

1. Power off the R36S (hold power, or START → Quit → Shutdown).
2. Put the SD card in a PC.
3. Copy `mygame.love` into the `love2d` folder of the **EASYROMS** partition.
4. Eject, put the card back, boot.

### Option B – WiFi (no card swapping)

1. On the R36S, connect to WiFi (START → Network Settings, or the WiFi menu).
2. Find its IP (shown in the network menu, or on your router).
3. From your PC:
   ```bash
   scp mygame.love ark@<R36S-IP>:/roms/love2d/
   ```
   or with this repo:
   ```bash
   R36S_HOST=ark@192.168.1.121 tools/deploy.sh mygame.love
   ```
4. Restart EmulationStation so it rescans.

> Default password for the `ark` user on ArkOS is `ark` (change it if your
> build differs). SSH must be enabled in the ArkOS options menu.

## Running

**EmulationStation → Love2d → <your game>**

LÖVE starts in fullscreen on the device. Exit a game with the in-game
quit (usually START+SELECT) if the game implements it, or press the
reset/power button.

## Troubleshooting

| Symptom | Cause / fix |
|---|---|
| Game does not appear in the list | Wrong folder (must be `/roms/love2d`), wrong extension (`.love`, lowercase), or ES not restarted. |
| Black screen, then back to menu | Lua error on load. Run `tools/smoketest.lua <game-dir>` on a PC to catch it. |
| Game is tiny in the corner | Call `rg.init()` (it scales 320×240 to the full screen). |
| No sound | Check the volume wheel / system volume; SFX are generated at 22 kHz mono. |
| Controls do nothing | Call `rg.update()` at the very end of `love.update`, and read buttons with `rg.btn`/`rg.pressed`. |
| Stutter | Avoid per-frame `love.graphics.newImage`/`newCanvas`; create assets in `love.load`. |

## Uninstalling

Delete the `.love` file from `/roms/love2d/`.
