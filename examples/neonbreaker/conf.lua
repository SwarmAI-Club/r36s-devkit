function love.conf(t)
  t.identity = "neonbreaker"
  t.version = "11.0"
  t.window.title = "Neon Breaker"
  t.window.width = 640
  t.window.height = 480
  t.window.vsync = 1
  t.window.resizable = false
  t.window.msaa = 0
  t.modules.physics = false
  t.modules.video = false
  t.modules.touch = false
end
