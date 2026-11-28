-- smoketest.lua - run a game headlessly without LÖVE installed.
-- Usage: lua5.1 tools/smoketest.lua <game-dir> [frames]
-- Exits non-zero on any Lua error, and asserts the game draws/updates N frames.

local gameDir = arg[1] or "template"
local frames = tonumber(arg[2] or "300")

local scriptPath = arg[0] or "tools/smoketest.lua"
local root = scriptPath:match("^(.*)[/\\]tools[/\\][^/\\]+$") or "."

local function exists(p)
  local f = io.open(p, "rb")
  if f then f:close() return true end
  return false
end

package.path = table.concat({
  root .. "/sdk/?.lua",
  gameDir .. "/?.lua",
  root .. "/tools/?.lua",
  package.path,
}, ";")

dofile(root .. "/tools/mock_love.lua")

-- conf.lua (window/module settings) - LÖVE's runtime normally does this
if exists(gameDir .. "/conf.lua") then
  local chunk = assert(loadfile(gameDir .. "/conf.lua"))
  chunk()
  local conf = { window = {}, modules = {} }
  if love.conf then love.conf(conf) end
end

-- the game itself
local main = assert(loadfile(gameDir .. "/main.lua"))
main()

assert(type(love.load) == "function", "game must define love.load")
assert(type(love.update) == "function", "game must define love.update")
assert(type(love.draw) == "function", "game must define love.draw")

love.load()

local buttons = { "left", "right", "up", "down", "a", "b", "x", "y", "start", "back", "l1", "r1" }

for i = 1, frames do
  -- toggle one button every 20 frames so input paths get exercised
  if i % 20 == 0 then
    MOCK.releaseAll()
    MOCK.press(buttons[(math.floor(i / 20) % #buttons) + 1])
  end
  if i % 120 == 0 then
    MOCK.axes.leftx = (i % 240 == 0) and 1 or -1
  end
  love.update(1 / 60)
  love.draw()
  MOCK.frames = i
end

print(string.format("SMOKE OK  game=%s  frames=%d", gameDir, frames))
