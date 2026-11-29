-- Talking Me voice-activity recorder, ported from index.html (onMic / vadStep / finishRecord / denoise).
-- Feed it mono float blocks (Lua arrays, -1..1) of ~2048 samples as they arrive from the mic.
-- It decides when the child starts and stops talking and hands back the utterance (with 200 ms pre-roll).
local fft = require("fft")
local V = {}
V.__index = V

V.SILENCE_END = 0.8     -- s of quiet that ends an utterance
V.MAX_REC     = 8       -- s hard limit
V.WARM_MS     = 1200    -- first 1.2 s after the mic opens: only learn the room

function V.new(sampleRate, nowMs)
  return setmetatable({sr = sampleRate, noise = 0.001, noiseRaw = 0.001, state = "listen", loud = 0,
    pre = {}, rec = {}, recDur = 0, silence = 0, voiced = 0, recThr = 0.02, recPeakBand = 0, lastVoicedLen = 0,
    cooldownUntil = 0, graphAt = nowMs or 0, level = 0}, V)
end

-- Speech-band level, spectral flatness (300-3400 Hz), zero-crossing rate, band/total power ratio.
function V.features(x, rms, sr)
  local z = 0
  for i = 2, #x do if (x[i - 1] >= 0) ~= (x[i] >= 0) then z = z + 1 end end
  local zcr = z / #x
  local N = 2048; local re, im = {}, {}
  for i = 1, N do local s = x[i] or 0; re[i] = s * (0.5 - 0.5 * math.cos(2 * math.pi * (i - 1) / (N - 1))); im[i] = 0 end
  fft(re, im)                                                -- in-place radix-2
  local hz = sr / N; local tot, band, logSum, n = 0, 0, 0, 0
  for k = 2, N / 2 do
    local f = (k - 1) * hz
    if f >= 80 and f <= 8000 then
      local pw = (re[k] * re[k] + im[k] * im[k]) + 1e-14
      tot = tot + pw
      if f >= 300 and f <= 3400 then band = band + pw; logSum = logSum + math.log(pw); n = n + 1 end
    end
  end
  local ratio, flat = 1, 0.3
  if tot > 0 and n > 0 then ratio = band / tot; flat = math.exp(logSum / n) / (band / n) end
  return {band = rms * math.sqrt(math.min(1, ratio)), flat = flat, zcr = zcr, ratio = ratio}
end

