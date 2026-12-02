function love.conf(t)
  t.identity = "gem-cultivation"
  t.appendidentity = false
  t.version = "11.5"
  t.console = false

  t.window.title = "Gem Cultivation"
  t.window.width = 1280
  t.window.height = 720
  t.window.resizable = true
  t.window.vsync = 1
  t.window.highdpi = true

  t.modules.joystick = false
  t.modules.physics = false
  t.modules.touch = true
end