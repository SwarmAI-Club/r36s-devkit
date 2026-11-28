local VW, VH = 640, 480

local PAL = {
  bg       = {0.035, 0.045, 0.09},
  grid     = {0.09, 0.11, 0.19},
  paddle   = {0.25, 0.92, 1.00},
  paddle2  = {0.10, 0.45, 0.90},
  ball     = {1.00, 1.00, 1.00},
  hp1      = {0.20, 0.95, 0.85},
  hp2      = {0.95, 0.35, 0.85},
  hp3      = {1.00, 0.80, 0.20},
  text     = {0.90, 0.95, 1.00},
  dim      = {0.45, 0.52, 0.65},
  multi    = {0.35, 1.00, 0.55},
  wide     = {0.35, 0.70, 1.00},
  slow     = {0.70, 0.55, 1.00},
  life     = {1.00, 0.45, 0.45},
}

local F = {}

local function clamp(v, a, b) if v < a then return a elseif v > b then return b end return v end
local function rnd(a, b) return a + love.math.random() * (b - a) end
local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end

local function sign(v) return v < 0 and -1 or 1 end

local AUDIO = {enabled = true}
local SFX = {}

local function synth(freq, dur, vol, kind)
  local rate = 22050
  local n = math.max(1, math.floor(rate * dur))
  local sd = love.sound.newSoundData(n, rate, 16, 1)
  for i = 0, n - 1 do
    local t = i / rate
    local attack = math.min(1, i / (rate * 0.004))
    local release = math.min(1, (n - i) / (rate * 0.030))
    local env = attack * release
    local s
    if kind == "square" then
      s = (math.sin(2 * math.pi * freq * t) >= 0) and 1 or -1
      s = s * 0.35
    elseif kind == "saw" then
      s = 2 * ((freq * t) % 1) - 1
      s = s * 0.35
    else
      s = math.sin(2 * math.pi * freq * t) * 0.6
    end
    sd:setSample(i, s * env * vol)
  end
  return love.audio.newSource(sd, "static")
end

local function initAudio()
  local ok = pcall(function()
    SFX.brick  = synth(520, 0.055, 0.55, "square")
    SFX.brick2 = synth(700, 0.050, 0.45, "square")
    SFX.paddle = synth(240, 0.050, 0.55, "square")
    SFX.wall   = synth(180, 0.035, 0.30, "sine")
    SFX.power  = synth(880, 0.140, 0.45, "sine")
    SFX.lose   = synth(120, 0.380, 0.55, "saw")
    SFX.level  = synth(660, 0.220, 0.45, "sine")
    SFX.start  = synth(440, 0.120, 0.45, "sine")
  end)
  AUDIO.enabled = ok
end

local function sfx(src, pitch, vol)
  if not AUDIO.enabled or not src then return end
  local ok = pcall(function()
    local s = src:clone()
    s:setPitch(pitch or 1)
    s:setVolume(vol or 1)
    s:play()
  end)
  if not ok then AUDIO.enabled = false end
end

local G = {
  state = "title",
  score = 0, best = 0, lives = 3, level = 1,
  combo = 0, comboTimer = 0,
  shake = 0, shakeMag = 0,
  flash = 0,
  banner = nil, bannerTimer = 0,
  time = 0,
  speedMul = 1,
}

local paddle = {x = VW / 2, y = 444, w = 96, baseW = 96, h = 12, wideTimer = 0}
local balls, bricks, powers, parts, floats = {}, {}, {}, {}, {}
local stuckTimer = 0
local slowTimer = 0

local BASE_SPEED = 300
local MAX_SPEED = 640
local PADDLE_SPEED = 580
local TOP = 64

local COLS, ROWS = 11, 7
local BW, BH, GAP = 48, 18, 5
local BX = (VW - (COLS * BW + (COLS - 1) * GAP)) / 2
local BY = TOP + 26

local function brickColor(hp)
  if hp >= 3 then return PAL.hp3 elseif hp == 2 then return PAL.hp2 end
  return PAL.hp1
end

