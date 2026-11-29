local V = require("vad")
local sr, N = 48000, 2048
math.randomseed(1)
local function block(kind, t0)
  local b = {}
  for i = 1, N do
    local t = t0 + (i - 1) / sr
    local s = (math.random() * 2 - 1) * 0.002              -- room hiss
    if kind == "voice" then s = s + 0.05 * (math.sin(2 * math.pi * 300 * t) + 0.6 * math.sin(2 * math.pi * 600 * t) + 0.4 * math.sin(2 * math.pi * 900 * t)) end
    if kind == "hiss" then s = s + (math.random() * 2 - 1) * 0.05 end
    b[i] = s
  end
  return b
end
local v = V.new(sr, 0); local now, t = 0, 0; local got = nil
local plan = {}
for i = 1, 40 do plan[#plan + 1] = "room" end             -- ~1.7 s room (learn)
for i = 1, 6 do plan[#plan + 1] = "hiss" end              -- loud hiss must not trigger
for i = 1, 10 do plan[#plan + 1] = "room" end
for i = 1, 20 do plan[#plan + 1] = "voice" end            -- ~0.85 s "speech"
for i = 1, 30 do plan[#plan + 1] = "room" end
local recAt = nil
for i, k in ipairs(plan) do
  local r = v:push(block(k, t), now)
  if v.state == "record" and not recAt then recAt = i end
  if r then got = r; print("utterance blocks", #r.blocks, "started at block", recAt) end
  now = now + N / sr * 1000; t = t + N / sr
end
assert(got and recAt and recAt > 56, "speech detected, hiss ignored")
print("VAD OK")
