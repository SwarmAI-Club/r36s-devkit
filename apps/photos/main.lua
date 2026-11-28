-- Photos - full-screen image viewer for the R36S
local rg = require("rg")

local DIR = os.getenv("RG_PHOTO_DIR") or "/roms/photos"
local EXTS = { jpg = true, jpeg = true, png = true, bmp = true, gif = true, webp = true }

local files, idx = {}, 1
local img, imgName, zoom = nil, nil, 0
local slideshow, timer, msg = false, 0, nil

local function listFiles()
  files = {}
  local p = io.popen('ls -1 "' .. DIR .. '" 2>/dev/null')
  if not p then return end
  for name in p:lines() do
    local ext = name:lower():match("%.([%w]+)$")
    if ext and EXTS[ext] then files[#files + 1] = name end
  end
  p:close()
  table.sort(files)
end

local function loadCurrent()
  img, imgName, zoom = nil, nil, 0
  if not files[idx] then return end
  local path = DIR .. "/" .. files[idx]
  local f = io.open(path, "rb")
  if not f then msg = "cannot open " .. files[idx]; return end
  local data = f:read("*a"); f:close()
  local ok, im = pcall(love.graphics.newImage, love.filesystem.newFileData(data, files[idx]))
  if ok then
    img, imgName = im, files[idx]
    img:setFilter("linear", "linear")
    msg = nil
  else
    msg = "unsupported: " .. files[idx]
  end
end

local function step(d)
  if #files == 0 then return end
  idx = ((idx - 1 + d) % #files) + 1
  loadCurrent()
end

function love.load()
  rg.init({ title = "Photos" })
  listFiles()
  loadCurrent()
end

function love.update(dt)
  if rg.pressed("left") then step(-1) end
  if rg.pressed("right") then step(1) end
  if rg.pressed("up") then zoom = (zoom + 1) % 3 end
  if rg.pressed("down") then zoom = (zoom + 2) % 3 end
  if rg.pressed("a") then slideshow = not slideshow; timer = 0 end
  if rg.pressed("start") then love.event.quit() end

  if slideshow and #files > 0 then
    timer = timer + dt
    if timer >= 4 then timer = 0; step(1) end
  end
  rg.update()
end

function love.draw()
  rg.begin()
  rg.clear(1)

  if img then
    local iw, ih = img:getDimensions()
    local s
    if zoom == 0 then s = math.min(rg.W / iw, rg.H / ih)
    elseif zoom == 1 then s = 1
    else s = 2 end
    local w, h = iw * s, ih * s
    love.graphics.setColor(1,1,1,1)
    love.graphics.draw(img, math.floor((rg.W - w) / 2), math.floor((rg.H - h) / 2), 0, s, s)
  else
    rg.text(msg or "NO IMAGES", rg.W / 2, rg.H / 2 - 4, { color = 9, align = "center" })
    rg.text("PUT FILES IN /roms/photos", rg.W / 2, rg.H / 2 + 8, { color = 7, align = "center", scale = 1 })
  end

  -- HUD
  if imgName then
    rg.rectFill(0, 0, rg.W, 10, 1)
    local nm = imgName; if #nm > 28 then nm = nm:sub(1, 25) .. "..." end
    rg.text(string.format("%d/%d %s", idx, #files, nm), 2, 1, { color = 8 })
    rg.text(zoom == 0 and "FIT" or (zoom .. "X"), rg.W - 2, 1, { color = 11, align = "right" })
  end
  rg.rectFill(0, rg.H - 10, rg.W, 10, 1)
  rg.text("<> NAV  U/D ZOOM  A SLIDE  START EXIT", rg.W / 2, rg.H - 9, { color = 7, align = "center" })

  rg.finish()
end

function love.keypressed(k)
  if k == "escape" then love.event.quit() end
end
