function love.conf(t)
  t.identity = "rg_ctest"
  t.version = "11.4"
  t.window.title = "Controller Test"
  t.window.width = 640
  t.window.height = 480
  t.window.resizable = false
  t.window.vsync = 1
  t.modules.physics = false
  t.modules.video = false
end
