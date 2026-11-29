-- mock_love.lua - minimal LÖVE API mock so games can be smoke-tested headlessly
-- (Lua 5.1 / 5.3 compatible). Not a renderer: every call is a no-op.

local MOCK = {
  pressed = {},          -- button name -> true
  axes = { leftx = 0, lefty = 0 },
  files = {},            -- love.filesystem in-memory files
  quit = false,
  frames = 0,
}

local function noop() end

local Canvas = {}
Canvas.__index = Canvas
function Canvas:setFilter() end
function Canvas:getDimensions() return 320, 240 end

local Image = {}
Image.__index = Image
function Image:setFilter() end
function Image:getDimensions() return 128, 64 end

local Source = {}
Source.__index = Source
function Source:stop() end
function Source:play() end
function Source:setPitch() end
function Source:setVolume() end
function Source:pause() end
function Source:tell() return 0 end
function Source:getDuration() return 10 end
function Source:seek() end
function Source:isPlaying() return false end

local SoundData = {}
SoundData.__index = SoundData
function SoundData:setSample() end

local NAME_MAP = { l1 = "leftshoulder", r1 = "rightshoulder", l2 = "triggerleft", r2 = "triggerright",
                   back = "back", start = "start" }
local Pad = {}
Pad.__index = Pad
function Pad:isGamepad() return true end
function Pad:isGamepadDown(b)
  for rgName, sdl in pairs(NAME_MAP) do
    if sdl == b and MOCK.pressed[rgName] then return true end
  end
  return MOCK.pressed[b] == true
end
function Pad:getGamepadAxis(a) return MOCK.axes[a] or 0 end
function Pad:getName() return "MOCK Gamepad" end

love = {}
MOCK.font = { getWidth = function(_, str) return #tostring(str or "") * 6 end }

love.system = { getOS = function() return "Linux" end }
love.window = {
  setTitle = noop, setMode = noop, setFullscreen = noop,
  getMode = function() return 640, 480 end,
}
love.timer = { getFPS = function() return 60 end, getTime = function() return os.clock() end,
               getDelta = function() return 1 / 60 end }
love.event = { quit = function() MOCK.quit = true end }
love.keyboard = { isDown = function() return false end }
love.mouse = { isDown = function() return false end }
love.joystick = {
  getJoysticks = function() return { setmetatable({}, Pad) } end,
  getGamepadMappings = function() return "" end,
}

love.graphics = {
  setDefaultFilter = noop, setCanvas = noop, setColor = noop, clear = noop,
  rectangle = noop, circle = noop, line = noop, points = noop, print = noop,
  push = noop, pop = noop, translate = noop, scale = noop, rotate = noop,
  draw = noop, setLineWidth = noop, getDimensions = function() return 640, 480 end,
  getWidth = function() return 640 end, getHeight = function() return 480 end,
  newCanvas = function() return setmetatable({}, Canvas) end,
  newImage = function() return setmetatable({}, Image) end,
  newQuad = function() return {} end,
  newFont = function() return { getWidth = function(_, str) return #tostring(str or "") * 6 end } end,
  setFont = noop,
  getFont = function() return MOCK.font end,
}

love.sound = { newSoundData = function() return setmetatable({}, SoundData) end }
love.audio = {
  newSource = function() return setmetatable({}, Source) end,
  play = noop, stop = noop, setVolume = noop,
}
love.filesystem = {
  getInfo = function(name)
    if MOCK.files[name] then return { type = "file" } end
    if name:match("%.png$") or name:match("%.lua$") then return { type = "file" } end
    return nil
  end,
  getDirectoryItems = function() return {} end,
  read = function(name) return MOCK.files[name] end,
  write = function(name, data) MOCK.files[name] = data return true end,
  exists = function(name) return MOCK.files[name] ~= nil end,
  createDirectory = noop,
}
love.filesystem.newFileData = function() return {} end
love.math = { random = math.random }
love.conf = nil

function MOCK.press(b) MOCK.pressed[b] = true end
function MOCK.release(b) MOCK.pressed[b] = nil end
function MOCK.releaseAll() MOCK.pressed = {} end

_G.MOCK = MOCK
return MOCK
