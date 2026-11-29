-- Talking Me: Step 0 prototype in LÖVE 11.5 (handover §2 instruction, §5.10 step 0).
-- The Repeat -> Words screen, in the same look as the live web game, on top of the parts LÖVE has to
-- carry on his phone: mic + voice detection, the +6 semitone "cute voice" played by the talking face
-- (shader, blinks, lip-sync), and Arabic. The test numbers live behind the grown-ups ⚙ (hold 1 s).
-- Nothing is saved or sent anywhere.
--   love .                 normal run (desktop: drop a photo on the window to use it as the face)
--   love . --selftest      headless check: feeds a voice clip as a fake mic, writes selftest.json + screenshots
love.filesystem.setRequirePath("lib/?.lua;face/?.lua;?.lua;" .. love.filesystem.getRequirePath())

local Recorder = require("recorder")
local Face = require("face")
local sfx = require("sfx")
local arabic = require("arabic")
local content = require("content")
local U = require("ui")
local C = U.C

local VERSION = "LÖVE prototype 0.2 (2026-11-29)"
local SEMIS = {0, 4, 6, 8}
local S = {semis = 6, status = "starting", lang = "en", last = nil, playing = nil, buttons = {}, wordIdx = 5,
           stars = 0, t = 0, grown = false, holdT = nil, shake = 0, sel = nil, pop = 0}
local selftest = nil

local L = {
  en = {repeat_ = "Repeat", turn = "Your turn!", listen = "I'm listening…", hear = "I hear you!", talk = "That's you!",
        giggle = "Hee hee!", nomic = "No microphone", hold = "hold"},
  ar = {repeat_ = "كرر", turn = "دورك!", listen = "أنا أسمعك…", hear = "أسمعك!", talk = "هذا أنت!",
        giggle = "هههه!", nomic = "لا يوجد ميكروفون", hold = "اضغط"},
}
local function say(s) return arabic.isArabic(s) and arabic.visual(s) or s end
local function tr(k) return say(L[S.lang][k]) end
local function word(i) local w = content.words[i]; return S.lang == "ar" and say(w.ar) or w.en end

-- the card's three picture choices: the target plus two others
local function choices()
  local n = #content.words; local i = S.wordIdx
  local a, b = (i + 4) % n + 1, (i + 10) % n + 1
  local order = {{a, i, b}, {i, b, a}, {b, a, i}}
  return order[i % 3 + 1]
