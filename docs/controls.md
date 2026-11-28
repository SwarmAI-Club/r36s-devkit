# Controls

The R36S presents itself as an SDL gamepad named **"GO-Super Gamepad"**.
ArkOS ships a `gamecontrollerdb.txt` so SDL maps it automatically; the SDK
reads it through the standard gamepad API.

## Button names

| `rg` name | R36S button | Keyboard fallback |
|---|---|---|
| `up` `down` `left` `right` | D-pad / left stick | Arrow keys |
| `a` | A (bottom face) | `Z`, `Space` |
| `b` | B (right face) | `X`, `Backspace` |
| `x` | X (left face) | `A` |
| `y` | Y (top face) | `S` |
| `start` | START | `Enter` |
| `back` | SELECT | `Esc` |
| `l1` / `r1` | Shoulder L1 / R1 | `Q` / `E` |
| `l2` / `r2` | Shoulder L2 / R2 | `1` / `3` |

Analog: `rg.axisX` / `rg.axisY` (−1…1, dead-zone 0.4).
The D-pad *and* the left stick both drive `up/down/left/right`.

## Typical usage

```lua
-- movement (D-pad or stick, normalised)
local dx = (rg.btn("right") and 1 or 0) - (rg.btn("left") and 1 or 0) + rg.axisX
local dy = (rg.btn("down") and 1 or 0) - (rg.btn("up") and 1 or 0) + rg.axisY

-- one-shot action
if rg.pressed("a") then shoot() end

-- menu
if rg.pressed("start") then pause() end
```

## System hotkeys (SDK)

| Combo | Action |
|---|---|
| **L1 + R1** | cycle display scaling: FIT → STRETCH → INTEGER (persisted per game) |

Disable with `rg.scaleHotkey = false` in `love.load()`.

## Notes

- Always call `rg.update()` as the **last line of `love.update`**; otherwise
  `pressed`/`released` edges will be wrong.
- If you need a different mapping, read the raw device with
  `love.joystick.getJoysticks()` — the SDK's mapping table is at the top of
  `sdk/rg.lua`.
- Keyboard fallbacks exist so you can develop on a PC without a controller.
