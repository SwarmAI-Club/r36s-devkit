-- Music - playlist player for the R36S (v2: ID3 tags, album art, shuffle/repeat/volume)
local rg = require("rg")

local DIR = os.getenv("RG_MUSIC_DIR") or "/roms/music"
local EXTS = { mp3 = true, ogg = true, wav = true, flac = true, m4a = true }

local files, idx = {}, 1
local src, playing, msg = nil, false, nil
local shuffle, repeatMode = false, 0      -- 0 off, 1 all, 2 one
local volume = 1.0
local art = nil
local tags = {}

---------------------------------------------------------------------
-- ID3 / UTF-16 helpers
---------------------------------------------------------------------
local function u16le(s)
  local out, i = {}, 1
  while i + 1 <= #s do
    local cp = s:byte(i) + s:byte(i + 1) * 256
    i = i + 2
    if cp >= 0xD800 and cp <= 0xDBFF and i + 1 <= #s then
      local cp2 = s:byte(i) + s:byte(i + 1) * 256
      i = i + 2
      cp = 0x10000 + (cp - 0xD800) * 0x400 + (cp2 - 0xDC00)
    end
    if cp < 0x80 then out[#out + 1] = string.char(cp)
    elseif cp < 0x800 then out[#out + 1] = string.char(0xC0 + math.floor(cp / 64), 0x80 + cp % 64)
    elseif cp < 0x10000 then
      out[#out + 1] = string.char(0xE0 + math.floor(cp / 4096), 0x80 + math.floor(cp / 64) % 64, 0x80 + cp % 64)
    else
      out[#out + 1] = string.char(0xF0 + math.floor(cp / 262144), 0x80 + math.floor(cp / 4096) % 64,
                                  0x80 + math.floor(cp / 64) % 64, 0x80 + cp % 64)
    end
  end
  return table.concat(out)
end

local function decodeText(body)
  if #body < 2 then return "" end
  local enc = body:byte(1)
  local raw = body:sub(2)
  local s
  if enc == 0 then s = raw
  elseif enc == 1 then s = u16le(raw)
  elseif enc == 2 then s = u16le(raw)          -- utf16be (approx)
  else s = raw end
  s = s:gsub("\0", "")
  return s
end

local function readTags(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local head = f:read(10)
  if not head or head:sub(1, 3) ~= "ID3" then f:close(); return nil end
  local ver = head:byte(4)
  local size = head:byte(7) * 2097152 + head:byte(8) * 16384 + head:byte(9) * 128 + head:byte(10)
  local data = f:read(size) or ""
  f:close()
  local t, pos = {}, 1
  while pos + 9 <= #data do
    local id = data:sub(pos, pos + 3)
    if not id:match("^[A-Z0-9]+$") then break end
    local b = { data:byte(pos + 4, pos + 7) }
    local sz
    if ver >= 4 then sz = b[1] * 2097152 + b[2] * 16384 + b[3] * 128 + b[4]
    else sz = b[1] * 16777216 + b[2] * 65536 + b[3] * 256 + b[4] end
    local body = data:sub(pos + 10, pos + 10 + sz - 1)
    if id == "TIT2" then t.title = decodeText(body)
    elseif id == "TPE1" then t.artist = decodeText(body)
    elseif id == "TALB" then t.album = decodeText(body)
    elseif id == "APIC" and not t.art then
      local enc = body:byte(1)
      local p = 2
      local mime = ""
      while p <= #body and body:byte(p) ~= 0 do mime = mime .. string.char(body:byte(p)); p = p + 1 end
      p = p + 1                                  -- skip mime null
      p = p + 1                                  -- picture type
      if enc == 1 or enc == 2 then
        while p + 1 <= #body and not (body:byte(p) == 0 and body:byte(p + 1) == 0) do p = p + 2 end
        p = p + 2
      else
        while p <= #body and body:byte(p) ~= 0 do p = p + 1 end
        p = p + 1
      end
      if p <= #body then t.art = { mime = mime, data = body:sub(p) } end
    end
    pos = pos + 10 + sz
  end
  return t
end

---------------------------------------------------------------------
-- Library
---------------------------------------------------------------------
local function listFiles()
  files = {}
  local p = io.popen('find "' .. DIR .. '" -maxdepth 3 -type f 2>/dev/null')
  if not p then return end
  for path in p:lines() do
    local ext = path:lower():match("%.([%w]+)$")
    if ext and EXTS[ext] then
      local rel = path:sub(#DIR + 2)
      files[#files + 1] = { path = path, rel = rel }
    end
  end
  p:close()
  table.sort(files, function(a, b) return a.rel:lower() < b.rel:lower() end)
end

local function displayName(entry)
  local t = entry.tags
  if t and (t.title or t.artist) then
    return (t.title or entry.rel) .. (t.artist and (" - " .. t.artist) or "")
  end
  return entry.rel:gsub("%.[^%.]+$", "")
end

---------------------------------------------------------------------
-- Playback
---------------------------------------------------------------------
local function stopTrack()
  if src then src:stop(); src = nil end
  playing = false
end

local function loadArt(entry)
  art = nil
  if entry and entry.tags and entry.tags.art then
    local ok, img = pcall(love.graphics.newImage,
      love.filesystem.newFileData(entry.tags.art.data, "art.img"))
    if ok then
      img:setFilter("linear", "linear")
      art = img
    end
  end
end

local function playTrack(i, autoplay)
  stopTrack()
  if #files == 0 then return end
  idx = ((i - 1) % #files) + 1
  local e = files[idx]
  e.tags = e.tags or readTags(e.path) or {}
  local f = io.open(e.path, "rb")
  if not f then msg = "cannot open " .. e.rel; return end
  local data = f:read("*a"); f:close()
  local ok, s = pcall(love.audio.newSource, love.filesystem.newFileData(data, "x"), "stream")
  if not ok then msg = "cannot decode " .. e.rel; return end
  src, msg = s, nil
  src:setVolume(volume)
  loadArt(e)
  if autoplay ~= false then src:play(); playing = true end
end

local function nextTrack(auto)
  if repeatMode == 2 and auto then playTrack(idx, true); return end
  if shuffle and #files > 1 then
    local n = idx
    while n == idx do n = math.random(#files) end
    playTrack(n, true)
  else
    playTrack(idx + 1, true)
  end
end

local function fmt(t)
  t = math.max(0, math.floor(t or 0))
  return string.format("%d:%02d", math.floor(t / 60), t % 60)
end

function love.load()
  rg.init({ title = "Music" })
  math.randomseed(os.time())
  local s = rg.load("music", { volume = 1.0, shuffle = false, ["repeat"] = 0 })
  volume, shuffle, repeatMode = s.volume or 1.0, s.shuffle == true, s["repeat"] or 0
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
  if rg.pressed("x") then shuffle = not shuffle; rg.save({ volume = volume, shuffle = shuffle, ["repeat"] = repeatMode }, "music") end
  if rg.pressed("y") then repeatMode = (repeatMode + 1) % 3; rg.save({ volume = volume, shuffle = shuffle, ["repeat"] = repeatMode }, "music") end
  if rg.btn("l2") then volume = math.max(0, volume - dt * 0.6); if src then src:setVolume(volume) end end
  if rg.btn("r2") then volume = math.min(1, volume + dt * 0.6); if src then src:setVolume(volume) end end

  if src and playing then
    local pos, dur = src:tell("seconds"), src:getDuration()
    if dur and dur > 0 and pos >= dur - 0.2 then nextTrack(true) end
    if rg.btn("left") then src:seek(math.max(0, pos - 5)) end
    if rg.btn("right") then src:seek(math.min(dur or pos, pos + 5)) end
  end
  if rg.pressed("start") then
    rg.save({ volume = volume, shuffle = shuffle, ["repeat"] = repeatMode }, "music")
    love.event.quit()
  end
  rg.update()
end

function love.draw()
  rg.begin()
  rg.clear(2)

  rg.text("MUSIC", 6, 4, { color = 8, scale = 2 })
  rg.textAuto((shuffle and "SHUF " or "") .. (repeatMode == 0 and "RPT-OFF" or (repeatMode == 1 and "RPT-ALL" or "RPT-1")),
    rg.W - 6, 4, { color = 11, align = "right" })

  if #files == 0 then
    rg.text("NO MUSIC FILES", rg.W / 2, 110, { color = 9, align = "center" })
    rg.text("PUT FILES IN /roms/music", rg.W / 2, 124, { color = 7, align = "center" })
  else
    local e = files[idx]
    e.tags = e.tags or readTags(e.path) or {}
    local t = e.tags

    -- album art or placeholder
    local ax, ay, asz = 10, 30, 72
    if art then
      local iw, ih = art:getDimensions()
      local s = math.min(asz / iw, asz / ih)
      love.graphics.setColor(1, 1, 1, 1)
      love.graphics.draw(art, ax + (asz - iw * s) / 2, ay + (asz - ih * s) / 2, 0, s, s)
    else
      rg.rectFill(ax, ay, asz, asz, 1)
      rg.rect(ax, ay, asz, asz, 6)
      rg.circleFill(ax + asz * 0.38, ay + asz * 0.35, 9, 12)
      rg.rectFill(ax + asz * 0.38 + 7, ay + asz * 0.2, 4, asz * 0.45, 12)
    end

    local tx = ax + asz + 8
    local title = t.title or e.rel:gsub("%.[^%.]+$", "")
    rg.textAuto(rg.trunc(title, rg.W - tx - 8, { size = 14 }), tx, ay + 4, { size = 14, color = playing and 12 or 7 })
    if t.artist then rg.textAuto(rg.trunc(t.artist, rg.W - tx - 8, { size = 10 }), tx, ay + 24, { size = 10, color = 6 }) end
    if t.album then rg.textAuto(rg.trunc(t.album, rg.W - tx - 8, { size = 10 }), tx, ay + 38, { size = 10, color = 6 }) end

    -- progress
    local pos = src and src:tell("seconds") or 0
    local dur = (src and src:getDuration()) or 0
    local bx, by, bw = 10, 112, rg.W - 20
    rg.rectFill(bx, by, bw, 6, 1)
    if dur > 0 then rg.rectFill(bx, by, math.floor(bw * (pos / dur)), 6, 11) end
    rg.text(fmt(pos), bx, by + 8, { color = 7 })
    rg.text(fmt(dur), bx + bw, by + 8, { color = 7, align = "right" })
    rg.text("VOL " .. math.floor(volume * 100) .. "%", rg.W / 2, by + 8, { color = 6, align = "center" })

    -- list
    local first = math.max(1, math.min(idx - 2, #files - 4))
    for i = first, math.min(#files, first + 4) do
      local y = 136 + (i - first) * 13
      local name = rg.trunc(displayName(files[i]), 280, { size = 10 })
      rg.textAuto((i == idx and "> " or "  ") .. name, 8, y, { size = 10, color = i == idx and 11 or 6 })
    end
    if msg then rg.textAuto(msg, 8, 214, { size = 10, color = 9 }) end
  end

  rg.rectFill(0, rg.H - 10, rg.W, 10, 1)
  rg.text("A PLAY  B STOP  L/R SEEK  X  Y  START", rg.W / 2, rg.H - 9, { color = 7, align = "center" })
  rg.finish()
end

function love.keypressed(k)
  if k == "escape" then love.event.quit() end
end
