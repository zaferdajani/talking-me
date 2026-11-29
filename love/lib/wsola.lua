-- "Cute voice" pitch shift used for his playback: WSOLA time-stretch by r, then play r times faster.
-- Same duration, pitch raised by `semis` semitones (Talking Me default +6, options 0/4/6/8).
-- In LÖVE: local y = wsola.stretch(x, r, sr); build a SoundData from y; source:setPitch(r)  (setPitch = resample)
local M = {}

function M.stretch(x, alpha, sr)
  local N = (sr > 30000) and 1024 or 512
  local Hs = N / 2; local Ha = Hs / alpha; local tol = N / 4; local L = N / 2
  local win = {}; for i = 0, N - 1 do win[i] = 0.5 - 0.5 * math.cos(2 * math.pi * i / (N - 1)) end
  local outLen = math.ceil(#x * alpha) + N
  local y, norm = {}, {}; for i = 1, outLen do y[i] = 0; norm[i] = 0 end
  local prev, last, k = 0, 0, 0
  while true do
    local nominal = math.floor(k * Ha + 0.5); local o = k * Hs
    if nominal + N + tol >= #x or o + N >= outLen then break end
    local best = nominal
    if k > 0 then
      local target = prev + Hs; local bestC = -math.huge
      if target + L < #x then
        for dd = -tol, tol, 2 do                 -- search the best-matching segment (cross-correlation, every 2nd sample)
          local p = nominal + dd
          if p >= 0 and p + L < #x then
            local c = 0
            for i = 0, L - 1, 2 do c = c + x[p + i + 1] * x[target + i + 1] end
            if c > bestC then bestC, best = c, p end
          end
        end
      end
    end
    for i = 0, N - 1 do
      y[o + i + 1] = y[o + i + 1] + x[best + i + 1] * win[i]
      norm[o + i + 1] = norm[o + i + 1] + win[i]
    end
    prev, last, k = best, o + N, k + 1
  end
  local out = {}
  for i = 1, last do out[i] = (norm[i] > 1e-3) and y[i] / norm[i] or y[i] end
  return out
end

function M.ratio(semis) return 2 ^ (semis / 12) end

return M
