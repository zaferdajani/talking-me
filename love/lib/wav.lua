-- Write / read 16-bit mono PCM WAV with plain Lua strings (LÖVE 11 cannot encode SoundData to a file).
-- Save: love.filesystem.write("clips/" .. id .. ".wav", wav.encode(samples, 16000))
-- Load: love.sound.newSoundData("clips/x.wav") works directly in LÖVE; wav.decode is for tests / companions.
local W = {}
local function u32(n) return string.char(n % 256, math.floor(n / 256) % 256, math.floor(n / 65536) % 256, math.floor(n / 16777216) % 256) end
local function u16(n) return string.char(n % 256, math.floor(n / 256) % 256) end

function W.encode(samples, sr)
  local parts = {}
  for i = 1, #samples do
    local v = math.floor(math.max(-1, math.min(1, samples[i])) * 32767 + 0.5)
    if v < 0 then v = v + 65536 end
    parts[i] = u16(v)
  end
  local data = table.concat(parts)
  return "RIFF" .. u32(36 + #data) .. "WAVE" .. "fmt " .. u32(16) .. u16(1) .. u16(1) .. u32(sr) .. u32(sr * 2) .. u16(2) .. u16(16)
      .. "data" .. u32(#data) .. data
end

function W.decode(s)                                   -- minimal: assumes the header written above
  local function rd16(p) local a, b = s:byte(p, p + 1); local v = a + b * 256; if v >= 32768 then v = v - 65536 end; return v end
  local sr = s:byte(25) + s:byte(26) * 256 + s:byte(27) * 65536
  local out = {}; for p = 45, #s - 1, 2 do out[#out + 1] = rd16(p) / 32767 end
  return out, sr
end
return W
