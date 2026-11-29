-- Ebook - text reader (.txt/.md, UTF-8 or GBK) with lazy pagination
local rg = require("rg")

local DIR = os.getenv("RG_EBOOK_DIR") or "/roms/ebooks"
local EXTS = { txt = true, md = true, log = true, srt = true, nfo = true }

local files, sel = {}, 0
local mode = "list"
local title = ""
local raw, rawLen = "", 0
local cjk = false
local lineH, ROWS, maxW = 8, 26, 312
local page = 1
local offsets = { 1 }         -- page -> byte offset
local curLines, curNext = {}, 1
local msg = nil

local function listFiles()
  files = {}
  local p = io.popen('find "' .. DIR .. '" -maxdepth 1 -type f 2>/dev/null')
  if not p then return end
  for path in p:lines() do
    local ext = path:lower():match("%.([%w]+)$")
    if ext and EXTS[ext] then
      files[#files + 1] = path
    end
  end
  p:close()
  table.sort(files, function(a, b) return a:lower() < b:lower() end)
end

local function baseName(path) return (path:match("([^/]+)$") or path) end

---------------------------------------------------------------------
-- pagination (wrap only the page you are on)
---------------------------------------------------------------------
local function charWidth(ch)
  if cjk then return rg.textWidthAuto(ch, { size = 13 }) end
  return 8
end

local function layout(from)
  local lines, i, n = {}, from, rawLen
  while #lines < ROWS and i <= n do
    local parts, w = {}, 0
    while i <= n do
      local b = raw:byte(i)
      if b == 10 then i = i + 1; break end          -- newline
      local len = rg.utf8len(b)
      local ch = raw:sub(i, i + len - 1)
      local cw = charWidth(ch)
      if w + cw > maxW and #parts > 0 then break end
      parts[#parts + 1] = ch
      w = w + cw
      i = i + len
    end
    lines[#lines + 1] = table.concat(parts)
  end
  return lines, i
end

local function gotoPage(n)
  if n < 1 then n = 1 end
  if n < page then
    -- jump back: rebuild from stored offsets if possible
    if offsets[n] then page = n else page = 1 end
  end
  if not offsets[page] then
    -- walk forward to the target
    while #offsets < page and offsets[#offsets] do
      local _, nxt = layout(offsets[#offsets])
      if nxt >= rawLen and #offsets < page then break end
      offsets[#offsets + 1] = nxt
    end
  end
  curLines, curNext = layout(offsets[page] or 1)
  offsets[page + 1] = curNext
end

local function totalPagesKnown()
  if rawLen == 0 then return 1 end
  local n = 1
  while offsets[n] and offsets[n] < rawLen do n = n + 1 end
  return (offsets[n] and offsets[n] >= rawLen) and n or nil
end

local function open(idx)
  local path = files[idx]
  if not path then return end
  local f = io.open(path, "rb")
  if not f then msg = "cannot open"; return end
  local data = f:read("*a"); f:close()
  if not data then msg = "empty"; return end
  raw = rg.toUtf8(data)
  rawLen = #raw
  title = rg.toUtf8(baseName(path))
  cjk = rg.hasNonAscii(raw) and rg.loadSystemFont(13) ~= nil
  if cjk then lineH, ROWS, maxW = 16, 12, 296
  else lineH, ROWS, maxW = 8, 26, 304 end
  offsets = { 1 }
  page = 1
  gotoPage(1)
  mode = "read"
  msg = nil
end

function love.load()
  rg.init({ title = "Ebook" })
  listFiles()
  if os.getenv("RG_EBOOK_OPEN") == "1" and #files > 0 then open(1) end
end

function love.update(dt)
  if mode == "list" then
    if #files > 0 then
      if rg.pressed("up") then sel = (sel - 1) % #files end
      if rg.pressed("down") then sel = (sel + 1) % #files end
      if rg.pressed("l1") then sel = math.max(0, sel - 9) end
      if rg.pressed("r1") then sel = math.min(#files - 1, sel + 9) end
      if rg.pressed("a") then open(sel + 1) end
    end
  else
    if rg.pressed("right") or rg.pressed("a") or rg.pressed("down") then gotoPage(page + 1) end
    if rg.pressed("left") or rg.pressed("up") then gotoPage(page - 1) end
    if rg.btn("r1") then gotoPage(page + 10) end
    if rg.btn("l1") then gotoPage(page - 10) end
    if rg.pressed("b") then mode = "list" end
  end
  if rg.pressed("start") then love.event.quit() end
  rg.update()
end

function love.draw()
  rg.begin()
  rg.clear(1)                       -- near-black background

  if mode == "list" then
    rg.rectFill(0, 0, rg.W, 22, 2)
    rg.text("EBOOKS", 8, 5, { color = 8, scale = 2 })
    rg.text(tostring(#files) .. " ITEMS", rg.W - 8, 8, { color = 7, align = "right" })

    if #files == 0 then
      rg.textAuto("NO TEXT FILES", rg.W / 2, 108, { color = 9, align = "center" })
      rg.text("PUT .txt FILES IN /roms/ebooks", rg.W / 2, 124, { color = 6, align = "center" })
    else
      local first = math.max(1, math.min(sel + 1 - 8, #files - 15))
      for i = first, math.min(#files, first + 15) do
        local y = 30 + (i - first) * 12
        local chosen = (i - 1 == sel)
        if chosen then rg.rectFill(0, y - 2, rg.W, 12, 2) end
        rg.textAuto((chosen and "> " or "  ") .. rg.trunc(rg.toUtf8(baseName(files[i])), 285, { size = 10 }),
          6, y, { size = 10, color = chosen and 11 or 7 })
      end
      local barY = rg.H - 18
      rg.rectFill(8, barY, rg.W - 16, 4, 2)
      if #files > 16 then
        rg.rectFill(8, barY, math.floor((rg.W - 16) * (sel + 1) / #files), 4, 12)
      end
    end
    rg.text("U/D SELECT   A OPEN   L1/R1 PAGE   START", rg.W / 2, rg.H - 9, { color = 6, align = "center" })
  else
    -- header
    rg.rectFill(0, 0, rg.W, 16, 2)
    rg.textAuto(rg.trunc(title, 230, { size = 10 }), 6, 3, { size = 10, color = 12 })
    local tp = totalPagesKnown()
    rg.text("P" .. page .. (tp and ("/" .. tp) or ""), rg.W - 6, 4, { color = 7, align = "right" })

    -- body
    local y = 22
    for i = 1, ROWS do
      local ln = curLines[i]
      if ln then
        if cjk then rg.textAuto(ln, 8, y, { size = 13, color = 7 })
        else rg.text(ln, 6, y, { color = 7 }) end
      end
      y = y + lineH
    end

    -- footer: progress + hint
    local py = rg.H - 14
    rg.rectFill(8, py, rg.W - 16, 3, 2)
    if rawLen > 0 then
      local prog = math.min(1, (offsets[page] or 1) / rawLen)
      rg.rectFill(8, py, math.floor((rg.W - 16) * prog), 3, 11)
    end
    rg.text("L/R PAGE  U/D LINE  B LIST", 8, rg.H - 10, { color = 6 })
    if msg then rg.textAuto(msg, rg.W - 8, rg.H - 10, { color = 9, align = "right" }) end
  end

  rg.finish()
end

function love.keypressed(k)
  if k == "escape" then love.event.quit() end
end
