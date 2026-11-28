-- Music - playlist player for the R36S
local rg = require("rg")

local DIR = os.getenv("RG_MUSIC_DIR") or "/roms/music"
local EXTS = { mp3 = true, ogg = true, wav = true, flac = true }

local files, idx = {}, 1
local src, playing, msg = nil, false, nil
local started = 0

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

local function stopTrack()
  if src then src:stop(); src = nil end
  playing = false
end

local function playTrack(i, autoplay)
  stopTrack()
  if #files == 0 then return end
  idx = ((i - 1) % #files) + 1
  local f = io.open(DIR .. "/" .. files[idx], "rb")
  if not f then msg = "cannot open " .. files[idx]; return end
  local data = f:read("*a"); f:close()
  local ok, s = pcall(love.audio.newSource, love.filesystem.newFileData(data, files[idx]), "stream")
  if not ok then msg = "cannot decode " .. files[idx]; return end
  src, msg = s, nil
  if autoplay ~= false then src:play(); playing = true end
end

local function fmt(t)
  t = math.max(0, math.floor(t or 0))
  return string.format("%d:%02d", math.floor(t / 60), t % 60)
end

function love.load()
  rg.init({ title = "Music" })
  listFiles()
  if #files > 0 then playTrack(1, false) end
end

function love.update(dt)
  if rg.pressed("up") then playTrack(idx - 1, playing or true) end
  if rg.pressed("down") then playTrack(idx + 1, playing or true) end
  if rg.pressed("l1") then playTrack(idx - 1, true) end
  if rg.pressed("r1") then playTrack(idx + 1, true) end
  if rg.pressed("a") and src then
    if playing then src:pause(); playing = false else src:play(); playing = true end
  end
  if rg.pressed("b") then stopTrack() end
  if src and playing then
    local pos, dur = src:tell("seconds"), src:getDuration()
    if dur and dur > 0 and pos >= dur - 0.2 then playTrack(idx + 1, true) end
    if rg.btn("left") then src:seek(math.max(0, pos - 5)) end
    if rg.btn("right") then src:seek(math.min(dur or pos, pos + 5)) end
  end
  if rg.pressed("start") then love.event.quit() end
  rg.update()
end

function love.draw()
  rg.begin()
  rg.clear(2)

  rg.text("MUSIC", rg.W / 2, 8, { color = 8, align = "center", scale = 2, shadow = 1 })

  if #files == 0 then
    rg.text("NO MUSIC FILES", rg.W / 2, 120, { color = 9, align = "center" })
    rg.text("PUT .mp3 IN /roms/music", rg.W / 2, 134, { color = 7, align = "center" })
  else
    local title = files[idx] or ""
    if #title > 38 then title = title:sub(1, 35) .. "..." end
    rg.text(title, rg.W / 2, 70, { color = playing and 12 or 7, align = "center", shadow = 1 })

    local pos = src and src:tell("seconds") or 0
    local dur = (src and src:getDuration()) or 0
    local bx, by, bw = 20, 120, rg.W - 40
    rg.rectFill(bx, by, bw, 6, 1)
    if dur > 0 then rg.rectFill(bx, by, math.floor(bw * (pos / dur)), 6, 11) end

    rg.text(fmt(pos), bx, by + 10, { color = 7 })
    rg.text(fmt(dur), bx + bw, by + 10, { color = 7, align = "right" })

    for i = math.max(1, idx - 3), math.min(#files, idx + 3) do
      local y = 160 + (i - math.max(1, idx - 3)) * 10
      local s = files[i]
      if #s > 38 then s = s:sub(1, 35) .. "..." end
      rg.text((i == idx and "> " or "  ") .. s, 8, y, { color = i == idx and 11 or 7 })
    end
    if msg then rg.text(msg, rg.W / 2, 220, { color = 9, align = "center" }) end
  end

  rg.rectFill(0, rg.H - 10, rg.W, 10, 1)
  rg.text("A PLAY  B STOP  U/D TRACK  L/R SEEK", rg.W / 2, rg.H - 9, { color = 7, align = "center" })
  rg.finish()
end

function love.keypressed(k)
  if k == "escape" then love.event.quit() end
end