-- Returns nil, or {blocks=...} when an utterance is complete.
function V:push(block, nowMs)
  local s = 0; for i = 1, #block do s = s + block[i] * block[i] end
  local rms = math.sqrt(s / #block); self.level = rms
  local dur = #block / self.sr
  local f = V.features(block, rms, self.sr)
  local thr  = math.max(0.002, self.noise * 3.5)            -- ~3.5x his own room's background
  local rthr = math.max(0.0025, self.noiseRaw * 4)
  local bandOk = f.band > thr and f.zcr < 0.4 and f.ratio > 0.25 and (f.flat < 0.4 or (f.band > thr * 4 and f.flat < 0.5))
  local rmsOk  = rms > rthr and f.zcr < 0.2 and f.flat < 0.4  -- fallback: clearly louder than the room and tonal
  if nowMs - self.graphAt < V.WARM_MS then                  -- learn the room, never trigger
    self.noise = self.noise * 0.85 + f.band * 0.15; self.noiseRaw = self.noiseRaw * 0.85 + rms * 0.15
    if self.state == "listen" then self.pre[#self.pre + 1] = block; while #self.pre > 12 do table.remove(self.pre, 1) end end
    return nil
  end
  local voicedNow = bandOk or rmsOk
  if self.state == "listen" then
    self.pre[#self.pre + 1] = block
    while #self.pre > math.ceil(0.45 / dur) do table.remove(self.pre, 1) end
    if nowMs < self.cooldownUntil then self.loud = 0; return nil end
    if voicedNow then
      self.loud = self.loud + 1
      if self.loud >= 3 then                                -- ~130 ms of voice-like sound; a click is shorter
        local keep = math.ceil(0.2 / dur) + self.loud       -- 200 ms pre-roll before the onset
        self.rec = {}
        for i = math.max(1, #self.pre - keep + 1), #self.pre do self.rec[#self.rec + 1] = self.pre[i] end
        self.pre = {}; self.recDur = #self.rec * dur; self.silence = 0; self.voiced = self.loud * dur
        self.lastVoicedLen = #self.rec; self.recThr = thr; self.recPeakBand = f.band; self.state = "record"
      end
    else
      self.loud = 0
      self.noise = math.min(0.05, self.noise * 0.98 + f.band * 0.02)
      self.noiseRaw = math.min(0.08, self.noiseRaw * 0.98 + rms * 0.02)
    end
  elseif self.state == "record" then
    self.rec[#self.rec + 1] = block; self.recDur = self.recDur + dur
    self.recPeakBand = math.max(self.recPeakBand, f.band)
    -- "still talking" is relative to this utterance, so phone auto-gain on background noise can't keep it open
    local still = (f.band > math.max(self.recThr * 0.75, self.recPeakBand * 0.08) and f.zcr < 0.4 and f.flat < 0.45)
               or (rms > rthr * 0.8 and f.zcr < 0.25 and f.flat < 0.45)
    if still then self.silence = 0; self.voiced = self.voiced + dur; self.lastVoicedLen = #self.rec
    else self.silence = self.silence + dur end
    if self.silence >= V.SILENCE_END or self.recDur >= V.MAX_REC then
      self.state = "listen"
      if self.voiced < 0.2 then self.rec = {}; return nil end          -- just a noise: ignore
      local tail = math.ceil(0.15 / dur)
      local last = math.min(#self.rec, self.lastVoicedLen + tail)
      local out = {}; for i = 1, last do out[i] = self.rec[i] end
      self.rec = {}
      return {blocks = out}
    end
  end
  return nil
end

-- Called after every buddy line: forget the buddy's voice and wait 900 ms before listening.
function V:afterPrompt(nowMs)
  self.noise, self.noiseRaw, self.pre, self.loud = 0.003, 0.004, {}, 0
  self.cooldownUntil = nowMs + 900; self.state = "listen"
end

-- Light noise gate on the finished utterance (10 ms frames near the room level are turned down smoothly).
function V.denoise(x, sr, noiseRaw)
  local F = math.max(64, math.floor(sr * 0.01 + 0.5)); local nf = math.floor(#x / F)
  if nf < 3 then return x end
  local lv, sorted = {}, {}
  for k = 0, nf - 1 do local s = 0; for i = k * F + 1, (k + 1) * F do s = s + x[i] * x[i] end; lv[k + 1] = math.sqrt(s / F); sorted[k + 1] = lv[k + 1] end
  table.sort(sorted)
  local floor = math.max(noiseRaw or 0, sorted[math.floor(nf * 0.1) + 1])
  local gate, g = floor * 2.2, 1
  for k = 0, nf - 1 do
    local target = lv[k + 1] > gate and 1 or 0.2
    for i = k * F + 1, (k + 1) * F do
      g = g + (target - g) * (target > g and 0.02 or 0.002)   -- fast open, slow close
      x[i] = x[i] * g
    end
  end
  return x
end

-- Peak-normalise to 0.9 (max gain 80) with 10 ms fades, as before playback.
function V.normalise(x, sr)
  local pk = 0; for i = 1, #x do local a = math.abs(x[i]); if a > pk then pk = a end end
  local g = math.min(80, 0.9 / math.max(pk, 1e-4))
  local fl = math.min(#x, math.floor(sr * 0.01 + 0.5))
  for i = 1, #x do x[i] = x[i] * g end
  for i = 1, fl do local w = (i - 1) / fl; x[i] = x[i] * w; x[#x - i + 1] = x[#x - i + 1] * w end
  return x
end

return V
