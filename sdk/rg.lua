-- rg.lua - Retro Game Kit for the R36S (LÖVE 11.4 / LuaJIT)
-- MIT License. https://github.com/SwarmAI-Club/r36s-devkit
--
-- Design target: fixed 320x240 internal resolution (R36S screen is 640x480),
-- nearest-neighbour scaling, 16-colour palette, gamepad-first input.

local rg = {}

-- forward-declared so rg.update() (defined below) can use them
local scaleMsg, scaleMsgT = nil, 0

rg.VERSION = "0.1.0"
rg.W, rg.H = 320, 240
rg.scale = 2
rg.title = "R36S Game"

---------------------------------------------------------------------
-- Palette (PICO-8, 16 colours). Index is 1-based.
---------------------------------------------------------------------
rg.PALETTE = {
  {0, 0, 0},       {29, 43, 83},    {126, 37, 83},   {0, 135, 81},
  {171, 82, 54},   {95, 87, 79},    {194, 195, 199}, {255, 241, 232},
  {255, 0, 77},    {255, 163, 0},   {255, 236, 39},  {0, 228, 54},
  {41, 173, 255},  {131, 118, 156}, {255, 119, 168}, {255, 204, 170},
}
rg.C = {
  black = 1, navy = 2, plum = 3, forest = 4, brown = 5, slate = 6,
  silver = 7, white = 8, red = 9, orange = 10, yellow = 11, green = 12,
  blue = 13, lavender = 14, pink = 15, peach = 16,
}

---------------------------------------------------------------------
-- Utilities
---------------------------------------------------------------------
function rg.clamp(v, lo, hi) if v < lo then return lo elseif v > hi then return hi end return v end
function rg.lerp(a, b, t) return a + (b - a) * t end
function rg.sign(v) if v > 0 then return 1 elseif v < 0 then return -1 end return 0 end
function rg.dist(x1, y1, x2, y2) local dx, dy = x2 - x1, y2 - y1 return math.sqrt(dx * dx + dy * dy) end
function rg.aabb(ax, ay, aw, ah, bx, by, bw, bh)
  return ax < bx + bw and bx < ax + aw and ay < by + bh and by < ay + ah
end
local function unpackCompat(t) return (unpack or table.unpack)(t) end

---------------------------------------------------------------------
-- Colour / drawing helpers
---------------------------------------------------------------------
-- setColor accepts palette index (1..16), {r,g,b} 0-255, {r,g,b,a} 0-255,
-- or {r,g,b,a} with floats 0..1.
function rg.setColor(c, alpha)
  if type(c) == "number" then
    local p = rg.PALETTE[c] or rg.PALETTE[1]
    love.graphics.setColor(p[1] / 255, p[2] / 255, p[3] / 255, alpha or 1)
  elseif type(c) == "table" then
    local r, g, b, a = c[1], c[2], c[3], c[4] or alpha or 255
    if r <= 1 and g <= 1 and b <= 1 and a <= 1 then
      love.graphics.setColor(r, g, b, a)
    else
      love.graphics.setColor(r / 255, g / 255, b / 255, a / 255)
    end
  else
    love.graphics.setColor(1, 1, 1, alpha or 1)
  end
end

function rg.clear(c) rg.setColor(c or 1); love.graphics.clear() end
function rg.rect(x, y, w, h, c) rg.setColor(c or 7); love.graphics.rectangle("line", x, y, w, h) end
function rg.rectFill(x, y, w, h, c) rg.setColor(c or 7); love.graphics.rectangle("fill", x, y, w, h) end
function rg.circle(x, y, r, c) rg.setColor(c or 7); love.graphics.circle("line", x, y, r) end
function rg.circleFill(x, y, r, c) rg.setColor(c or 7); love.graphics.circle("fill", x, y, r) end
function rg.line(x1, y1, x2, y2, c) rg.setColor(c or 7); love.graphics.line(x1, y1, x2, y2) end
function rg.pixel(x, y, c) rg.setColor(c or 7); love.graphics.points(x, y) end

