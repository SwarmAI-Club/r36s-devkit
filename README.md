# R36S Retro Game Dev Kit

Make tiny retro games in **Lua** and play them on the **R36S** handheld.

The kit pins the console down to a friendly, retro-friendly target:

- **320×240 internal canvas**, nearest-neighbour scaled 2× to the 640×480 screen
- **16-colour palette** (PICO-8), **8×8 bitmap font** built in
- **Procedural chiptune SFX** – no audio assets needed
- **Gamepad-first input** (D-pad, analog stick, A/B/X/Y, START/SELECT, shoulders)
- **Tilemap + sprite-sheet + AABB collision** helpers
- **Display scaling** FIT / STRETCH / INTEGER, switchable at runtime with L1+R1
- One command builds a single **`.love`** file → drop it on the SD card → play

| Snake (example) | Template |
|---|---|
| ![Snake](assets/screenshot-snake.png) | ![Template](assets/screenshot-template.png) |

```
┌─────────────────────────────────────────┐
│  PC: write Lua  →  build .love  →  SD   │
│  R36S: EmulationStation → Love2d → play │
└─────────────────────────────────────────┘
```

## Quick start (PC)

1. Install [LÖVE 11.4](https://love2d.org/) (`love` on your PATH).
2. Get this repo:
   ```bash
   git clone https://github.com/SwarmAI-Club/r36s-devkit
   cd r36s-devkit
   ```
3. Run the template game:
   ```bash
   tools/run.sh template
   ```
4. Build a package:
   ```bash
   tools/build.sh template mygame.love
   ```

## Quick start (handheld)

1. Copy the `.love` file to the SD card at `/roms/love2d/`
   (or over WiFi: `tools/deploy.sh mygame.love`).
2. On the R36S: **EmulationStation → Love2d → your game**.

See [docs/install.md](docs/install.md) for the full walkthrough and
[docs/api.md](docs/api.md) for the SDK reference.

## Included apps (Ports)

Three ready-made media apps, installable on the handheld:

| Port | Folder | What |
|---|---|---|
| Photos | `/roms/photos` | full-screen image viewer with zoom + slideshow |
| Music | `/roms/music` | playlist player with seek and progress bar |
| Ebook | `/roms/ebooks` | plain-text reader with page turning |

```bash
R36S_HOST=ark@192.168.1.121 deploy/install-media-apps.sh
```

Then: **EmulationStation → Ports → Photos / Music / Ebook**.
See [docs/media-apps.md](docs/media-apps.md).

## Repository layout

```
sdk/rg.lua              the whole SDK (single file, ~450 lines)
assets/font8x8.png      8x8 bitmap font (public domain, dhepper/font8x8)
template/               minimal starter game
examples/snake/         small complete game using the SDK
examples/neonbreaker/   larger standalone LÖVE game (does not use the SDK)
tools/build.sh          stage + zip a game into .love
tools/run.sh            run a game locally with LÖVE
tools/deploy.sh         scp a .love to the handheld
tools/smoketest.lua     headless test (no LÖVE needed)
tools/mock_love.lua     the LÖVE mock used by the smoke test
apps/                   Photos / Music / Ebook media apps
deploy/                 port launchers + one-shot installer
docs/                   install / dev setup / API / controls / media apps
```

## Courses (S1–S3, design ready / on hold)

| Doc | Content |
|---|---|
| [docs/course-6plus1-console.md](docs/course-6plus1-console.md) | **6+1 lessons**: hardware → OS → coding → AI → showcase + party |
| [docs/course-middle-school.md](docs/course-middle-school.md) | Deep course A (coding→AI games) + course B (movable brain × device, STEM+AI) |

> Courses start only after the console platform and the "movable brain × device" platform are ready.

## Design guidelines

- Design at 320×240; a 16×16 sprite is "big", an 8×8 sprite is "normal".
- Keep the game loop at 60 fps; the R36S handles it easily.
- Prefer flat palette colours over gradients (the screen is small).
- Bundle everything inside the `.love` (images, sounds, maps).
- Test with `tools/smoketest.lua` in CI before shipping.

## 中文（粵語）快速開始

1. 電腦裝 [LÖVE 11.4](https://love2d.org/)
2. `tools/run.sh template` → 即刻見到示範遊戲
3. 改 `template/main.lua` 寫你嘅遊戲（API 見 `docs/api.md`）
4. `tools/build.sh template mygame.love` → 得到一個 `.love`
5. 放入 R36S SD 卡 `/roms/love2d/`，或者 `tools/deploy.sh mygame.love` 用 WiFi 傳
6. 機上 **EmulationStation → Love2d → mygame**

## License

MIT. The bundled bitmap font is public domain (dhepper/font8x8).
