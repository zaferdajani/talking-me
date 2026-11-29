-- Microphone -> VAD -> utterance, for LÖVE 11.5 (handover §4.1, §5.3, lessons §6.1).
-- One mic user only (this recorder). Blocks of ~42.7 ms, like the web build (2048 @ 48 kHz).
-- A "fake mic" (a SoundData fed in real time) drives the same path for headless tests.
local vad = require("vad")
local wsola = require("wsola")
local R = {}; R.__index = R

R.SR = 22050                         -- speech + cute voice; 16 kHz copy is made only for a future checker
R.BLOCK = math.floor(R.SR * 2048 / 48000 + 0.5)   -- 941 samples = 42.7 ms

local function now() return love.timer.getTime() * 1000 end

function R.new(fakeSoundData)
  local self = setmetatable({acc = {}, stats = {blocks = 0, restarts = 0, lastBlockAt = now(), startedAt = now()},
    listening = false}, R)
  self.v = vad.new(R.SR, now())
  if fakeSoundData then
    self.fake = {sd = fakeSoundData, pos = 0, sr = fakeSoundData:getSampleRate()}
    self.name = "fake mic (test file)"
  else
    local ok, devs = pcall(love.audio.getRecordingDevices)
    if ok and devs and #devs > 0 then self.dev = devs[1]; self.name = self.dev:getName()
    else self.name = nil; self.err = "no microphone found (permission refused, or no device)" end
  end
  return self
end

function R:start()
  self.listening = true
  self.v = vad.new(R.SR, now())
  self.stats.lastBlockAt = now()
  if self.dev then
    local ok = self.dev:start(R.SR * 2, R.SR, 16, 1)
    if not ok then self.err = "the microphone would not start" end
    self.devSR = self.dev:getSampleRate()
  end
end

function R:stop() self.listening = false; if self.dev and self.dev:isRecording() then self.dev:stop() end end

-- stop listening while something is playing; call resume() afterwards (900 ms cooldown, forget the room echo)
function R:pause() self.paused = true end
function R:resume() self.paused = false; self.acc = {}; self.v:afterPrompt(now()) end

function R:_push(sample)
  self.acc[#self.acc + 1] = sample
  if #self.acc < R.BLOCK then return end
  local block = self.acc; self.acc = {}
  self.stats.blocks = self.stats.blocks + 1; self.stats.lastBlockAt = now()
  self.level = 0; for i = 1, #block do self.level = self.level + block[i] * block[i] end
  self.level = math.sqrt(self.level / #block)
  if self.paused then return end
  local ev = self.v:push(block, now())
  if ev and self.onUtterance then
    local out = {}
    for _, b in ipairs(ev.blocks) do for j = 1, #b do out[#out + 1] = b[j] end end
    self.onUtterance(out, R.SR, now())
  end
end

function R:update(dt)
  if not self.listening then return end
  if self.fake then
    local f = self.fake; local n = f.sd:getSampleCount()
    local want = math.floor(dt * R.SR + 0.5)
    for _ = 1, want do
      local src = f.pos * f.sr / R.SR
      local i = math.floor(src)
      local v = 0
      if i + 1 < n then local a = src - i; v = f.sd:getSample(i) * (1 - a) + f.sd:getSample(i + 1) * a end
      self:_push(v); f.pos = f.pos + 1
    end
    return
  end
  if not self.dev then return end
  local sd = self.dev:getData()
  if sd then for i = 0, sd:getSampleCount() - 1 do self:_push(sd:getSample(i)) end end
  -- keep-alive (lesson §6.1): no audio for 1 s while listening -> restart the device
  if now() - self.stats.lastBlockAt > 1000 then
    self.dev:stop(); self.dev:start(R.SR * 2, R.SR, 16, 1)
    self.stats.restarts = self.stats.restarts + 1; self.stats.lastBlockAt = now()
  end
end

function R:blocksPerSecond()
  local s = (now() - self.stats.startedAt) / 1000
  return s > 0 and self.stats.blocks / s or 0
end

-- "Cute voice": denoise -> normalise 0.9 -> WSOLA stretch by r -> play at rate r (same length, higher pitch).
-- Returns source, the SoundData (to drive the mouth), r, processing time in ms.
function R.makeCute(samples, sr, semis, noiseRaw)
  local t0 = love.timer.getTime()
  local x = {}; for i = 1, #samples do x[i] = samples[i] end
  x = vad.normalise(vad.denoise(x, sr, noiseRaw), sr)
  local r = wsola.ratio(semis)
  local y = (semis == 0) and x or wsola.stretch(x, r, sr)
  local sd = love.sound.newSoundData(#y, sr, 16, 1)
  for i = 1, #y do sd:setSample(i - 1, math.max(-1, math.min(1, y[i]))) end
  local src = love.audio.newSource(sd, "static")
  src:setPitch(r)
  return src, sd, r, (love.timer.getTime() - t0) * 1000
end

return R
