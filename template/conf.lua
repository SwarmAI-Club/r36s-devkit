-- conf.lua - LÖVE configuration for your R36S game
function love.conf(t)
  t.identity = "mygame"          -- save folder name (love.filesystem)
  t.version = "11.4"
  t.window.title = "My R36S Game"
  t.window.width = 640           -- 320x240 canvas scaled 2x
  t.window.height = 480
  t.window.resizable = false
  t.window.vsync = 1
  t.modules.physics = false
  t.modules.video = false
  t.modules.touch = false
end
