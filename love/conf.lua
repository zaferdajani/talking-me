function love.conf(t)
  t.identity = "talkingme"
  t.version = "11.5"
  t.window.title = "Talking Me — LÖVE prototype"
  t.window.width = 720
  t.window.height = 1280
  t.window.highdpi = true
  t.window.resizable = true
  t.audio.mic = true                 -- Android asks for RECORD_AUDIO; iOS needs NSMicrophoneUsageDescription
  t.modules.joystick = false
  t.modules.physics = false
  t.modules.video = false
end
