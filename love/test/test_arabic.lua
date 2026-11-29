local A = require("arabic")
local function hex(s) local t = {}; for _, c in ipairs(A.cps(s)) do t[#t + 1] = string.format("%04X", c) end; return table.concat(t, " ") end
-- "باب" = beh(initial) alef(final) beh(isolated, alef does not join forward)
assert(hex(A.shape("باب")) == "FE91 FE8E FE8F", hex(A.shape("باب")))
-- lam-alef ligature: "لا" isolated, "سلام" -> seen initial, lam-alef final, meem isolated
assert(hex(A.shape("لا")) == "FEFB", hex(A.shape("لا")))
assert(hex(A.shape("سلام")) == "FEB3 FEFC FEE1", hex(A.shape("سلام")))
-- display order reverses Arabic, keeps digits left-to-right
assert(hex(A.visual("قطة 12")) == "0031 0032 0020 FE94 FEC4 FED7", hex(A.visual("قطة 12")))
assert(A.visual("Hello") == "Hello")
-- every Arabic letter in the content lists is known to the shaper
local C = require("content")
for _, list in pairs({C.words, C.sentences}) do
  for _, it in ipairs(list) do for _, cp in ipairs(A.cps(it.ar)) do
    assert(cp < 0x0600 or cp > 0x06FF or A.known(cp), string.format("unknown letter U+%04X in %s", cp, it.ar))
  end end
end
print("ARABIC OK")
