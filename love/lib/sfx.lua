-- Procedural sounds (handover §3.7, §5.3), made once at start-up.
local S = {}
local SR = 44100

local function tone(parts, vol)
  local total = 0; for _, p in ipairs(parts) do total = total + p.dur + (p.gap or 0) end
  local sd = love.sound.newSoundData(math.floor(SR * total) + 1, SR, 16, 1)
  local at = 0
  for _, p in ipairs(parts) do
    local n = math.floor(SR * p.dur); local ph = 0; local start = math.floor(SR * at)
    for i = 0, n - 1 do
      local t = i / n
      local f = p.f0 * (p.f1 / p.f0) ^ t
      ph = ph + 2 * math.pi * f / SR
      local s = (p.wave == "tri") and (2 / math.pi) * math.asin(math.sin(ph)) or math.sin(ph)
      local env = math.min(1, i / (0.005 * SR)) * (1 - t) ^ 2
      local k = start + i
      if k < sd:getSampleCount() then sd:setSample(k, math.max(-1, math.min(1, sd:getSample(k) + s * env * vol))) end
    end
    at = at + p.dur + (p.gap or 0)
  end
  return sd
end

function S.load()
  -- soft two-note "try again" boop: 440->560, then 560->660 (never a buzzer)
  S.boop = tone({{f0 = 440, f1 = 560, dur = 0.16, gap = 0.04}, {f0 = 560, f1 = 660, dur = 0.18}}, 0.25)
  -- chime: 523/659/784/1047 Hz triangles
  S.chime = tone({{f0 = 523, f1 = 523, dur = 0.12, wave = "tri"}, {f0 = 659, f1 = 659, dur = 0.12, wave = "tri"},
                  {f0 = 784, f1 = 784, dur = 0.12, wave = "tri"}, {f0 = 1047, f1 = 1047, dur = 0.3, wave = "tri"}}, 0.3)
  -- giggle: 6 falling chirps
  local g = {}
  for i = 1, 6 do local f = 1400 - i * 120; g[#g + 1] = {f0 = f, f1 = f * 0.7, dur = 0.07, gap = 0.035} end
  S.giggle = tone(g, 0.3)
  -- 1 s test tone (drives the mouth without a microphone)
  local sd = love.sound.newSoundData(SR, SR, 16, 1)
  for i = 0, SR - 1 do
    local t = i / SR; local syll = 0.5 + 0.5 * math.sin(2 * math.pi * 3 * t)
    sd:setSample(i, 0.4 * syll * (math.sin(2 * math.pi * 330 * t) + 0.5 * math.sin(2 * math.pi * 990 * t)))
  end
  S.testTone = sd
end

function S.play(sd) local src = love.audio.newSource(sd, "static"); src:play(); return src end

return S
