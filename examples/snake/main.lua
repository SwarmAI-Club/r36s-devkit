-- Snake - reference game for the R36S retro game kit
-- 40x30 grid of 8px cells = 320x240
local rg = require("rg")

local CELL = 8
local COLS, ROWS = 40, 30
local STEP = 0.12

local snake, dir, nextDir, food, timer, score, best, dead

local function cellFree(cx, cy)
  for _, s in ipairs(snake) do
    if s.x == cx and s.y == cy then return false end
  end
  return true
end

local function placeFood()
  repeat
    food = { x = math.random(COLS), y = math.random(ROWS) }
  until cellFree(food.x, food.y)
end

local function reset()
  snake = { { x = 20, y = 15 }, { x = 19, y = 15 }, { x = 18, y = 15 } }
  dir, nextDir = { x = 1, y = 0 }, { x = 1, y = 0 }
  timer, score, dead = 0, 0, false
  placeFood()
end

function love.load()
  rg.init({ title = "Snake" })
  math.randomseed(os.time())
  best = (rg.load("best", { value = 0 })).value
  reset()
end

local function turn(x, y)
  if #snake > 1 and dir.x == -x and dir.y == -y then return end
  nextDir = { x = x, y = y }
end

function love.update(dt)
  if dead then
    if rg.pressed("start") or rg.pressed("a") then reset() end
    rg.update()
    return
  end

  if rg.pressed("left")  then turn(-1, 0) end
  if rg.pressed("right") then turn(1, 0) end
  if rg.pressed("up")    then turn(0, -1) end
  if rg.pressed("down")  then turn(0, 1) end
  if rg.axisX > 0.5 and dir.y ~= 0 then turn(1, 0) end
  if rg.axisX < -0.5 and dir.y ~= 0 then turn(-1, 0) end
  if rg.axisY > 0.5 and dir.x ~= 0 then turn(0, 1) end
  if rg.axisY < -0.5 and dir.x ~= 0 then turn(0, -1) end

  timer = timer + dt
  if timer >= STEP then
    timer = timer - STEP
    dir = nextDir
    local head = snake[1]
    local nx, ny = head.x + dir.x, head.y + dir.y

    local hitWall = nx < 1 or nx > COLS or ny < 1 or ny > ROWS
    local hitSelf = false
    for i = 1, #snake - 1 do
      if snake[i].x == nx and snake[i].y == ny then hitSelf = true end
    end
    if hitWall or hitSelf then
      dead = true
      if score > best then
        best = score
        rg.save({ value = best }, "best")
      end
      rg.play(300, 0.35, "saw", 0.4, 1)
      rg.play(180, 0.45, "square", 0.3, 0.8)
    else
      table.insert(snake, 1, { x = nx, y = ny })
      if nx == food.x and ny == food.y then
        score = score + 1
        rg.note("E5", 0.07, "square", 0.35)
        rg.note("B5", 0.07, "square", 0.3)
        placeFood()
      else
        table.remove(snake)
      end
    end
  end

  rg.update()
end

function love.draw()
  rg.begin()
  rg.clear(0)

  for y = 1, ROWS do
    for x = 1, COLS do
      if (x + y) % 2 == 0 then rg.rectFill((x - 1) * CELL, (y - 1) * CELL, CELL, CELL, 2)
      else rg.rectFill((x - 1) * CELL, (y - 1) * CELL, CELL, CELL, 1) end
    end
  end

  rg.rectFill((food.x - 1) * CELL + 1, (food.y - 1) * CELL + 1, CELL - 2, CELL - 2, 9)

  for i = #snake, 1, -1 do
    local s = snake[i]
    rg.rectFill((s.x - 1) * CELL, (s.y - 1) * CELL, CELL - 1, CELL - 1, i == 1 and 12 or 4)
  end

  rg.text("SCORE " .. score, 4, 4, { color = 8, shadow = 1 })
  rg.text("BEST " .. best, rg.W - 4, 4, { color = 7, shadow = 1, align = "right" })

  if dead then
    rg.rectFill(60, 90, 200, 60, 1)
    rg.rect(58, 88, 204, 64, 8)
    rg.text("GAME OVER", rg.W / 2, 100, { color = 9, align = "center", shadow = 1 })
    rg.text("START TO RETRY", rg.W / 2, 126, { color = 7, align = "center" })
  end

  rg.finish()
end

function love.keypressed(key)
  if key == "escape" then love.event.quit() end
end