local function addParts(x, y, n, col, spd, size)
  for _ = 1, n do
    if #parts > 420 then break end
    local a = rnd(0, math.pi * 2)
    local v = rnd(spd * 0.3, spd)
    table.insert(parts, {
      x = x, y = y,
      vx = math.cos(a) * v, vy = math.sin(a) * v,
      life = rnd(0.25, 0.55), max = 0.55,
      r = col[1], g = col[2], b = col[3],
      s = size or rnd(1.5, 3.5),
    })
  end
end

local function addFloat(x, y, text, col)
  table.insert(floats, {x = x, y = y, text = text, life = 0.9, col = col or PAL.text})
end

local function shakeIt(mag)
  G.shake = math.max(G.shake, 0.18)
  G.shakeMag = math.max(G.shakeMag, mag)
end

local function ballSpeed()
  return math.min(MAX_SPEED, BASE_SPEED * G.speedMul) * (slowTimer > 0 and 0.66 or 1)
end

local function makeBall(x, y, vx, vy)
  return {x = x, y = y, vx = vx, vy = vy, r = 6, trail = {}}
end

local function resetBall()
  stuckTimer = 0
  balls = {}
  paddle.w = paddle.baseW
  paddle.wideTimer = 0
  paddle.x = VW / 2
  local b = makeBall(paddle.x, paddle.y - 18, 0, 0)
  b.stuck = true
  table.insert(balls, b)
end

local LAYOUTS = {
  function(c, r)
    if r > 4 then return 0 end
    if r == 0 and (c == 4 or c == 5 or c == 6) then return 2 end
    return 1
  end,
  function(c, r)
    if (c + r) % 2 == 0 then return 1 end
    return (r == 0) and 2 or 0
  end,
  function(c, r)
    local m = math.abs(c - 5) + r
    if m <= 4 then return (m >= 3) and 2 or 1 end
    return 0
  end,
  function(c, r)
    if c % 3 == 0 then return 3 elseif r < 3 then return 1 end
    return (r == 4 and c % 2 == 0) and 2 or 0
  end,
  function(c, r)
    local d = math.abs(c - 5) + math.abs(r - 3)
    if d == 0 then return 3 end
    if d <= 2 then return 2 end
    if d <= 4 then return 1 end
    return 0
  end,
}

