-- Talking Me: Step 0 prototype in LÖVE 11.5 (handover §2 instruction, §5.10 step 0).
-- Proves the parts LÖVE has to carry on his phone: mic + voice detection, the +6 semitone "cute voice"
-- played back by the talking face (shader, blinks, lip-sync), and Arabic text. Shows the timing numbers
-- the acceptance test needs. Nothing is saved or sent anywhere.
--   love .                 normal run
--   love . --selftest      headless check: feeds a voice clip as a fake mic, writes selftest.json + a screenshot
love.filesystem.setRequirePath("lib/?.lua;face/?.lua;?.lua;" .. love.filesystem.getRequirePath())

local Recorder = require("recorder")
local Face = require("face")
local sfx = require("sfx")
local arabic = require("arabic")
local content = require("content")

local VERSION = "LÖVE prototype 0.1 (2026-11-29)"
local SEMIS = {0, 4, 6, 8}
local S = {semis = 6, status = "starting", lang = "en", last = nil, playing = nil, buttons = {}, wordIdx = 1}
local selftest = nil
local fonts = {}

local function font(size)
  if not fonts[size] then
    local f = love.graphics.newFont("assets/fonts/Nunito-ExtraBold.ttf", size)
    f:setFallbacks(love.graphics.newFont("assets/fonts/NotoSansArabic-Bold.ttf", size))
    fonts[size] = f
  end
  return fonts[size]
end

local function say(s) return arabic.isArabic(s) and arabic.visual(s) or s end

local function playSound(sd, kind)
  if S.playing and S.playing.src then S.playing.src:stop() end
  local src = love.audio.newSource(sd, "static")
  if kind == "voice" then src:setPitch(S.last.r) end
  S.rec:pause()
  src:play()
  S.playing = {src = src, sd = sd, kind = kind, sr = sd:getSampleRate()}
  return src
end

local function onUtterance(samples, sr, atMs)
  local src, sd, r, procMs = Recorder.makeCute(samples, sr, S.semis, S.rec.v.noiseRaw)
  S.last = {samples = samples, sd = sd, r = r, procMs = procMs, dur = #samples / sr, semis = S.semis,
            decidedAt = atMs}
  playSound(sd, "voice")
  -- the VAD waits 0.8 s of quiet before it decides he has finished; then processing; then sound starts
  S.last.afterStopMs = 800 + (love.timer.getTime() * 1000 - atMs)
  S.status = "talk"
  if selftest then selftest.utterance = S.last end
end

function love.load(args)
  for _, a in ipairs(args or {}) do if a == "--selftest" then selftest = {t = 0, maxOpen = 0} end end
  love.graphics.setBackgroundColor(1.0, 0.97, 0.90)
  sfx.load()
  local img, marks = Face.demoImage(768)
  S.face = Face.new(img, marks)
  local fake = nil
  if selftest then
    -- 1.6 s quiet room, then the pack's own "apple" clip as if he said it, then 1.5 s quiet
    local clip = love.sound.newSoundData("assets/test/apple.mp3")
    local sr = clip:getSampleRate(); local ch = clip:getChannelCount()
    local pre, post = math.floor(1.6 * sr), math.floor(1.5 * sr)
    local n = clip:getSampleCount()
    fake = love.sound.newSoundData(pre + n + post, sr, 16, 1)
    love.math.setRandomSeed(7)
    for i = 0, pre + n + post - 1 do
      local v = (love.math.random() * 2 - 1) * 0.002
      local k = i - pre
      if k >= 0 and k < n then
        local s = 0; for c = 1, ch do s = s + clip:getSample(k, c) end
        v = v + 0.5 * s / ch
      end
      fake:setSample(i, v)
    end
  end
  S.rec = Recorder.new(fake)
  S.rec.onUtterance = onUtterance
  S.rec:start()
  S.status = S.rec.err and "nomic" or "listen"
end