---------------------------------------------------------------------
-- Text (8x8 bitmap font bundled with the SDK)
---------------------------------------------------------------------
local fontImg, fontQuads

local function loadFont()
  local path = "font8x8.png"
  if not love.filesystem.getInfo(path) then
    path = "assets/font8x8.png"
    if not love.filesystem.getInfo(path) then return nil end
  end
  fontImg = love.graphics.newImage(path)
  fontImg:setFilter("nearest", "nearest")
  fontQuads = {}
  for i = 0, 127 do
    local cx, cy = (i % 16) * 8, math.floor(i / 16) * 8
    fontQuads[i] = love.graphics.newQuad(cx, cy, 8, 8, fontImg:getDimensions())
  end
  return fontImg
end

function rg.textWidth(s, scale) return #tostring(s) * 8 * (scale or 1) end

-- rg.text(str, x, y, opts) ; opts = {color=index, scale=1, shadow=index|false, align="left"}
function rg.text(str, x, y, opts)
  opts = opts or {}
  local s = tostring(str)
  local scale = opts.scale or 1
  local function draw(c)
    rg.setColor(c)
    for i = 1, #s do
      local code = s:byte(i)
      local q = fontQuads and fontQuads[code]
      if q then love.graphics.draw(fontImg, q, x + (i - 1) * 8 * scale, y, 0, scale, scale) end
    end
  end
  if opts.align == "center" then x = x - rg.textWidth(s, scale) / 2 end
  if opts.align == "right" then x = x - rg.textWidth(s, scale) end
  if opts.shadow then
    local ox, oy = x, y
    x, y = ox + scale, oy + scale
    draw(opts.shadow)
    x, y = ox, oy
  end
  if not fontImg then
    rg.setColor(opts.color or 8); love.graphics.print(s, x, y, 0, scale, scale); return
  end
  draw(opts.color or 8)
end

---------------------------------------------------------------------
-- Input (gamepad first, keyboard fallback)
---------------------------------------------------------------------
local BTN_KEYS = {
  left  = {"left"},  right = {"right"}, up = {"up"},     down = {"down"},
  a     = {"z", "space"}, b = {"x", "backspace"}, x = {"a"}, y = {"s"},
  start = {"return", "kpenter"}, back = {"escape"},
  l1    = {"q"}, l2 = {"1"}, r1 = {"e"}, r2 = {"3"},
}
local GAMEPAD_BTNS = {
  left = "dpleft", right = "dpright", up = "dpup", down = "dpdown",
  a = "a", b = "b", x = "x", y = "y",
  start = "start", back = "back",
  l1 = "leftshoulder", r1 = "rightshoulder", fn = "guide",
}
-- L2/R2 are gamepad *axes* on SDL, not buttons.
local AXIS_BTNS = { l2 = { "triggerleft", 1 }, r2 = { "triggerright", 1 } }
local ANALOG = { left = {"leftx", -1}, right = {"leftx", 1}, up = {"lefty", -1}, down = {"lefty", 1} }
-- The R36S silkscreen labels differ from SDL positions:
--   physical A (right) = SDL "b" (east), physical B (bottom) = SDL "a" (south)
--   physical X (top)   = SDL "y" (north), physical Y (left)  = SDL "x" (west)
rg.padLabels = "device"          -- "device" = physical labels, "sdl" = raw SDL
rg.rawMap = {}                   -- name -> 1-based joystick button index (from rg.loadPadMap)
rg.quitCombo = true              -- START+SELECT quits (SDK apps)
-- calibrated on the R36S (1-based joystick button indices)
rg.R36S_MAP = { up = 9, down = 10, left = 11, right = 12, a = 2, b = 1, x = 3, y = 4,
                l1 = 5, r1 = 6, l2 = 7, r2 = 8, start = 14, back = 13, fn = 17 }
