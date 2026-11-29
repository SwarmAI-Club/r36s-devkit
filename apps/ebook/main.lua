-- Ebook - minimal text reader for the R36S (.txt / .md, UTF-8)
local rg = require("rg")

local DIR = os.getenv("RG_EBOOK_DIR") or "/roms/ebooks"
local EXTS = { txt = true, md = true, log = true, srt = true }

local COLS, ROWS = 40, 26          -- ascii mode: 8px font
local lineH, cjkMode = 8, false
local files, sel = {}, 0
local mode = "list"                -- list | read
local lines, page, title = {}, 1, ""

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

-- UTF-8 / CJK wrap: CJK glyph = 2 units, ascii = 1 unit
local function wrapUnits(text, maxUnits)
  local out = {}
  for para in (text .. "\n"):gmatch("(.-)\n") do
    para = para:gsub("\r", ""):gsub("\t", "  ")
    if para == "" then
      out[#out + 1] = ""
    else
      local line, units, i, n = {}, 0, 1, #para
      while i <= n do
        local b = para:byte(i)
        local len = rg.utf8len(b)
        local w = (b >= 0xE0) and 2 or 1
        if units + w > maxUnits then
          out[#out + 1] = table.concat(line); line = {}; units = 0
        end
        line[#line + 1] = para:sub(i, i + len - 1)
        units = units + w
        i = i + len
      end
      out[#out + 1] = table.concat(line)
    end
  end
  if #out == 0 then out[1] = "" end
  return out
end

local function wrap(text)
  local out = {}
  for para in (text .. "\n"):gmatch("(.-)\n") do
    para = para:gsub("\r", ""):gsub("\t", "    ")
    if para == "" then
      out[#out + 1] = ""
    else
      local line = ""
      for word in para:gmatch("%S+") do
        while #word > COLS do
          if #line > 0 then out[#out + 1] = line; line = "" end
          out[#out + 1] = word:sub(1, COLS)
          word = word:sub(COLS + 1)
        end
        if #line == 0 then line = word
        elseif #line + 1 + #word <= COLS then line = line .. " " .. word
        else out[#out + 1] = line; line = word end
      end
      out[#out + 1] = line
    end
  end
  if #out == 0 then out[1] = "(empty file)" end
  return out
end

local function open(idx)
  local name = files[idx]
  if not name then return end
  local f = io.open(DIR .. "/" .. name, "rb")
  if not f then return end
  local data = f:read("*a"); f:close()
  title = name
  cjkMode = rg.hasNonAscii(data) and rg.loadSystemFont(12) ~= nil
  if cjkMode then
    lineH = 14
    ROWS = 15
    lines = wrapUnits(data, 52)
  else
    lineH = 8
    ROWS = 26
    lines = wrap(data)
  end
  page = 1
  mode = "read"
end

local totalPages = function() return math.max(1, math.ceil(#lines / ROWS)) end
local function turn(d)
  page = rg.clamp(page + d, 1, totalPages())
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
      if rg.pressed("a") then open(sel + 1) end
    end
  else
    if rg.pressed("right") or rg.pressed("down") or rg.pressed("a") then turn(1) end
    if rg.pressed("left") or rg.pressed("up") or rg.pressed("l1") then turn(-1) end
    if rg.pressed("r1") then turn(5) end
    if rg.pressed("b") then mode = "list" end
  end
  if rg.pressed("start") then love.event.quit() end
  rg.update()
end

function love.draw()
  rg.begin()
  rg.clear(1)

  if mode == "list" then
    rg.text("EBOOKS", rg.W / 2, 8, { color = 8, align = "center", scale = 2, shadow = 1 })
    if #files == 0 then
      rg.text("NO TEXT FILES", rg.W / 2, 120, { color = 9, align = "center" })
      rg.text("PUT .txt IN /roms/ebooks", rg.W / 2, 134, { color = 7, align = "center" })
    else
      local first = math.max(0, math.min(sel - 9, #files - 18))
      for i = first + 1, math.min(#files, first + 18) do
        local y = 40 + (i - first - 1) * 10
        local s = rg.trunc(files[i], 280)
        rg.textAuto((i - 1 == sel and "> " or "  ") .. s, 8, y, { color = (i - 1 == sel) and 11 or 7 })
      end
    end
    rg.rectFill(0, rg.H - 10, rg.W, 10, 1)
    rg.text("U/D SELECT   A OPEN   START EXIT", rg.W / 2, rg.H - 9, { color = 7, align = "center" })
  else
    local head = rg.trunc(title, 250)
    rg.textAuto(head, 4, 1, { color = 12 })
    rg.text(page .. "/" .. totalPages(), rg.W - 4, 2, { color = 7, align = "right" })

    local startLine = (page - 1) * ROWS + 1
    for i = 0, ROWS - 1 do
      local ln = lines[startLine + i]
      if ln then
        if cjkMode then rg.textAuto(ln, 4, 12 + i * lineH, { size = 12, color = 6 })
        else rg.text(ln, 4, 12 + i * lineH, { color = 6 }) end
      end
    end
    rg.rectFill(0, rg.H - 10, rg.W, 10, 1)
    rg.text("L/R PAGE  U/D LINE  B LIST  START", rg.W / 2, rg.H - 9, { color = 7, align = "center" })
  end

  rg.finish()
end

function love.keypressed(k)
  if k == "escape" then love.event.quit() end
end
