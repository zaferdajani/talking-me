local wav = require("wav"); local x = {}
for i = 1, 1600 do x[i] = math.sin(i / 10) * 0.8 end
local s = wav.encode(x, 16000); local y, sr = wav.decode(s)
assert(sr == 16000 and #y == #x and #s == 44 + 3200)
for i = 1, #x do assert(math.abs(x[i] - y[i]) < 1e-4) end
print("WAV OK")