function love.update(dt)
  dt = math.min(dt, 0.1)
  S.rec:update(dt)
  local level, wide = nil, 0
  local p = S.playing
  if p then
    if p.src:isPlaying() then
      local pos = p.src:tell("samples")
      level, wide = Face.measure(p.sd, pos, p.sr)
    else
      S.playing = nil; S.rec:resume()
      if S.status == "talk" or S.status == "giggle" or S.status == "tone" then S.status = "listen" end
    end
  elseif S.rec.v.state == "record" and S.status == "listen" then S.status = "record"
  elseif S.rec.v.state == "listen" and S.status == "record" then S.status = "listen" end
  S.face:update(dt, level, wide)
  if selftest then
    selftest.t = selftest.t + dt
    if S.playing and S.playing.kind == "voice" and S.face.open > selftest.maxOpen then
      selftest.maxOpen = S.face.open
      if S.face.open > 0.5 and not selftest.shot then
        selftest.shot = true
        love.graphics.captureScreenshot("selftest-mouth-open.png")
      end
    end
    if selftest.t > 7.5 and not selftest.ar then
      selftest.ar = true; S.lang = "ar"; S.wordIdx = 5
    elseif selftest.t > 8 and not selftest.arShot then
      selftest.arShot = true; love.graphics.captureScreenshot("selftest-arabic.png")
    end
    if selftest.t > 9 then
      local u = selftest.utterance
      local res = {
        shaderCompiled = S.face.shaderOk, shaderError = S.face.shaderErr,
        utteranceDetected = u ~= nil, utteranceSeconds = u and u.dur, pitchRatio = u and u.r, semitones = u and u.semis,
        processingMs = u and u.procMs, mouthMaxOpen = selftest.maxOpen, blinks = S.face.blinks or 0,
        blocksPerSecond = S.rec:blocksPerSecond(), arabicSample = arabic.visual("الأرنب السريع"),
      }
      local parts = {}
      for k, v in pairs(res) do parts[#parts + 1] = string.format("%q: %s", k, type(v) == "string" and string.format("%q", v) or tostring(v)) end
      table.sort(parts)
      local json = "{\n  " .. table.concat(parts, ",\n  ") .. "\n}\n"
      love.filesystem.write("selftest.json", json)
      print(json); print("save dir: " .. love.filesystem.getSaveDirectory())
      love.event.quit(0)
    end
  end
end

local function button(id, x, y, w, h, label, on)
  S.buttons[#S.buttons + 1] = {id = id, x = x, y = y, w = w, h = h}
  love.graphics.setColor(on and {0.36, 0.62, 0.95} or {1, 1, 1})
  love.graphics.rectangle("fill", x, y, w, h, h * 0.35)
  love.graphics.setColor(0.2, 0.3, 0.5); love.graphics.setLineWidth(2)
  love.graphics.rectangle("line", x, y, w, h, h * 0.35)
  love.graphics.setColor(on and {1, 1, 1} or {0.15, 0.2, 0.35})
  local f = font(math.floor(h * 0.42)); love.graphics.setFont(f)
  love.graphics.printf(label, x, y + (h - f:getHeight()) / 2, w, "center")
end

local STATUS_TEXT = {listen = "Listening — say \"apple\"", record = "I hear you!", talk = "Playing your voice back",
  giggle = "Giggle!", tone = "Test tone", nomic = "No microphone (check permission)", starting = "Starting"}

function love.draw()
  local W, H = love.graphics.getDimensions()
  S.buttons = {}
  local pad = W * 0.04
  love.graphics.setColor(0.15, 0.2, 0.35); love.graphics.setFont(font(math.floor(W * 0.07)))
  local title = S.lang == "ar" and say("وجهي يتكلم") or "Talking Me"
  love.graphics.printf(title, 0, pad * 0.6, W, "center")
  -- face card
  local fy = pad * 0.6 + W * 0.14
  local fh = H * 0.40
  S.face:draw(pad, fy, W - 2 * pad, fh)
  -- status + level meter
  local y = fy + fh + pad * 0.6
  love.graphics.setFont(font(math.floor(W * 0.05)))
  love.graphics.setColor(0.15, 0.2, 0.35)
  love.graphics.printf(STATUS_TEXT[S.status] or S.status, 0, y, W, "center")
  y = y + W * 0.08
  local lvl = math.min(1, (S.rec.level or 0) * 12)
  for i = 1, 5 do
    love.graphics.setColor(lvl * 5 >= i and {0.30, 0.75, 0.45} or {0.85, 0.85, 0.85})
    local bw = W * 0.08
    love.graphics.rectangle("fill", W / 2 + (i - 3.5) * bw * 1.2 + bw * 0.1, y, bw, W * 0.035, 6)
  end
  y = y + W * 0.07
  -- word line (EN or AR), word by word
  local wrd = content.words[S.wordIdx]
  love.graphics.setFont(font(math.floor(W * 0.09))); love.graphics.setColor(0.2, 0.25, 0.45)
  love.graphics.printf(S.lang == "ar" and say(wrd.ar) or wrd.en, 0, y, W, "center")
  y = y + W * 0.13
  -- pitch buttons
  local bw = (W - 2 * pad - 3 * pad * 0.5) / 4; local bh = W * 0.11
  for i, s in ipairs(SEMIS) do
    button("semis" .. s, pad + (i - 1) * (bw + pad * 0.5), y, bw, bh, (s == 0 and "normal" or ("+" .. s)), S.semis == s)
  end
  y = y + bh + pad * 0.5
  local bw2 = (W - 2 * pad - 2 * pad * 0.5) / 3
  button("again", pad, y, bw2, bh, "Play again", false)
  button("tone", pad + bw2 + pad * 0.5, y, bw2, bh, "Test tone", false)
  button("lang", pad + 2 * (bw2 + pad * 0.5), y, bw2, bh, S.lang == "en" and say("عربي") or "English", false)
  y = y + bh + pad * 0.5
  -- numbers for the acceptance test
  love.graphics.setFont(font(math.floor(W * 0.028))); love.graphics.setColor(0.25, 0.3, 0.4)
  local L = S.last
  local lines = {
    string.format("Mic: %s   ·   %.1f blocks/s   ·   restarts %d", S.rec.name or "none", S.rec:blocksPerSecond(), S.rec.stats.restarts),
    L and string.format("Last: %.2f s heard  ·  +%d semitones (x%.3f)  ·  processed in %d ms", L.dur, L.semis, L.r, math.floor(L.procMs + 0.5))
      or "Last: nothing heard yet",
    L and string.format("Playback started %d ms after he stopped talking (goal: under 1000)", math.floor(L.afterStopMs + 0.5)) or "",
    string.format("Face shader: %s  ·  blinks %d", S.face.shaderOk and "ok" or ("FAILED " .. tostring(S.face.shaderErr):sub(1, 60)), S.face.blinks or 0),
    "Not in this build yet: word checking (Whisper), body tracking.",
    VERSION .. "  ·  nothing leaves the phone",
  }
  love.graphics.printf(table.concat(lines, "\n"), pad, y, W - 2 * pad, "left")
end

local function press(x, y)
  for _, b in ipairs(S.buttons) do
    if x >= b.x and x <= b.x + b.w and y >= b.y and y <= b.y + b.h then
      if b.id:sub(1, 5) == "semis" then S.semis = tonumber(b.id:sub(6))
        if S.last then local _, sd, r, ms = Recorder.makeCute(S.last.samples, Recorder.SR, S.semis, S.rec.v.noiseRaw)
          S.last.sd, S.last.r, S.last.procMs, S.last.semis = sd, r, ms, S.semis end
      elseif b.id == "again" and S.last then playSound(S.last.sd, "voice"); S.status = "talk"
      elseif b.id == "tone" then playSound(sfx.testTone, "tone"); S.status = "tone"
      elseif b.id == "lang" then S.lang = (S.lang == "en") and "ar" or "en" end
      return
    end
  end
  if S.face:hit(x, y) then
    playSound(sfx.giggle, "giggle"); S.status = "giggle"; S.face.wiggle = 1
    S.wordIdx = S.wordIdx % #content.words + 1
  end
end

function love.mousepressed(x, y) press(x, y) end
function love.keypressed(k) if k == "escape" then love.event.quit() end end