function rg.loadPadMap(path)
  local f = io.open(path or "/roms/gp-map.txt", "r")
  if not f then return false end
  for line in f:lines() do
    local n, i = line:match("^(%a+)%%s+(%d+)$")
    if n and i then rg.rawMap[n] = tonumber(i) end
  end
  f:close()
  return true
end
local LABEL_SWAP = { a = "b", b = "a", x = "y", y = "x" }
local ALL_BTNS = { fn = true }
for k in pairs(GAMEPAD_BTNS) do ALL_BTNS[k] = true end
for k in pairs(AXIS_BTNS) do ALL_BTNS[k] = true end
local DEADZONE = 0.4

local function pads()
  local out = {}
  if love.joystick and love.joystick.getJoysticks then
    for _, j in ipairs(love.joystick.getJoysticks()) do
      if j.isGamepad and j:isGamepad() then out[#out + 1] = j end
    end
  end
  return out
end

local prev, cur = {}, {}
rg.axisX, rg.axisY = 0, 0

-- Call once per frame AFTER reading input (end of love.update).
function rg.update()
  local state = {}
  local js = pads()
  for name in pairs(ALL_BTNS) do
    local held = false
    for _, k in ipairs(BTN_KEYS[name] or {}) do
      if love.keyboard.isDown(k) then held = true end
    end
    if not held and rg.rawMap[name] then
      for _, j in ipairs(js) do
        local ok, down = pcall(j.isDown, j, rg.rawMap[name])
        if ok and down then held = true break end
      end
    end
    if not held and GAMEPAD_BTNS[name] then
      local sdlName = GAMEPAD_BTNS[name]
      if rg.padLabels == "device" and LABEL_SWAP[name] then sdlName = GAMEPAD_BTNS[LABEL_SWAP[name]] end
      for _, j in ipairs(js) do
        local ok, down = pcall(j.isGamepadDown, j, sdlName)
        if ok and down then held = true break end
      end
    end
    if not held and AXIS_BTNS[name] then
      for _, j in ipairs(js) do
        local ok, v = pcall(j.getGamepadAxis, j, AXIS_BTNS[name][1])
        if ok and v and v * AXIS_BTNS[name][2] > 0.5 then held = true break end
      end
    end
    if not held and ANALOG[name] then
      local ax, dir = ANALOG[name][1], ANALOG[name][2]
      for _, j in ipairs(js) do
        if j:getGamepadAxis(ax) * dir > DEADZONE then held = true break end
      end
    end
    state[name] = held
  end
  rg.axisX, rg.axisY = 0, 0
  if js[1] then
    local ax, ay = js[1]:getGamepadAxis("leftx"), js[1]:getGamepadAxis("lefty")
    if math.abs(ax) > DEADZONE then rg.axisX = ax end
    if math.abs(ay) > DEADZONE then rg.axisY = ay end
  end
  if scaleMsgT > 0 then scaleMsgT = math.max(0, scaleMsgT - 1 / 60) end
  local p = prev or {}
  if rg.quitCombo ~= false and state.start and state.back and
     ((not p.start) or (not p.back)) then
    love.event.quit()
  end
  if rg.scaleHotkey and state.l1 and state.r1 and
     ((not p.l1) or (not p.r1)) then
    rg.cycleScaleMode()
  end
  prev, cur = cur, state
end

function rg.btn(name) local p = cur or {} return p[name] == true end
function rg.pressed(name)
  local p, c = prev or {}, cur or {}
  return c[name] == true and p[name] ~= true
end
function rg.released(name)
  local p, c = prev or {}, cur or {}
  return p[name] == true and c[name] ~= true
end
function rg.anyPressed()
  local p, c = prev or {}, cur or {}
  for k, v in pairs(c) do if v and not p[k] then return k end end
  return nil
end

---------------------------------------------------------------------
-- Sprites / sheets
---------------------------------------------------------------------
-- rg.newSheet(image, sw, sh) -> sheet
function rg.newSheet(img, sw, sh)
  if type(img) == "string" then
    img = love.graphics.newImage(img)
    img:setFilter("nearest", "nearest")
  end
  local iw, ih = img:getDimensions()
  local sheet = { image = img, sw = sw, sh = sh, cols = math.floor(iw / sw), quads = {} }
  local n = 0
  for y = 0, ih - sh, sh do
    for x = 0, iw - sw, sw do
      n = n + 1
      sheet.quads[n] = love.graphics.newQuad(x, y, sw, sh, iw, ih)
    end
  end
  function sheet:count() return n end
  function sheet:draw(index, x, y, o)
    o = o or {}
    local q = self.quads[(index or 0) + 1]
    if not q then return end
    rg.setColor(o.color or 8, o.alpha)
    love.graphics.draw(self.image, q, math.floor(x), math.floor(y), 0,
      o.flipX and -1 or 1, o.flipY and -1 or 1,
      o.flipX and self.sw or 0, o.flipY and self.sh or 0)
  end
  return sheet
end

---------------------------------------------------------------------
-- Tilemap
---------------------------------------------------------------------
-- rg.newMap{ tiles = {{...}}, sheet = sheet, tileW = 8, tileH = 8, solid = {[0]=true,...} }
function rg.newMap(o)
  local m = { tiles = o.tiles, sheet = o.sheet, tw = o.tileW or 8, th = o.tileH or 8,
              solid = o.solid or {}, rows = #o.tiles, cols = 0 }
  for _, row in ipairs(o.tiles) do if #row > m.cols then m.cols = #row end end
  function m:at(px, py)
    local c, r = math.floor(px / self.tw) + 1, math.floor(py / self.th) + 1
    if r < 1 or r > self.rows then return -1 end
    local row = self.tiles[r]
    if not row or c < 1 or c > #row then return -1 end
    local v = row[c]
    if v == nil then return -1 end
    return v
  end
  function m:isSolid(px, py)
    local t = self:at(px, py)
    return t ~= -1 and self.solid[t] == true
  end
  -- AABB vs solid tiles
  function m:hit(x, y, w, h)
    local x2, y2 = x + w - 1, y + h - 1
    for ty = y - (y % self.th), y2, self.th do
      for tx = x - (x % self.tw), x2, self.tw do
        if self:isSolid(tx, ty) then return true end
      end
    end
    return false
  end
  function m:draw(camX, camY)
    camX, camY = math.floor(camX or 0), math.floor(camY or 0)
    local c0 = math.max(1, math.floor(camX / self.tw) + 1)
    local r0 = math.max(1, math.floor(camY / self.th) + 1)
    local c1 = math.min(self.cols, math.floor((camX + rg.W) / self.tw) + 1)
    local r1 = math.min(self.rows, math.floor((camY + rg.H) / self.th) + 1)
    for r = r0, r1 do
      local row = self.tiles[r]
      for c = c0, c1 do
        local t = row[c]
        if t and t >= 0 then
          self.sheet:draw(t, (c - 1) * self.tw - camX, (r - 1) * self.th - camY)
        end
      end
    end
  end
  return m
end

---------------------------------------------------------------------
-- Procedural chiptune SFX (no audio assets needed)
---------------------------------------------------------------------
local RATE = 22050
local sfxCache = {}

-- wave: "square" | "saw" | "tri" | "noise"
function rg.newSfx(freq, dur, wave, vol)
  local n = math.max(1, math.floor(RATE * dur))
  local sd = love.sound.newSoundData(n, RATE, 16, 1)
  local phase, duty = 0, 0.5
  math.randomseed(os.time() + math.floor(freq * 7))
  local noiseVal = 0
  for i = 0, n - 1 do
    local t = i / RATE
    local env = 1 - t / dur            -- linear decay
    local v
    if wave == "noise" then
      if i % 3 == 0 then noiseVal = math.random() * 2 - 1 end
      v = noiseVal
    else
      phase = (phase + freq / RATE) % 1
      if wave == "saw" then v = phase * 2 - 1
      elseif wave == "tri" then v = 1 - math.abs(phase * 2 - 1) * 2
      else v = phase < duty and 1 or -1 end
    end
    sd:setSample(i, v * env * (vol or 0.3))
  end
  return love.audio.newSource(sd, "static")
end

function rg.sfx(freq, dur, wave, vol)
  local key = table.concat({ freq, dur, wave or "square", vol or 0.3 }, ":")
  if not sfxCache[key] then sfxCache[key] = rg.newSfx(freq, dur, wave, vol) end
  return sfxCache[key]
end

-- Play a cached sfx, optionally with pitch multiplier.
function rg.play(freq, dur, wave, vol, pitch)
  local s = rg.sfx(freq, dur, wave, vol)
  s:stop(); s:setPitch(pitch or 1); s:play()
  return s
end

-- Musical note helper: rg.note("C4", 0.12, "square")
local NOTES = { C = 0, Cs = 1, D = 2, Ds = 3, E = 4, F = 5, Fs = 6, G = 7, Gs = 8, A = 9, As = 10, B = 11 }
function rg.freqOf(note)
  note = tostring(note):gsub("#", "s")
  local name, oct = note:match("^([A-G][s]?)(%d)$")
  if not name then return 440 end
  local n = NOTES[name] + (tonumber(oct) + 1) * 12
  return 440 * 2 ^ ((n - 69) / 12)
end
function rg.note(note, dur, wave, vol)
  return rg.play(rg.freqOf(note), dur or 0.1, wave, vol)
end

---------------------------------------------------------------------
-- Save / load (Lua-table serialisation, one slot per identity)
---------------------------------------------------------------------
local function serialise(v, indent)
  indent = indent or ""
  local t = type(v)
  if t == "table" then
    local parts = {}
    for k, val in pairs(v) do
      local key
      if type(k) == "string" and k:match("^[%a_][%w_]*$") then key = k .. " = "
      else key = "[" .. serialise(k) .. "] = " end
      parts[#parts + 1] = indent .. "  " .. key .. serialise(val)
    end
    return "{\n" .. table.concat(parts, ",\n") .. "\n" .. indent .. "}"
  elseif t == "string" then
    return string.format("%q", v)
  elseif t == "number" or t == "boolean" or t == "nil" then
    return tostring(v)
  end
  return "nil"
end

function rg.save(data, name)
  name = (name or "save") .. ".lua"
  love.filesystem.write(name, "return " .. serialise(data))
end

function rg.load(name, default)
  name = (name or "save") .. ".lua"
  if not love.filesystem.getInfo(name) then return default end
  local chunk = love.filesystem.read(name)
  if not chunk then return default end
  local f = (loadstring or load)(chunk)
  if not f then return default end
  local ok, v = pcall(f)
  if ok and type(v) == "table" then return v end
  return default
end

---------------------------------------------------------------------
-- Camera (integer translation + screen shake)
---------------------------------------------------------------------
rg.cam = { x = 0, y = 0, shake = 0 }

function rg.cam.follow(x, y, w, h)
  rg.cam.x = math.floor((x + w / 2) - rg.W / 2)
  rg.cam.y = math.floor((y + h / 2) - rg.H / 2)
end

function rg.cam.shakeIt(amount) rg.cam.shake = math.max(rg.cam.shake, amount or 4) end

function rg.cam.attach()
  local sx, sy = 0, 0
  if rg.cam.shake > 0 then
    sx = math.random(-math.floor(rg.cam.shake), math.floor(rg.cam.shake))
    sy = math.random(-math.floor(rg.cam.shake), math.floor(rg.cam.shake))
  end
  love.graphics.push()
  love.graphics.translate(-math.floor(rg.cam.x) + sx, -math.floor(rg.cam.y) + sy)
end

function rg.cam.detach() love.graphics.pop() end
function rg.cam.update(dt)
  if rg.cam.shake > 0 then rg.cam.shake = math.max(0, rg.cam.shake - dt * 20) end
end

---------------------------------------------------------------------
-- Display scaling (fit / stretch / integer), persisted per game
---------------------------------------------------------------------
rg.scaleMode = "fit"
rg.scaleHotkey = true          -- L1+R1 cycles the mode (set false to disable)
local SCALE_ORDER = { "fit", "stretch", "integer" }
scaleMsg, scaleMsgT = nil, 0

function rg.setScaleMode(mode, persist)
  for _, m in ipairs(SCALE_ORDER) do
    if m == mode then
      rg.scaleMode = mode
      scaleMsg, scaleMsgT = mode:upper(), 1.5
      if persist ~= false then rg.save({ mode = mode }, "rg_display") end
      return mode
    end
  end
  return rg.scaleMode
end

function rg.cycleScaleMode()
  for i, m in ipairs(SCALE_ORDER) do
    if m == rg.scaleMode then return rg.setScaleMode(SCALE_ORDER[i % #SCALE_ORDER + 1]) end
  end
  return rg.setScaleMode("fit")
end


---------------------------------------------------------------------
-- Unicode / CJK text (system TrueType font, used only when needed)
---------------------------------------------------------------------
rg.FONT_CANDIDATES = {
  "/usr/share/fonts/truetype/droid/DroidSansFallbackFull.ttf",
  "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc",
  "/usr/share/fonts/truetype/unifont/unifont.ttf",
}
rg.sysFont = nil
rg.sysFontSize = nil

local function readAll(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local d = f:read("*a")
  f:close()
  return d
end

function rg.loadSystemFont(size)
  size = size or 12
  if rg.sysFont and rg.sysFontSize == size then return rg.sysFont end
  local list = {}
  local env = os.getenv("RG_FONT")
  if env then list[#list + 1] = env end
  for _, p in ipairs(rg.FONT_CANDIDATES) do list[#list + 1] = p end
  for _, path in ipairs(list) do
    local data = readAll(path)
    if data then
      local ok, fd = pcall(love.filesystem.newFileData, data, "rgfont.ttf")
      if ok then
        local ok2, font = pcall(love.graphics.newFont, fd, size)
        if ok2 and font then
          rg.sysFont, rg.sysFontSize = font, size
          return font
        end
      end
    end
  end
  return nil
end

function rg.hasNonAscii(s) return tostring(s):find("[\128-\255]") ~= nil end

-- byte length of the UTF-8 sequence starting with byte b
function rg.utf8len(b)
  if b < 0x80 then return 1 elseif b < 0xE0 then return 2 elseif b < 0xF0 then return 3 end
  return 4
end

function rg.textWidthAuto(s, opts)
  opts = opts or {}
  s = tostring(s)
  if rg.hasNonAscii(s) and rg.utf8valid(s) then
    local font = rg.loadSystemFont(opts.size or 12)
    if font then
      local ok, w = pcall(font.getWidth, font, s)
      if ok and w then return w end
    end
  end
  return rg.textWidth(s, opts.scale)
end

function rg.textAuto(str, x, y, opts)
  opts = opts or {}
  str = tostring(str)
  if rg.hasNonAscii(str) and rg.utf8valid(str) then
    local font = rg.loadSystemFont(opts.size or 12)
    if font then
      local okw, w = pcall(font.getWidth, font, str)
      if okw and w then
        if opts.align == "center" then x = x - w / 2 elseif opts.align == "right" then x = x - w end
        local prev = love.graphics.getFont()
        love.graphics.setFont(font)
        rg.setColor(opts.color or 8)
        pcall(love.graphics.print, str, math.floor(x), math.floor(y))
        love.graphics.setFont(prev)
        return
      end
    end
  end
  if not rg.utf8valid(str) then str = str:gsub("[\128-\255]+", "?") end
  rg.text(str, x, y, opts)
end

-- fit a (possibly UTF-8) string into maxW pixels
function rg.trunc(s, maxW, opts)
  opts = opts or {}
  s = tostring(s)
  if rg.textWidthAuto(s, opts) <= maxW then return s end
  local out, i, n = {}, 1, #s
  while i <= n do
    local len = rg.utf8len(s:byte(i))
    out[#out + 1] = s:sub(i, i + len - 1)
    if rg.textWidthAuto(table.concat(out) .. "...", opts) > maxW then
      table.remove(out)
      break
    end
    i = i + len
  end
  return table.concat(out) .. "..."
end


---------------------------------------------------------------------
-- Encoding helpers (GBK -> UTF-8) and crash-proof text
---------------------------------------------------------------------
local gbkData = nil
function rg.loadGbk()
  if gbkData then return gbkData end
  local d = love.filesystem.read("gbk.bin") or love.filesystem.read("assets/gbk.bin")
  gbkData = d
  return d
end

function rg.utf8valid(s)
  local i, n = 1, #s
  while i <= n do
    local b = s:byte(i)
    if b < 0x80 then i = i + 1
    elseif b >= 0xC2 and b <= 0xDF then
      local b2 = s:byte(i + 1)
      if not b2 or b2 < 0x80 or b2 > 0xBF then return false end
      i = i + 2
    elseif b >= 0xE0 and b <= 0xEF then
      local b2, b3 = s:byte(i + 1), s:byte(i + 2)
      if not b2 or not b3 or b2 < 0x80 or b2 > 0xBF or b3 < 0x80 or b3 > 0xBF then return false end
      if b == 0xE0 and b2 < 0xA0 then return false end
      if b == 0xED and b2 > 0x9F then return false end
      i = i + 3
    elseif b >= 0xF0 and b <= 0xF4 then
      local b2, b3, b4 = s:byte(i + 1), s:byte(i + 2), s:byte(i + 3)
      if not b2 or not b3 or not b4 or b2 < 0x80 or b2 > 0xBF or b3 < 0x80 or b3 > 0xBF or b4 < 0x80 or b4 > 0xBF then
        return false
      end
      i = i + 4
    else
      return false
    end
  end
  return true
end

local function utf8char(cp)
  if cp < 0x80 then return string.char(cp)
  elseif cp < 0x800 then return string.char(0xC0 + math.floor(cp / 64), 0x80 + cp % 64)
  elseif cp < 0x10000 then
    return string.char(0xE0 + math.floor(cp / 4096), 0x80 + math.floor(cp / 64) % 64, 0x80 + cp % 64)
  end
  return string.char(0xF0 + math.floor(cp / 262144), 0x80 + math.floor(cp / 4096) % 64,
                     0x80 + math.floor(cp / 64) % 64, 0x80 + cp % 64)
end

-- Returns a valid UTF-8 string: passes UTF-8 through, else decodes GBK.
function rg.toUtf8(s)
  if not s or s == "" then return s or "" end
  s = s:gsub("^\239\187\191", "")              -- strip UTF-8 BOM
  if rg.utf8valid(s) then return s end
  local d = rg.loadGbk()
  if not d then return (s:gsub("[\128-\255]+", "?")) end
  local out, i, n = {}, 1, #s
  while i <= n do
    local b1 = s:byte(i)
    if b1 < 0x80 then
      out[#out + 1] = string.char(b1); i = i + 1
    elseif b1 >= 0x81 and b1 <= 0xFE and i < n then
      local b2 = s:byte(i + 1)
      if b2 >= 0x40 and b2 <= 0xFE then
        local off = ((b1 - 0x81) * 191 + (b2 - 0x40)) * 2
        local cp = (d:byte(off + 1) or 0) + (d:byte(off + 2) or 0) * 256
        out[#out + 1] = cp > 0 and utf8char(cp) or "?"
        i = i + 2
      else
        out[#out + 1] = "?"; i = i + 1
      end
    else
      out[#out + 1] = "?"; i = i + 1
    end
  end
  return table.concat(out)
end

---------------------------------------------------------------------
-- Init / frame wrapper
---------------------------------------------------------------------
function rg.init(o)
  o = o or {}
  rg.title = o.title or rg.title
  rg.scale = o.windowScale or rg.scale
  local fullscreen
  if o.fullscreen == nil then fullscreen = (love.system.getOS() == "Linux")
  else fullscreen = o.fullscreen end
  pcall(love.window.setTitle, rg.title)
  pcall(love.mouse.setVisible, false)   -- handheld: no pointer
  pcall(love.window.setMode, rg.W * rg.scale, rg.H * rg.scale, {
    fullscreen = fullscreen, fullscreentype = "desktop", vsync = 1,
    resizable = false, minwidth = rg.W, minheight = rg.H,
  })
  love.graphics.setDefaultFilter("nearest", "nearest")
  rg.canvas = love.graphics.newCanvas(rg.W, rg.H)
  rg.canvas:setFilter("nearest", "nearest")
  loadFont()
  if not pcall(rg.loadPadMap) or next(rg.rawMap) == nil then
    for k, v in pairs(rg.R36S_MAP) do rg.rawMap[k] = v end
  end
  local disp = rg.load("rg_display", nil)
  if type(disp) == "table" and disp.mode then
    for _, m in ipairs(SCALE_ORDER) do if m == disp.mode then rg.scaleMode = m end end
  end
  rg.setColor(1)
  love.graphics.clear()
end

-- Draw helper: call rg.begin() ... rg.finish() in love.draw
function rg.begin()
  love.graphics.setCanvas(rg.canvas)
  love.graphics.clear(rg.PALETTE[1][1] / 255, rg.PALETTE[1][2] / 255, rg.PALETTE[1][3] / 255, 1)
end

local frameCount = 0
function rg.finish()
  love.graphics.setCanvas()
  local w, h = love.graphics.getDimensions()
  local sx, sy, ox, oy
  if rg.scaleMode == "stretch" then
    sx, sy = w / rg.W, h / rg.H
    ox, oy = 0, 0
  elseif rg.scaleMode == "integer" then
    local s = math.max(1, math.floor(math.min(w / rg.W, h / rg.H)))
    sx, sy = s, s
    ox, oy = math.floor((w - rg.W * s) / 2), math.floor((h - rg.H * s) / 2)
  else
    local s = math.min(w / rg.W, h / rg.H)
    sx, sy = s, s
    ox, oy = math.floor((w - rg.W * s) / 2), math.floor((h - rg.H * s) / 2)
  end
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(rg.canvas, ox, oy, 0, sx, sy)

  if scaleMsgT > 0 then
    love.graphics.setColor(0, 0, 0, 0.7)
    love.graphics.rectangle("fill", 4, h - 22, 10 * #scaleMsg + 8, 18)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.print("SCALE: " .. scaleMsg, 8, h - 20)
  end

  -- Debug: RG_SHOT=1 saves one screenshot into LÖVE's save directory.
  if os.getenv("RG_SHOT") == "1" and frameCount == 30 then
    pcall(love.graphics.captureScreenshot, "rg-shot.png")
  end
  frameCount = frameCount + 1
end

-- Optional FPS overlay
rg.showFps = false
function rg.drawFps()
  if not rg.showFps then return end
  rg.text(tostring(love.timer.getFPS()) .. " FPS", 2, 2, { color = 11, shadow = 1 })
end

return rg
