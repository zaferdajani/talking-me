local ws = require("wsola"); local sr = 16000; local x = {}
for i = 1, sr do x[i] = math.sin(2 * math.pi * 220 * i / sr) * 0.5 end
local r = ws.ratio(6); local y = ws.stretch(x, r, sr)
local outSec = #y / sr / r
print(string.format("in 1.00 s -> stretched %.2f s -> played at x%.3f = %.2f s", #y / sr, r, outSec))
assert(math.abs(outSec - 1) < 0.1)
print("WSOLA OK")
