-- Controller test - shows exactly what the R36S gamepad reports
-- Handy to verify mappings / drift / inverted axes.
local rg = require("rg")

local NAMES = { "up", "down", "left", "right", "a", "b", "x", "y", "start", "back", "l1", "r1", "l2", "r2" }
local history = {}
local CAL_FILE = "/roms/gp-map.txt"
local SEQ = { "up", "down", "left", "right", "a", "b", "x", "y", "l1", "r1", "l2", "r2", "start", "back", "fn" }
local calib = { active = false, step = 1, map = {}, release = true }
local msg = nil

local function rawDown()
  local js = love.joystick.getJoysticks()
  local j = js[1]
  if not j or not j.isDown then return -1 end
  local n = j:getButtonCount()
  for i = 1, n do
    local ok, v = pcall(j.isDown, j, i)
    if ok and v then return i end
  end
  return -1
end

local function saveMap()
  local f = io.open(CAL_FILE, "w")
  if not f then msg = "cannot write " .. CAL_FILE; return end
  for _, n in ipairs(SEQ) do
    if calib.map[n] then f:write(n .. " " .. calib.map[n] .. "\n") end
  end
  f:close()
  rg.rawMap = {}
  for k, v in pairs(calib.map) do rg.rawMap[k] = v end
  msg = "SAVED /roms/gp-map.txt"
end

local function padInfo()
  local js = love.joystick.getJoysticks()
  local names = {}
  for _, j in ipairs(js) do
    names[#names + 1] = (j.getName and j:getName() or "?") .. (j.isGamepad and j:isGamepad() and " [gamepad]" or "")
  end
  return #names > 0 and table.concat(names, ", ") or "no joystick"
end

local function rawButtons()
  local js = love.joystick.getJoysticks()
  local j = js[1]
  if not j or not j.isDown or not j.getButtonCount then return {}, "no raw api" end
  local out = {}
  local n = j:getButtonCount()
  for i = 1, math.min(n, 20) do
    local ok, v = pcall(j.isDown, j, i)
    if ok and v then out[#out + 1] = tostring(i) end
  end
  local guid = "?"
  if j.getGUID then local ok, g = pcall(j.getGUID, j); if ok then guid = tostring(g) end end
  return out, guid
end

local function rawAxes()
  local js = love.joystick.getJoysticks()
  local j = js[1]
  if not j or not j.getGamepadAxis then return {} end
  local out = {}
  for _, a in ipairs({ "leftx", "lefty", "rightx", "righty", "triggerleft", "triggerright" }) do
    local ok, v = pcall(j.getGamepadAxis, j, a)
    if ok and v then out[#out + 1] = string.format("%s=%+.2f", a, v) end
  end
  return out
end

function love.load()
  rg.init({ title = "Controller Test" })
  rg.loadPadMap(CAL_FILE)
  if next(rg.rawMap) == nil then calib.active = true end
end

function love.update(dt)
  if calib.active then
    local idx = rawDown()
    if idx == -1 then
      calib.release = false
    elseif not calib.release then
      local name = SEQ[calib.step]
      calib.map[name] = idx
      calib.step = calib.step + 1
      calib.release = true
      if calib.step > #SEQ then
        saveMap()
        calib.active = false
      end
    end
    rg.update()
    return
  end
  for _, n in ipairs(NAMES) do
    if rg.pressed(n) then
      table.insert(history, 1, n)
      if #history > 6 then table.remove(history) end
    end
  end
  if rg.btn("back") and rg.btn("start") then love.event.quit() end
  rg.update()
end

function love.draw()
  rg.begin()
  rg.clear(1)

  if calib.active then
    rg.text("CALIBRATION", rg.W / 2, 30, { color = 11, align = "center", scale = 2 })
    rg.text("PRESS THE BUTTON LABELED:", rg.W / 2, 70, { color = 7, align = "center" })
    rg.text(SEQ[calib.step]:upper(), rg.W / 2, 100, { color = 12, align = "center", scale = 3, shadow = 1 })
    rg.text(string.format("%d / %d", calib.step - 1, #SEQ), rg.W / 2, 140, { color = 6, align = "center" })
    rg.text("(release between buttons)", rg.W / 2, 160, { color = 6, align = "center" })
    for _, n in ipairs(SEQ) do
      if calib.map[n] then
        rg.text(n .. "=" .. calib.map[n], 8 + ((_ - 1) % 5) * 62, 190 + math.floor((_ - 1) / 5) * 12, { color = 12 })
      end
    end
    rg.finish()
    return
  end

  rg.text("CONTROLLER TEST", rg.W / 2, 6, { color = 8, align = "center", scale = 2, shadow = 1 })
  local info = padInfo()
  if #info > 38 then info = info:sub(1, 35) .. "..." end
  rg.text(info, rg.W / 2, 28, { color = 7, align = "center" })

  -- button grid 4 x 4
  local x0, y0, bw, bh, gap = 24, 44, 62, 22, 6
  for i, n in ipairs(NAMES) do
    local col = (i - 1) % 4
    local row = math.floor((i - 1) / 4)
    local x = x0 + col * (bw + gap)
    local y = y0 + row * (bh + gap)
    local on = rg.btn(n)
    rg.rectFill(x, y, bw, bh, on and 12 or 2)
    rg.rect(x, y, bw, bh, on and 8 or 6)
    rg.text(n:upper(), x + bw / 2, y + 7, { color = on and 1 or 7, align = "center" })
  end

  -- analog
  local ax = rawAxes()
  rg.text("ANALOG x=%+.2f y=%+.2f" , 24, 148, { color = 11 })
  rg.text(string.format("axisX %+.2f  axisY %+.2f", rg.axisX or 0, rg.axisY or 0), 24, 158, { color = 6 })
  rg.rectFill(200, 146, 100, 6, 2)
  rg.rectFill(250, 143, 2, 12, 8)
  local cx = 250 + math.floor((rg.axisX or 0) * 50)
  rg.rectFill(cx - 2, 144, 4, 10, 11)
  if ax[1] then rg.text(table.concat(ax, " "), 24, 168, { color = 6 }) end

  local raw, guid = rawButtons()
  rg.text("RAW BTN: " .. (#raw > 0 and table.concat(raw, ",") or "-"), 24, 178, { color = 9 })
  rg.text("GUID: " .. tostring(guid):sub(1, 30), 24, 187, { color = 6 })
  rg.text("LAST: " .. (#history > 0 and table.concat(history, " > ") or "-"), 24, 196, { color = 13 })
  if msg then rg.textAuto(msg, 24, 205, { color = 11 }) end
  rg.text("SEL+START = EXIT", rg.W - 8, 196, { color = 9, align = "right" })

  rg.finish()
end

function love.keypressed(k)
  if k == "escape" then love.event.quit() end
end
