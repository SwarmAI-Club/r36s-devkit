# SDK reference — `rg`

Everything lives in `sdk/rg.lua` and is used as `local rg = require("rg")`.

Design resolution is **320×240**; the SDK scales it to the 640×480 screen.

---

## Setup & frame

### `rg.init(opts)`
Call once in `love.load()`. Creates the 320×240 canvas and sets the window.

```lua
rg.init({ title = "My Game", fullscreen = nil, windowScale = 2 })
```

| option | default | meaning |
|---|---|---|
| `title` | `"R36S Game"` | window title |
| `fullscreen` | `nil` | `nil` = auto (fullscreen on Linux/device, windowed on PC); `true`/`false` to force |
| `windowScale` | `2` | window size = 320×240 × scale |

### Frame helpers

```lua
function love.draw()
  rg.begin()          -- start drawing on the 320×240 canvas
  rg.clear(rg.C.navy)
  -- ... draw ...
  rg.finish()         -- blit the canvas, letterboxed, to the window
  rg.drawFps()        -- optional FPS overlay (toggle with rg.showFps)
end
```

### Display scaling

The 320×240 canvas is blitted to the window with one of three modes:

| mode | behaviour |
|---|---|
| `fit` (default) | keep aspect ratio, letterbox |
| `stretch` | fill the whole screen (may distort) |
| `integer` | integer zoom (crisp pixels, letterbox) |

```lua
rg.setScaleMode("stretch")     -- set + persist for this game
rg.cycleScaleMode()            -- next mode
rg.scaleHotkey = false         -- disable the L1+R1 switch
```

By default **L1+R1 cycles the mode at runtime** and the choice is saved per game
(slot `rg_display` in LÖVE's save directory).

---

## Colour

`rg.PALETTE` is 16 PICO-8 colours, **1-based**. `rg.C` has names:

```
C.black=1 navy=2 plum=3 forest=4 brown=5 slate=6 silver=7 white=8
red=9 orange=10 yellow=11 green=12 blue=13 lavender=14 pink=15 peach=16
```

### `rg.setColor(c, alpha)`
Accepts a palette index, `{r,g,b}` 0–255, `{r,g,b,a}` 0–255, or 0–1 floats.

```lua
rg.setColor(rg.C.red)        -- palette index
rg.setColor({255, 128, 0})   -- rgb
```

### Drawing primitives

```lua
rg.clear(c)                       -- fill screen (default black)
rg.rect(x, y, w, h, c)            -- outline
rg.rectFill(x, y, w, h, c)        -- filled
rg.circle(x, y, r, c)
rg.circleFill(x, y, r, c)
rg.line(x1, y1, x2, y2, c)
rg.pixel(x, y, c)
```

---

## Text

8×8 bitmap font (crisp at any integer scale).

### `rg.text(str, x, y, opts)`

```lua
rg.text("SCORE 120", 4, 4, { color = rg.C.white, shadow = rg.C.black })
rg.text("GAME OVER", 160, 100, { color = 9, align = "center", scale = 2 })
```

| option | meaning |
|---|---|
| `color` | palette index (default 8 = white) |
| `scale` | integer scale, default 1 |
| `shadow` | palette index for a 1px offset shadow (or `false`) |
| `align` | `"left"` (default), `"center"`, `"right"` |

### `rg.textWidth(str, scale)`
Pixel width of a string.

---

## Input

### `rg.update()`
**Must be the last call in `love.update()`** — it samples the gamepad and
keyboard and computes pressed/released edges.

```lua
function love.update(dt)
  if rg.pressed("a") then jump() end
  move(rg.axisX, rg.axisY)
  rg.update()
end
```

### Queries

| function | meaning |
|---|---|
| `rg.btn(name)` | button held this frame |
| `rg.pressed(name)` | button went down this frame |
| `rg.released(name)` | button went up this frame |
| `rg.anyPressed()` | name of first newly-pressed button, or `nil` |
| `rg.axisX`, `rg.axisY` | left stick −1…1 (dead-zone applied, 0 when centred) |

Button names: `left right up down a b x y start back l1 l2 r1 r2`
(see [controls.md](controls.md)).

---

## Sprites

### `rg.newSheet(image, sw, sh)`
`image` is a path or a `love.graphics.Image`. Tiles are indexed from **0**,
left-to-right, top-to-bottom.

```lua
local sheet = rg.newSheet("assets/hero.png", 16, 16)
sheet:draw(0, 100, 50)                              -- frame 0
sheet:draw(3, 100, 50, { flipX = true, color = 9 }) -- tinted + mirrored
print(sheet:count())
```

`sheet:draw(index, x, y, opts)` with `opts = {flipX, flipY, color, alpha}`.

---

## Tilemap

### `rg.newMap{ tiles, sheet, tileW, tileH, solid }`

```lua
local map = rg.newMap{
  tiles = {
    { 1, 1, 1, 1 },
    { 1, 0, 0, 1 },
    { 1, 1, 1, 1 },
  },
  sheet = sheet,
  tileW = 8, tileH = 8,
  solid = { [1] = true },          -- tile indices that block movement
}

map:draw(camX, camY)               -- only draws visible tiles
map:at(px, py)                     -- tile index at world pixel (-1 = outside)
map:isSolid(px, py)                -- true if that pixel is a solid tile
map:hit(x, y, w, h)                -- AABB vs solid tiles
```

Example movement with collision:

```lua
local nx = player.x + dx
if not map:hit(nx, player.y, player.w, player.h) then player.x = nx end
```

`tiles` is a 2-D array (`tiles[row][col]`), tile `0`/negative = empty.

---

## Audio (procedural chiptune)

No audio files — waveforms are generated on the fly and cached.

### `rg.play(freq, dur, wave, vol, pitch)`
`wave` = `"square"` (default), `"saw"`, `"tri"`, `"noise"`.

```lua
rg.play(440, 0.10, "square", 0.3)        -- A4 beep
rg.play(120, 0.40, "noise", 0.4, 0.8)    -- explosion
```

### `rg.note(name, dur, wave, vol)`

```lua
rg.note("C4", 0.10)
rg.note("A#4", 0.10, "tri")
```

Notes: `C C# D D# E F F# G G# A A# B` (use `s` for sharp, e.g. `"Fs4"`),
octaves `0`–`8`.

### `rg.sfx(freq, dur, wave, vol)`
Returns a cached `Source` if you need manual control (`:setPitch`, `:stop`).

---

## Save / load

Saves into LÖVE's save directory (`love.filesystem`), named `<identity>/<slot>.lua`.

```lua
rg.save({ level = 3, coins = 120 })          -- slot "save"
rg.save({ best = 900 }, "highscore")         -- named slot
local data = rg.load("highscore", { best = 0 })
```

Values are serialised as a Lua table literal — numbers, strings, booleans and
nested tables only.

---

## Camera

```lua
rg.cam.follow(player.x, player.y, player.w, player.h)  -- centre on player
rg.cam.shakeIt(6)

function love.draw()
  rg.begin(); rg.clear()
  rg.cam.attach()
  map:draw(rg.cam.x, rg.cam.y)
  rg.cam.detach()
  rg.text("HUD", 4, 4)
  rg.finish()
end

function love.update(dt)
  rg.cam.update(dt)   -- decays shake
  rg.update()
end
```

---

## Utilities

```lua
rg.clamp(v, lo, hi)
rg.lerp(a, b, t)
rg.sign(v)
rg.dist(x1, y1, x2, y2)
rg.aabb(ax, ay, aw, ah, bx, by, bw, bh)
```