end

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
  local _, sd, r, procMs = Recorder.makeCute(samples, sr, S.semis, S.rec.v.noiseRaw)
  S.last = {samples = samples, sd = sd, r = r, procMs = procMs, dur = #samples / sr, semis = S.semis}
  playSound(sd, "voice")
  -- the VAD waits 0.8 s of quiet before it decides he has finished; then processing; then sound starts
  S.last.afterStopMs = 800 + (love.timer.getTime() * 1000 - atMs)
  S.status = "talk"; S.stars = S.stars + 1; S.pop = 1
  if selftest then selftest.utterance = S.last end
end

function love.load(args)
  for _, a in ipairs(args or {}) do if a == "--selftest" then selftest = {t = 0, maxOpen = 0} end end
  sfx.load()
  local img, marks = Face.demoImage(768)
  S.face = Face.new(img, marks)
  local fake = nil
  if selftest then
    -- 1.6 s quiet room, then the pack's own "apple" clip as if he said it, then quiet
    local clip = love.sound.newSoundData("assets/test/apple.mp3")
    local sr = clip:getSampleRate(); local ch = clip:getChannelCount()
    local pre, post = math.floor(1.6 * sr), math.floor(1.5 * sr)
    local n = clip:getSampleCount()
    fake = love.sound.newSoundData(pre + n + post, sr, 16, 1)
    love.math.setRandomSeed(7)
    for i = 0, pre + n + post - 1 do
      local v = (love.math.random() * 2 - 1) * 0.002
      local k = i - pre
      if k >= 0 and k < n then local s = 0; for c = 1, ch do s = s + clip:getSample(k, c) end; v = v + 0.5 * s / ch end
      fake:setSample(i, v)
    end
  end
  S.rec = Recorder.new(fake)
  S.rec.onUtterance = onUtterance
  S.rec:start()
  S.status = S.rec.err and "nomic" or "listen"
end

-- desktop: drop his photo on the window; the face uses the default 4 dots until "Fix mouth" exists
function love.filedropped(file)
  local ok, data = pcall(love.image.newImageData, file)
  if ok then
    S.face = Face.new(love.graphics.newImage(data), {e1 = {0.39, 0.40}, e2 = {0.61, 0.40}, m1 = {0.43, 0.62}, m2 = {0.57, 0.62}})
  end
end

local function writeSelftest()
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
end

function love.update(dt)
  dt = math.min(dt, 0.1)
  S.t = S.t + dt
  S.rec:update(dt)
  local level, wide = nil, 0
  local p = S.playing
  if p then
    if p.src:isPlaying() then level, wide = Face.measure(p.sd, p.src:tell("samples"), p.sr)
    else
      S.playing = nil; S.rec:resume()
      if S.status ~= "nomic" then S.status = "listen" end
    end
  elseif S.rec.v.state == "record" and S.status == "listen" then S.status = "record"
  elseif S.rec.v.state == "listen" and S.status == "record" then S.status = "listen" end
  if not (p and (p.kind == "voice" or p.kind == "giggle" or p.kind == "tone")) then level = nil end
  S.face:update(dt, level, wide)
  S.shake = math.max(0, S.shake - dt * 2.5); S.pop = math.max(0, S.pop - dt * 1.5)
  if S.holdT and not S.grown and S.t - S.holdT >= 1 then S.grown = true; S.holdT = nil end
  if selftest then
    selftest.t = selftest.t + dt
    if S.playing and S.playing.kind == "voice" and S.face.open > selftest.maxOpen then
      selftest.maxOpen = S.face.open
      if S.face.open > 0.8 and not selftest.shot then selftest.shot = true; love.graphics.captureScreenshot("selftest-mouth-open.png") end
    end
    local st = selftest.t
    if st > 6.5 and not selftest.ar then selftest.ar = true; S.lang = "ar"; S.wordIdx = 2
    elseif st > 7.0 and not selftest.arShot then selftest.arShot = true; love.graphics.captureScreenshot("selftest-arabic.png")
    elseif st > 7.5 and not selftest.gr then selftest.gr = true; S.lang = "en"; S.grown = true
    elseif st > 8.0 and not selftest.grShot then selftest.grShot = true; love.graphics.captureScreenshot("selftest-grownups.png")
    elseif st > 8.6 and not selftest.done then selftest.done = true; writeSelftest(); love.event.quit(0) end
  end
end

local function hit(id, x, y, w, h) S.buttons[#S.buttons + 1] = {id = id, x = x, y = y, w = w, h = h} end

local function drawGrownups(W, H)
  love.graphics.setColor(0.15, 0.18, 0.30, 0.45); love.graphics.rectangle("fill", 0, 0, W, H)
  local pad = W * 0.06; local x, y, w = pad, H * 0.16, W - 2 * pad
  U.box(x, y, w, H * 0.66, W * 0.05)
  U.text("Grown-ups", x, y + W * 0.04, w, W * 0.065, C.ink)
  local yy = y + W * 0.15
  U.text("Voice", x + pad * 0.6, yy, w, W * 0.04, C.inkSoft, "left"); yy = yy + W * 0.06
  local bw = (w - pad * 1.2 - 3 * W * 0.02) / 4; local bh = W * 0.1
  local names = {[0] = "normal", [4] = "high", [6] = "funny", [8] = "chipmunk"}
  for i, s in ipairs(SEMIS) do
    local bx = x + pad * 0.6 + (i - 1) * (bw + W * 0.02); local on = S.semis == s
    U.pill(bx, yy, bw, bh, on and C.green or {0.93, 0.94, 1.0})
    U.text(names[s], bx, yy + bh * 0.26, bw, W * 0.034, on and {1, 1, 1} or C.ink)
    hit("semis" .. s, bx, yy, bw, bh)
  end
  yy = yy + bh + W * 0.06
  local b2 = (w - pad * 1.2 - W * 0.04) / 3
  local items = {{"tone", "Test tone"}, {"lang", S.lang == "en" and say("عربي") or "English"}, {"close", "Back to play"}}
  for i, it in ipairs(items) do
    local bx = x + pad * 0.6 + (i - 1) * (b2 + W * 0.02)
    U.pill(bx, yy, b2, bh, it[1] == "close" and C.orange or {0.93, 0.94, 1.0})
    U.text(it[2], bx, yy + bh * 0.24, b2, W * 0.036, it[1] == "close" and {1, 1, 1} or C.ink)
    hit(it[1], bx, yy, b2, bh)
  end
  yy = yy + bh + W * 0.06
  local Ls = S.last
  local lines = {
    string.format("Mic: %s · %.1f blocks/s · restarts %d", S.rec.name or "none", S.rec:blocksPerSecond(), S.rec.stats.restarts),
    Ls and string.format("Last: %.2f s heard · +%d semitones · processed in %d ms", Ls.dur, Ls.semis, math.floor(Ls.procMs + 0.5)) or "Last: nothing heard yet",
    Ls and string.format("Playback started %d ms after he stopped (goal: under 1000)", math.floor(Ls.afterStopMs + 0.5)) or "",
    string.format("Face shader: %s · blinks %d", S.face.shaderOk and "ok" or "FAILED", S.face.blinks or 0),
    "Not in this build yet: word checking (Whisper), body tracking.",
    VERSION .. " · nothing leaves the phone",
  }
  U.text(table.concat(lines, "\n"), x + pad * 0.6, yy, w - pad * 1.2, W * 0.03, C.inkSoft, "left")
end

function love.draw()
  local W, H = love.graphics.getDimensions()
  S.buttons = {}
  U.background(W, H, S.t)
  local pad = W * 0.035
  -- top bar: stars, mode pill, speaker
  local th = W * 0.12
  U.box(pad, pad, W * 0.24, th, th * 0.35)
  U.drawEmoji("⭐", pad + th * 0.55, pad + th * 0.5, th * 0.6 * (1 + 0.25 * S.pop))
  U.text(tostring(S.stars), pad + th, pad + th * 0.12, W * 0.24 - th * 1.1, th * 0.6, C.orange)
  local mw = W * 0.36
  U.pill((W - mw) / 2, pad, mw, th, C.green, C.greenDark)
  U.drawEmoji("🔁", (W - mw) / 2 + th * 0.55, pad + th * 0.5, th * 0.48)
  U.text(tr("repeat_"), (W - mw) / 2 + th * 0.8, pad + th * 0.17, mw - th * 0.95, th * 0.5, {1, 1, 1})
  U.box(W - pad - th * 1.25, pad, th * 1.25, th * 1.25, th * 0.35)
  U.drawEmoji("🔊", W - pad - th * 0.625, pad + th * 0.625, th * 0.7)
  hit("again", W - pad - th * 1.25, pad, th * 1.25, th * 1.25)
  -- below the face: word card (picture, word, tiles), "Your turn!", the bottom bar
  local ch = W * 0.74; local below = ch + W * 0.03 + W * 0.1 + W * 0.04 + W * 0.2 + pad
  local fy = pad + th * 1.25
  local fh = math.max(W * 0.3, math.min(W * 0.62, H - fy - below - W * 0.04)); local fw = fh / 1.28
  S.face:draw((W - fw) / 2, fy, fw, fh)
  -- word card
  local cy = fy + fh + W * 0.04; local cx = pad; local cw = W - 2 * pad
  U.box(cx, cy, cw, ch, W * 0.06)
  U.bear(cx + W * 0.12, cy + W * 0.12, W * 0.07, S.status == "giggle" and 0.5 or 0, S.face.blink)
  local pr = W * 0.13; local pcx, pcy = W / 2, cy + pr + W * 0.03
  love.graphics.setColor(0.92, 0.94, 1.0); love.graphics.circle("fill", pcx, pcy, pr)
  love.graphics.setColor(0.96, 0.97, 1.0); love.graphics.circle("fill", pcx, pcy - pr * 0.08, pr * 0.82)
  U.drawEmoji(content.words[S.wordIdx].emoji, pcx, pcy, pr * 1.25 * (1 + 0.12 * S.pop))
  local wy = pcy + pr + W * 0.005
  U.text(word(S.wordIdx), cx, wy, cw, W * 0.11, C.orange)
  -- arrows
  for k, sx in ipairs({cx + W * 0.07, cx + cw - W * 0.07}) do
    love.graphics.setColor(0.93, 0.95, 1.0); love.graphics.circle("fill", sx, wy + W * 0.06, W * 0.055)
    U.text(k == 1 and "‹" or "›", sx - W * 0.05, wy + W * 0.022, W * 0.1, W * 0.06, C.ink)
    hit(k == 1 and "prev" or "next", sx - W * 0.06, wy, W * 0.12, W * 0.12)
  end
  -- three picture choices
  local tw = cw * 0.27; local tg = cw * 0.03; local tx0 = cx + (cw - 3 * tw - 2 * tg) / 2; local ty = wy + W * 0.15
  for k, idx in ipairs(choices()) do
    local tx = tx0 + (k - 1) * (tw + tg)
    if idx == S.sel and S.shake > 0 then tx = tx + math.sin(S.shake * 40) * W * 0.015 * S.shake end
    local target = idx == S.wordIdx
    if target then love.graphics.setColor(C.tileBorder); love.graphics.rectangle("fill", tx - 5, ty - 5, tw + 10, tw + 10, tw * 0.2) end
    love.graphics.setColor(target and C.tileSel or C.tile); love.graphics.rectangle("fill", tx, ty, tw, tw, tw * 0.17)
    U.drawEmoji(content.words[idx].emoji, tx + tw / 2, ty + tw * 0.38, tw * 0.5)
    U.text(word(idx), tx, ty + tw * 0.66, tw, W * 0.05, target and C.orange or C.ink)
    hit("pick" .. idx, tx, ty, tw, tw)
  end
  -- "Your turn!"
  local yt = cy + ch + W * 0.03; local yw = W * 0.5
  U.box((W - yw) / 2, yt, yw, W * 0.1, W * 0.05, {1, 1, 1, 0.85}, 2)
  U.drawEmoji("🗣", (W - yw) / 2 + W * 0.07, yt + W * 0.05, W * 0.065)
  U.text(tr("turn"), (W - yw) / 2 + W * 0.1, yt + W * 0.012, yw - W * 0.12, W * 0.06, C.inkSoft)
  -- listening pill + ear + grown-ups hold
  local by = H - pad - W * 0.16; local bx = W * 0.17; local bw = W * 0.66; local bh = W * 0.15
  U.box(bx, by, bw, bh, bh * 0.5)
  love.graphics.setColor(0.93, 0.94, 1.0); love.graphics.circle("fill", bx + bh * 0.5, by + bh * 0.5, bh * 0.42)
  U.drawEmoji("🎤", bx + bh * 0.5, by + bh * 0.5, bh * 0.5)
  local lvl = math.min(1, (S.rec.level or 0) * 12)
  for i = 1, 5 do
    love.graphics.setColor(C.ink[1], C.ink[2], C.ink[3], (lvl * 5 >= i or S.status == "listen") and 1 or 0.35)
    love.graphics.rectangle("fill", bx + bh * 1.05 + (i - 1) * bh * 0.2, by + bh * 0.4, bh * 0.14, bh * 0.2, 3)
  end
  local key = ({listen = "listen", record = "hear", talk = "talk", giggle = "giggle", nomic = "nomic"})[S.status] or "listen"
  U.text(tr(key), bx + bh * 2.1, by + bh * 0.24, bw - bh * 2.2, W * 0.055, S.status == "record" and {0.90, 0.30, 0.35} or C.ink, "left")
  local er = W * 0.075
  U.box(W - pad - er * 2, by - er * 1.5, er * 2, er * 2, er)
  U.drawEmoji("👂", W - pad - er, by - er * 0.5, er * 1.1)
  U.box(pad * 0.6, by + bh * 0.2, W * 0.15, bh * 0.6, bh * 0.25, {1, 1, 1, 0.9}, 2)
  U.drawEmoji("⚙", pad * 0.6 + W * 0.035, by + bh * 0.5, W * 0.045)
  U.text(tr("hold"), pad * 0.6 + W * 0.065, by + bh * 0.33, W * 0.2, W * 0.028, C.inkSoft, "left")
  hit("gear", pad * 0.6, by + bh * 0.2, W * 0.15, bh * 0.6)
  if S.holdT then  -- hold progress ring on the gear
    love.graphics.setColor(C.orange); love.graphics.setLineWidth(3)
    love.graphics.arc("line", "open", pad * 0.6 + W * 0.035, by + bh * 0.5, W * 0.035, -math.pi / 2, -math.pi / 2 + 2 * math.pi * math.min(1, S.t - S.holdT))
  end
  if S.grown then S.buttons = {}; drawGrownups(W, H) end
end

local function press(x, y)
  for i = #S.buttons, 1, -1 do
    local b = S.buttons[i]
    if x >= b.x and x <= b.x + b.w and y >= b.y and y <= b.y + b.h then
      local id = b.id
      if id:sub(1, 5) == "semis" then
        S.semis = tonumber(id:sub(6))
        if S.last then local _, sd, r, ms = Recorder.makeCute(S.last.samples, Recorder.SR, S.semis, S.rec.v.noiseRaw)
          S.last.sd, S.last.r, S.last.procMs, S.last.semis = sd, r, ms, S.semis end
      elseif id == "again" then if S.last then playSound(S.last.sd, "voice"); S.status = "talk" end
      elseif id == "tone" then playSound(sfx.testTone, "tone"); S.status = "talk"
      elseif id == "lang" then S.lang = (S.lang == "en") and "ar" or "en"
      elseif id == "close" then S.grown = false
      elseif id == "gear" then S.holdT = S.t                         -- press-and-hold 1 s (child-proof)
      elseif id == "prev" then S.wordIdx = (S.wordIdx - 2) % #content.words + 1
      elseif id == "next" then S.wordIdx = S.wordIdx % #content.words + 1
      elseif id:sub(1, 4) == "pick" then
        local idx = tonumber(id:sub(5)); S.sel = idx
        if idx == S.wordIdx then playSound(sfx.chime, "sfx"); S.stars = S.stars + 1; S.pop = 1
        else playSound(sfx.boop, "sfx"); S.shake = 1 end                -- soft boop, never a buzzer
      end
      return
    end
  end
  if S.face:hit(x, y) then playSound(sfx.giggle, "giggle"); S.status = "giggle"; S.face.wiggle = 1 end
end

function love.mousepressed(x, y) press(x, y) end
function love.mousereleased() S.holdT = nil end
function love.keypressed(k) if k == "escape" then if S.grown then S.grown = false else love.event.quit() end end end
