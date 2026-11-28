# Development setup (PC)

## 1. Install LÖVE 11.4

| OS | Command |
|---|---|
| Windows | Download the installer from <https://love2d.org/> |
| macOS | `brew install --cask love` |
| Ubuntu/Debian | `sudo apt install love` (check it is 11.4) |

Verify: `love --version` → `LOVE 11.4 (Mysterious Mysteries)`.

## 2. Run the template

Games are staged with the SDK before running, so use the helper:

```bash
tools/run.sh template        # or: tools/run.sh examples/snake
```

`tools/run.sh` copies your game folder + `sdk/rg.lua` + the font into a temp
directory and calls `love` on it — exactly the same layout as the final
`.love`.

> Why staging? In a `.love`, `rg.lua` sits next to `main.lua` and
> `require("rg")` resolves inside the archive. Staging reproduces that on disk
> so you never have to vendor or symlink the SDK into your game folder.

## 3. Build

```bash
tools/build.sh template dist/mygame.love
```

This produces a single zip-format `.love` file with:

```
conf.lua
main.lua
rg.lua            (SDK, copied in automatically)
font8x8.png       (bitmap font, copied in automatically)
...your other assets
```

Preview a build exactly as the device sees it:

```bash
love dist/mygame.love
```

## 4. Deploy to the handheld

```bash
tools/deploy.sh dist/mygame.love                  # uses ark@192.168.1.121
tools/deploy.sh dist/mygame.love ark@10.0.0.42    # explicit host
R36S_HOST=root@192.168.1.121 tools/deploy.sh dist/mygame.love
```

Then restart EmulationStation on the device to rescan the Love2d list.

## 5. Test without the handheld

The smoke test runs your game headlessly under plain Lua with a mocked LÖVE
API — no GPU, no window, no LÖVE install needed:

```bash
lua5.1 tools/smoketest.lua template 240
lua5.1 tools/smoketest.lua examples/snake 900
```

It calls `love.load()`, then `love.update(1/60)` + `love.draw()` for N frames,
pressing buttons on a schedule and moving the analog stick, so input and drawing
code paths are all executed. Any Lua error fails the run (good for CI).

## Screenshots on the device (debug)

Set `RG_SHOT=1` when launching on the handheld and the SDK saves one PNG of
frame 31 into LÖVE's save directory:

```bash
export LD_LIBRARY_PATH=/opt/love2d/lib
cd /opt/love2d
RG_SHOT=1 ./love /roms/love2d/mygame.love
# -> /root/.local/share/love/<identity>/rg-shot.png  (or ~ark/.local/share/love/...)
```

## Editor tips

- Lua 5.1 / LuaJIT syntax: **no** `goto`, `//`, `table.unpack` (use `unpack` if
  needed), no integer division.
- Put `sdk/` on your editor's Lua path for autocomplete of `rg.*`.
- Keep the 320×240 grid in mind; test sprites at 8/16/32 px sizes.
