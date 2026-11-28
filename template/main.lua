-- main.lua - minimal R36S game template
-- Run on PC:   love .            (inside a staged folder, see tools/run.sh)
-- Build:       tools/build.sh template mygame.love
-- Deploy:      tools/deploy.sh mygame.love

local rg = require("rg")

local player = { x = 152, y = 112, w = 16, h = 16, speed = 120 }

function love.load()
  -- fullscreen = nil -> auto (fullscreen on the handheld, windowed on a PC)
  rg.init({ title = "My R36S Game" })
end

function love.update(dt)
  rg.cam.update(dt)

  local dx, dy = 0, 0
  if rg.btn("left")  then dx = dx - 1 end
  if rg.btn("right") then dx = dx + 1 end
  if rg.btn("up")    then dy = dy - 1 end
  if rg.btn("down")  then dy = dy + 1 end

  -- analog stick (already dead-zoned) is added on top
  dx, dy = dx + rg.axisX, dy + rg.axisY
  local len = math.sqrt(dx * dx + dy * dy)
  if len > 1 then dx, dy = dx / len, dy / len end

  player.x = rg.clamp(player.x + dx * player.speed * dt, 0, rg.W - player.w)
  player.y = rg.clamp(player.y + dy * player.speed * dt, 0, rg.H - player.h)

  if rg.pressed("a") then rg.note("C5", 0.08, "square") end
  if rg.pressed("b") then rg.note("E4", 0.12, "tri") end

  rg.update()                       -- MUST be the last line of love.update
end

function love.draw()
  rg.begin()
  rg.clear(2)                       -- palette index 2 = navy

  rg.rectFill(player.x, player.y, player.w, player.h, 11)

  rg.text("HELLO R36S", rg.W / 2, 20, { color = 8, align = "center", shadow = 1 })
  rg.text("D-PAD / STICK TO MOVE", rg.W / 2, 34, { color = 7, align = "center" })
  rg.text("A / B TO BEEP", rg.W / 2, rg.H - 14, { color = 13, align = "center" })

  rg.finish()                       -- draw the canvas to the window
  rg.drawFps()
end

function love.keypressed(key)
  if key == "escape" then love.event.quit() end
end