local function newLevel()
  bricks = {}
  local layout = LAYOUTS[((G.level - 1) % #LAYOUTS) + 1]
  for r = 0, ROWS - 1 do
    for c = 0, COLS - 1 do
      local hp = layout(c, r)
      if hp and hp > 0 then
        table.insert(bricks, {
          x = BX + c * (BW + GAP),
          y = BY + r * (BH + GAP),
          w = BW, h = BH, hp = hp, maxhp = hp,
          hit = 0,
        })
      end
    end
  end
  slowTimer = 0
  powers = {}
  resetBall()
  G.banner = "LEVEL " .. G.level
  G.bannerTimer = 1.4
end

local function startGame()
  G.score = 0
  G.lives = 3
  G.level = 1
  G.combo = 0
  G.comboTimer = 0
  G.speedMul = 1
  G.shake, G.shakeMag, G.flash = 0, 0, 0
  parts, floats = {}, {}
  newLevel()
  G.state = "play"
  sfx(SFX.start)
end

local KIND_COL = {multi = PAL.multi, wide = PAL.wide, slow = PAL.slow, life = PAL.life}

local function maybeDropPower(x, y)
  if love.math.random() < 0.14 then
    local roll = love.math.random()
    local kind = "multi"
    if roll < 0.42 then kind = "multi"
    elseif roll < 0.72 then kind = "wide"
    elseif roll < 0.93 then kind = "slow"
    else kind = "life" end
    table.insert(powers, {x = x, y = y, w = 22, h = 22, vy = 90, kind = kind, t = 0})
  end
end

local function applyPower(p)
  local col = KIND_COL[p.kind] or PAL.text
  addFloat(p.x, p.y, p.kind:upper(), col)
  addParts(p.x, p.y, 14, col, 220, 2.5)
  sfx(SFX.power, 1 + love.math.random() * 0.2)
  if p.kind == "multi" then
    local src = balls[1]
    if src then
      for i = 1, 2 do
        local a = atan2(src.vy, src.vx) + (i == 1 and 0.55 or -0.55)
        local sp = math.max(ballSpeed(), 260)
        table.insert(balls, makeBall(src.x, src.y, math.cos(a) * sp, math.sin(a) * sp))
      end
    end
  elseif p.kind == "wide" then
    paddle.wideTimer = 12
    paddle.w = paddle.baseW * 1.55
  elseif p.kind == "slow" then
    slowTimer = 8
  elseif p.kind == "life" then
    G.lives = math.min(5, G.lives + 1)
  end
end

local function breakBrick(br)
  br.dead = true
  local col = brickColor(br.maxhp)
  addParts(br.x + br.w / 2, br.y + br.h / 2, 10 + br.maxhp * 3, col, 240, 2.6)
  G.combo = math.min(9, G.combo + 1)
  G.comboTimer = 1.4
  local gain = 10 * br.maxhp * math.max(1, G.combo)
  G.score = G.score + gain
  if gain >= 40 then addFloat(br.x + br.w / 2, br.y, "+" .. gain, col) end
  maybeDropPower(br.x + br.w / 2, br.y + br.h / 2)
  shakeIt(3 + br.maxhp)
  sfx(br.maxhp >= 3 and SFX.brick2 or SFX.brick, 1 + G.combo * 0.03)
end

local function bricksLeft()
  for _, br in ipairs(bricks) do
    if not br.dead then return true end
  end
  return false
end

local function nextLevel()
  G.level = G.level + 1
  G.speedMul = math.min(1.75, 1 + 0.09 * (G.level - 1))
  G.flash = 1
  sfx(SFX.level)
  newLevel()
end

local function loseLife()
  G.lives = G.lives - 1
  G.combo = 0
  sfx(SFX.lose)
  shakeIt(8)
  G.flash = 0.6
  if G.lives <= 0 then
    G.state = "gameover"
    if G.score > G.best then
      G.best = G.score
      pcall(function() love.filesystem.write("best.txt", tostring(G.best)) end)
    end
  else
    resetBall()
    G.banner = "LIFE LOST"
    G.bannerTimer = 1.1
  end
end

local function padJoystick()
  local list = love.joystick and love.joystick.getJoysticks and love.joystick.getJoysticks()
  return list and list[1] or nil
end

local function padAxis(name, raw)
  local j = padJoystick()
  if not j then return 0 end
  if j.isGamepad and j:isGamepad() then
    local ok, v = pcall(j.getGamepadAxis, j, name)
    if ok and type(v) == "number" then return v end
  end
  local ok2, axes = pcall(j.getAxes, j)
  if ok2 and axes and axes[raw] then return axes[raw] end
  return 0
end

local function padDown(name)
  local j = padJoystick()
  if not j then return false end
  if j.isGamepad and j:isGamepad() then
    local ok, v = pcall(j.isGamepadDown, j, name)
    if ok then return v == true end
  end
  return false
end

local function inputX()
  local x = 0
  if love.keyboard.isDown("left", "a") then x = x - 1 end
  if love.keyboard.isDown("right", "d") then x = x + 1 end
  if padDown("dpleft") then x = x - 1 end
  if padDown("dpright") then x = x + 1 end
  local ax = padAxis("leftx", 1)
  if math.abs(ax) > 0.18 then x = x + ax end
  return clamp(x, -1, 1)
end

local function confirmDown()
  return love.keyboard.isDown("space", "return", "z")
      or padDown("a") or padDown("y") or padDown("start")
end

local prevConfirm = false

local function updatePaddle(dt)
  local ax = inputX()
  paddle.x = clamp(paddle.x + ax * PADDLE_SPEED * dt, paddle.w / 2, VW - paddle.w / 2)
  if paddle.wideTimer > 0 then
    paddle.wideTimer = paddle.wideTimer - dt
    if paddle.wideTimer <= 0 then
      paddle.w = paddle.baseW
      paddle.wideTimer = 0
    end
  end
end

local function stepBall(b, dt)
  local speed = math.sqrt(b.vx * b.vx + b.vy * b.vy)
  if speed < 1 then return end
  local steps = math.max(1, math.ceil(speed * dt / 6))
  local sdt = dt / steps
  for _ = 1, steps do
    b.x = b.x + b.vx * sdt
    b.y = b.y + b.vy * sdt

    if b.x - b.r < 0 then b.x = b.r; b.vx = math.abs(b.vx); sfx(SFX.wall) end
    if b.x + b.r > VW then b.x = VW - b.r; b.vx = -math.abs(b.vx); sfx(SFX.wall) end
    if b.y - b.r < TOP then b.y = TOP + b.r; b.vy = math.abs(b.vy); sfx(SFX.wall) end
    if b.y - b.r > VH + 40 then b.dead = true; return end

    if b.vy > 0 and b.y + b.r > paddle.y and b.y - b.r < paddle.y + paddle.h then
      local half = paddle.w / 2
      if math.abs(b.x - paddle.x) < half + b.r then
        local rel = clamp((b.x - paddle.x) / half, -1, 1)
        local sp = clamp(speed * 1.015, 260, ballSpeed() * 1.15)
        local ang = rel * 1.05
        b.vx = math.sin(ang) * sp
        b.vy = -math.cos(ang) * sp
        b.y = paddle.y - b.r - 0.5
        G.combo = 0
        sfx(SFX.paddle, 1 + math.abs(rel) * 0.15)
        addParts(b.x, paddle.y, 4, PAL.paddle, 120, 1.8)
      end
    end

    for _, br in ipairs(bricks) do
      if not br.dead then
        local cx = clamp(b.x, br.x, br.x + br.w)
        local cy = clamp(b.y, br.y, br.y + br.h)
        local dx, dy = b.x - cx, b.y - cy
        if dx * dx + dy * dy <= b.r * b.r then
          local ox = (b.r + br.w / 2) - math.abs(b.x - (br.x + br.w / 2))
          local oy = (b.r + br.h / 2) - math.abs(b.y - (br.y + br.h / 2))
          if ox < oy then
            b.vx = -b.vx
            b.x = b.x + (b.x < br.x + br.w / 2 and -ox or ox)
          else
            b.vy = -b.vy
            b.y = b.y + (b.y < br.y + br.h / 2 and -oy or oy)
          end
          br.hp = br.hp - 1
          br.hit = 1
          if br.hp <= 0 then
            breakBrick(br)
          else
            addParts(b.x, b.y, 4, brickColor(br.hp), 150, 2)
            sfx(SFX.brick2, 1.1)
          end
          break
        end
      end
    end
  end
end

local function updateBalls(dt)
  for _, b in ipairs(balls) do
    if b.stuck then
      b.x = paddle.x
      b.y = paddle.y - 18
    else
      table.insert(b.trail, {x = b.x, y = b.y})
      if #b.trail > 10 then table.remove(b.trail, 1) end
      stepBall(b, dt)
      local sp = math.sqrt(b.vx * b.vx + b.vy * b.vy)
      if sp > 1 and math.abs(b.vy) < sp * 0.28 then
        local ang = atan2(b.vy, b.vx)
        local minY = sp * 0.28 * sign(b.vy == 0 and 1 or b.vy)
        local nx, ny = math.cos(ang), minY / sp
        local n = math.sqrt(nx * nx + ny * ny)
        b.vx, b.vy = nx / n * sp, ny / n * sp
      end
    end
  end

  local alive = {}
  for _, b in ipairs(balls) do
    if not b.dead then table.insert(alive, b) end
  end
  balls = alive
  if #balls == 0 then loseLife() end
end

local function updatePowers(dt)
  for i = #powers, 1, -1 do
    local p = powers[i]
    p.y = p.y + p.vy * dt
    p.t = p.t + dt
    if p.y > paddle.y - 6 and p.y < paddle.y + paddle.h + 10
       and math.abs(p.x - paddle.x) < paddle.w / 2 + p.w / 2 then
      applyPower(p)
      table.remove(powers, i)
    elseif p.y > VH + 30 then
      table.remove(powers, i)
    end
  end
end

local function updateParts(dt)
  for i = #parts, 1, -1 do
    local p = parts[i]
    p.life = p.life - dt
    if p.life <= 0 then
      table.remove(parts, i)
    else
      p.x = p.x + p.vx * dt
      p.y = p.y + p.vy * dt
      p.vx = p.vx * 0.94
      p.vy = p.vy * 0.94 + 120 * dt
    end
  end
  for i = #floats, 1, -1 do
    local f = floats[i]
    f.life = f.life - dt
    f.y = f.y - 28 * dt
    if f.life <= 0 then table.remove(floats, i) end
  end
end

function love.load()
  love.graphics.setDefaultFilter("nearest", "nearest")
  love.graphics.setBackgroundColor(PAL.bg)
  F.big = love.graphics.newFont(46)
  F.mid = love.graphics.newFont(24)
  F.small = love.graphics.newFont(15)
  F.tiny = love.graphics.newFont(12)
  love.math.setRandomSeed(os.time())
  initAudio()
  pcall(function()
    local s = love.filesystem.read("best.txt")
    if s then G.best = tonumber(s) or 0 end
  end)
  resetBall()
end

function love.keypressed(key)
  if key == "escape" then
    if G.state == "play" then G.state = "paused"
    elseif G.state == "paused" then G.state = "play"
    else love.event.quit() end
  end
end

function love.update(dt)
  dt = math.min(dt, 1 / 30)
  G.time = G.time + dt
  if G.shake > 0 then
    G.shake = math.max(0, G.shake - dt)
    G.shakeMag = G.shakeMag * 0.88
  end
  if G.flash > 0 then G.flash = math.max(0, G.flash - dt * 2.2) end
  if G.bannerTimer > 0 then G.bannerTimer = math.max(0, G.bannerTimer - dt) end

  local conf = confirmDown()
  local pressed = conf and not prevConfirm
  prevConfirm = conf

  if G.state == "title" then
    if pressed then startGame() end
    updateParts(dt)
    return
  end

  if G.state == "gameover" then
    if pressed then startGame() end
    updateParts(dt)
    return
  end

  if G.state == "paused" then
    if pressed then G.state = "play" end
    return
  end

  updatePaddle(dt)

  if G.comboTimer > 0 then
    G.comboTimer = G.comboTimer - dt
    if G.comboTimer <= 0 then G.combo = 0 end
  end
  if slowTimer > 0 then slowTimer = math.max(0, slowTimer - dt) end

  local stuck = false
  for _, b in ipairs(balls) do if b.stuck then stuck = true end end
  if stuck then stuckTimer = stuckTimer + dt else stuckTimer = 0 end
  if stuck and (pressed or (conf and stuckTimer > 0.25)) then
    stuckTimer = 0
    for _, b in ipairs(balls) do
      if b.stuck then
        b.stuck = false
        local sp = ballSpeed()
        local a = rnd(-0.45, 0.45)
        b.vx, b.vy = math.sin(a) * sp, -math.cos(a) * sp
        sfx(SFX.paddle)
      end
    end
  end

  updateBalls(dt)
  updatePowers(dt)
  updateParts(dt)

  for _, br in ipairs(bricks) do
    if br.hit > 0 then br.hit = math.max(0, br.hit - dt * 4) end
  end

  if G.state == "play" and not bricksLeft() then
    nextLevel()
  end
end

local function drawWorld()
  love.graphics.setColor(PAL.grid[1], PAL.grid[2], PAL.grid[3], 0.55)
  love.graphics.setLineWidth(1)
  for x = 0, VW, 32 do
    love.graphics.line(x, TOP, x, VH)
  end
  for y = TOP, VH, 32 do
    love.graphics.line(0, y, VW, y)
  end

  for _, br in ipairs(bricks) do
    if not br.dead then
      local c = brickColor(br.hp)
      local pulse = br.hit > 0 and br.hit * 0.6 or 0
      love.graphics.setColor(c[1], c[2], c[3], 0.20 + pulse * 0.4)
      love.graphics.rectangle("fill", br.x - 2, br.y - 2, br.w + 4, br.h + 4, 3, 3)
      love.graphics.setColor(c[1], c[2], c[3], 0.95)
      love.graphics.rectangle("fill", br.x, br.y, br.w, br.h, 2, 2)
      if br.maxhp > 1 then
        love.graphics.setColor(0.05, 0.06, 0.12, 0.85)
        love.graphics.rectangle("fill", br.x + 4, br.y + br.h - 5, (br.w - 8) * (br.hp / br.maxhp), 2)
      end
    end
  end

  if paddle.wideTimer > 0 then
    love.graphics.setColor(PAL.wide[1], PAL.wide[2], PAL.wide[3], 0.25)
    love.graphics.rectangle("fill", paddle.x - paddle.w / 2 - 3, paddle.y - 3, paddle.w + 6, paddle.h + 6, 6, 6)
  end
  love.graphics.setColor(PAL.paddle[1], PAL.paddle[2], PAL.paddle[3], 1)
  love.graphics.rectangle("fill", paddle.x - paddle.w / 2, paddle.y, paddle.w, paddle.h, 5, 5)
  love.graphics.setColor(PAL.paddle2[1], PAL.paddle2[2], PAL.paddle2[3], 0.9)
  love.graphics.rectangle("fill", paddle.x - paddle.w / 2 + 2, paddle.y + paddle.h - 4, paddle.w - 4, 3, 2, 2)

  love.graphics.setBlendMode("add")
  for _, b in ipairs(balls) do
    for i, t in ipairs(b.trail) do
      local a = (i / #b.trail) * 0.35
      love.graphics.setColor(0.5, 0.9, 1.0, a)
      love.graphics.circle("fill", t.x, t.y, b.r * (0.4 + 0.5 * i / #b.trail))
    end
    love.graphics.setColor(0.45, 0.85, 1.0, 0.35)
    love.graphics.circle("fill", b.x, b.y, b.r * 2.2)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.circle("fill", b.x, b.y, b.r)
  end

  for _, p in ipairs(parts) do
    local a = clamp(p.life / p.max, 0, 1)
    love.graphics.setColor(p.r, p.g, p.b, a)
    love.graphics.circle("fill", p.x, p.y, p.s * a + 0.5)
  end
  love.graphics.setBlendMode("alpha")

  for _, p in ipairs(powers) do
    local c = KIND_COL[p.kind] or PAL.text
    local bob = math.sin(p.t * 6) * 2
    love.graphics.setColor(c[1], c[2], c[3], 0.30)
    love.graphics.circle("fill", p.x, p.y + bob, p.w)
    love.graphics.setColor(c[1], c[2], c[3], 1)
    love.graphics.rectangle("line", p.x - p.w / 2, p.y - p.h / 2 + bob, p.w, p.h, 4, 4)
    love.graphics.setFont(F.tiny)
    local label = ({multi = "M", wide = "W", slow = "S", life = "+"})[p.kind] or "?"
    love.graphics.printf(label, p.x - p.w / 2, p.y - 8 + bob, p.w, "center")
  end

  for _, f in ipairs(floats) do
    local a = clamp(f.life / 0.9, 0, 1)
    love.graphics.setColor(f.col[1], f.col[2], f.col[3], a)
    love.graphics.setFont(F.small)
    love.graphics.printf(f.text, f.x - 40, f.y, 80, "center")
  end
end

local function drawHUD()
  love.graphics.setFont(F.small)
  love.graphics.setColor(PAL.text[1], PAL.text[2], PAL.text[3], 1)
  love.graphics.print("SCORE " .. G.score, 14, 18)
  love.graphics.setColor(PAL.dim[1], PAL.dim[2], PAL.dim[3], 1)
  love.graphics.print("BEST " .. G.best, 14, 38)
  love.graphics.printf("LEVEL " .. G.level, 0, 18, VW - 14, "right")

  love.graphics.setColor(PAL.life[1], PAL.life[2], PAL.life[3], 1)
  for i = 1, G.lives do
    love.graphics.circle("fill", VW - 22 - (i - 1) * 16, 44, 5)
  end

  if G.combo > 1 then
    love.graphics.setColor(PAL.hp3[1], PAL.hp3[2], PAL.hp3[3], clamp(G.comboTimer, 0, 1))
    love.graphics.printf("x" .. G.combo .. " COMBO", 0, TOP - 26, VW, "center")
  end

  if slowTimer > 0 then
    love.graphics.setColor(PAL.slow[1], PAL.slow[2], PAL.slow[3], 0.8)
    love.graphics.printf(string.format("SLOW %.1f", slowTimer), 0, TOP - 26, VW - 16, "right")
  end

  if G.bannerTimer > 0 and G.banner then
    local a = clamp(G.bannerTimer, 0, 1)
    love.graphics.setColor(PAL.paddle[1], PAL.paddle[2], PAL.paddle[3], a)
    love.graphics.setFont(F.mid)
    love.graphics.printf(G.banner, 0, VH / 2 - 60, VW, "center")
  end
end

local function drawTitle()
  love.graphics.setFont(F.big)
  love.graphics.setColor(PAL.paddle[1], PAL.paddle[2], PAL.paddle[3], 1)
  love.graphics.printf("NEON BREAKER", 0, 120, VW, "center")
  love.graphics.setFont(F.small)
  love.graphics.setColor(PAL.dim[1], PAL.dim[2], PAL.dim[3], 1)
  love.graphics.printf("D-PAD / LEFT STICK  move      A / START  launch", 0, 210, VW, "center")
  love.graphics.printf("Y  confirm      ESC  pause", 0, 232, VW, "center")
  love.graphics.printf("- catch powerups: M multi  W wide  S slow  + life -", 0, 264, VW, "center")
  love.graphics.setColor(PAL.text[1], PAL.text[2], PAL.text[3], 0.6 + 0.4 * math.sin(G.time * 4))
  love.graphics.setFont(F.mid)
  love.graphics.printf("PRESS A", 0, 330, VW, "center")
  if G.best > 0 then
    love.graphics.setFont(F.small)
    love.graphics.setColor(PAL.dim[1], PAL.dim[2], PAL.dim[3], 1)
    love.graphics.printf("BEST " .. G.best, 0, 392, VW, "center")
  end
end

local function drawGameOver()
  love.graphics.setFont(F.big)
  love.graphics.setColor(PAL.hp2[1], PAL.hp2[2], PAL.hp2[3], 1)
  love.graphics.printf("GAME OVER", 0, 140, VW, "center")
  love.graphics.setFont(F.mid)
  love.graphics.setColor(PAL.text[1], PAL.text[2], PAL.text[3], 1)
  love.graphics.printf("SCORE  " .. G.score, 0, 230, VW, "center")
  love.graphics.setColor(PAL.dim[1], PAL.dim[2], PAL.dim[3], 1)
  love.graphics.printf("BEST  " .. G.best, 0, 268, VW, "center")
  love.graphics.setColor(PAL.text[1], PAL.text[2], PAL.text[3], 0.6 + 0.4 * math.sin(G.time * 4))
  love.graphics.printf("PRESS A TO RETRY", 0, 340, VW, "center")
end

function love.draw()
  local w, h = love.graphics.getDimensions()
  local s = math.min(w / VW, h / VH)
  local ox = (w - VW * s) / 2
  local oy = (h - VH * s) / 2

  love.graphics.clear(PAL.bg)
  love.graphics.push()
  local sx, sy = 0, 0
  if G.shake > 0 then
    sx = rnd(-1, 1) * G.shakeMag
    sy = rnd(-1, 1) * G.shakeMag
  end
  love.graphics.translate(ox + sx, oy + sy)
  love.graphics.scale(s)

  if G.state == "title" then
    drawTitle()
  elseif G.state == "gameover" then
    drawWorld()
    love.graphics.setColor(0.02, 0.03, 0.07, 0.72)
    love.graphics.rectangle("fill", 0, 0, VW, VH)
    drawGameOver()
  else
    drawWorld()
    drawHUD()
    if G.state == "paused" then
      love.graphics.setColor(0.02, 0.03, 0.07, 0.72)
      love.graphics.rectangle("fill", 0, 0, VW, VH)
      love.graphics.setFont(F.mid)
      love.graphics.setColor(PAL.text[1], PAL.text[2], PAL.text[3], 1)
      love.graphics.printf("PAUSED", 0, VH / 2 - 20, VW, "center")
      love.graphics.setFont(F.small)
      love.graphics.setColor(PAL.dim[1], PAL.dim[2], PAL.dim[3], 1)
      love.graphics.printf("ESC / START to resume", 0, VH / 2 + 16, VW, "center")
    end
  end

  if G.flash > 0 then
    love.graphics.setColor(1, 1, 1, G.flash * 0.16)
    love.graphics.rectangle("fill", 0, 0, VW, VH)
  end

  love.graphics.pop()
end
