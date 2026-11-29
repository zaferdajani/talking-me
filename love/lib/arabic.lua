-- Arabic shaping for LÖVE 11 (which draws each code point on its own, left to right).
-- shape(s)   -> UTF-8 string in logical order with letters replaced by their joined
--               Presentation Forms-B (isolated / final / initial / medial) and lam-alef ligatures.
-- visual(s)  -> shaped string in DISPLAY order (right-to-left runs reversed; digits and
--               Latin runs keep their own left-to-right order). Draw this one.
-- Plain Lua 5.1 (LuaJIT); no dependencies.
local A = {}

local function cps(s)
  local out, i, n = {}, 1, #s
  while i <= n do
    local c = s:byte(i); local cp, len
    if c < 0x80 then cp, len = c, 1
    elseif c < 0xE0 then cp, len = (c % 0x20) * 0x40 + (s:byte(i + 1) % 0x40), 2
    elseif c < 0xF0 then cp, len = (c % 0x10) * 0x1000 + (s:byte(i + 1) % 0x40) * 0x40 + (s:byte(i + 2) % 0x40), 3
    else cp, len = (c % 0x08) * 0x40000 + (s:byte(i + 1) % 0x40) * 0x1000 + (s:byte(i + 2) % 0x40) * 0x40 + (s:byte(i + 3) % 0x40), 4 end
    out[#out + 1] = cp; i = i + len
  end
  return out
end
local function utf8char(cp)
  if cp < 0x80 then return string.char(cp)
  elseif cp < 0x800 then return string.char(0xC0 + math.floor(cp / 0x40), 0x80 + cp % 0x40)
  elseif cp < 0x10000 then return string.char(0xE0 + math.floor(cp / 0x1000), 0x80 + math.floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40)
  else return string.char(0xF0 + math.floor(cp / 0x40000), 0x80 + math.floor(cp / 0x1000) % 0x40, 0x80 + math.floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40) end
end
A.cps, A.utf8char = cps, utf8char

-- {isolated, final, initial, medial}; two entries = joins only to the letter before it.
local F = {
  [0x0621] = {0xFE80},
  [0x0622] = {0xFE81, 0xFE82}, [0x0623] = {0xFE83, 0xFE84}, [0x0624] = {0xFE85, 0xFE86},
  [0x0625] = {0xFE87, 0xFE88}, [0x0626] = {0xFE89, 0xFE8A, 0xFE8B, 0xFE8C}, [0x0627] = {0xFE8D, 0xFE8E},
  [0x0628] = {0xFE8F, 0xFE90, 0xFE91, 0xFE92}, [0x0629] = {0xFE93, 0xFE94},
  [0x062A] = {0xFE95, 0xFE96, 0xFE97, 0xFE98}, [0x062B] = {0xFE99, 0xFE9A, 0xFE9B, 0xFE9C},
  [0x062C] = {0xFE9D, 0xFE9E, 0xFE9F, 0xFEA0}, [0x062D] = {0xFEA1, 0xFEA2, 0xFEA3, 0xFEA4},
  [0x062E] = {0xFEA5, 0xFEA6, 0xFEA7, 0xFEA8}, [0x062F] = {0xFEA9, 0xFEAA}, [0x0630] = {0xFEAB, 0xFEAC},
  [0x0631] = {0xFEAD, 0xFEAE}, [0x0632] = {0xFEAF, 0xFEB0},
  [0x0633] = {0xFEB1, 0xFEB2, 0xFEB3, 0xFEB4}, [0x0634] = {0xFEB5, 0xFEB6, 0xFEB7, 0xFEB8},
  [0x0635] = {0xFEB9, 0xFEBA, 0xFEBB, 0xFEBC}, [0x0636] = {0xFEBD, 0xFEBE, 0xFEBF, 0xFEC0},
  [0x0637] = {0xFEC1, 0xFEC2, 0xFEC3, 0xFEC4}, [0x0638] = {0xFEC5, 0xFEC6, 0xFEC7, 0xFEC8},
  [0x0639] = {0xFEC9, 0xFECA, 0xFECB, 0xFECC}, [0x063A] = {0xFECD, 0xFECE, 0xFECF, 0xFED0},
  [0x0640] = {0x0640, 0x0640, 0x0640, 0x0640},                                   -- tatweel
  [0x0641] = {0xFED1, 0xFED2, 0xFED3, 0xFED4}, [0x0642] = {0xFED5, 0xFED6, 0xFED7, 0xFED8},
  [0x0643] = {0xFED9, 0xFEDA, 0xFEDB, 0xFEDC}, [0x0644] = {0xFEDD, 0xFEDE, 0xFEDF, 0xFEE0},
  [0x0645] = {0xFEE1, 0xFEE2, 0xFEE3, 0xFEE4}, [0x0646] = {0xFEE5, 0xFEE6, 0xFEE7, 0xFEE8},
  [0x0647] = {0xFEE9, 0xFEEA, 0xFEEB, 0xFEEC}, [0x0648] = {0xFEED, 0xFEEE},
  [0x0649] = {0xFEEF, 0xFEF0}, [0x064A] = {0xFEF1, 0xFEF2, 0xFEF3, 0xFEF4},
}
local LAMALEF = {[0x0622] = {0xFEF5, 0xFEF6}, [0x0623] = {0xFEF7, 0xFEF8}, [0x0625] = {0xFEF9, 0xFEFA}, [0x0627] = {0xFEFB, 0xFEFC}}

local function transparent(cp) return (cp >= 0x064B and cp <= 0x065F) or cp == 0x0670 end   -- harakat, shadda, sukun
local function isRTL(cp) return (cp >= 0x0590 and cp <= 0x08FF) or (cp >= 0xFB1D and cp <= 0xFDFF) or (cp >= 0xFE70 and cp <= 0xFEFF) end
A.known = function(cp) return F[cp] ~= nil or transparent(cp) end

-- index of the nearest non-transparent code point before/after i (or nil)
local function neighbour(c, i, step)
  local j = i + step
  while c[j] and transparent(c[j]) do j = j + step end
  return c[j] and j or nil
end

function A.shape(s)
  local c = cps(s); local out = {}; local i = 1
  while i <= #c do
    local cp = c[i]; local forms = F[cp]
    if not forms then out[#out + 1] = utf8char(cp); i = i + 1
    else
      local p = neighbour(c, i, -1); local n = neighbour(c, i, 1)
      local joinsPrev = p and F[c[p]] and #F[c[p]] == 4 and #forms >= 2
      if cp == 0x0644 and n and LAMALEF[c[n]] then                  -- lam + alef -> one ligature
        local lig = LAMALEF[c[n]]
        out[#out + 1] = utf8char(joinsPrev and lig[2] or lig[1])
        for k = i + 1, n - 1 do out[#out + 1] = utf8char(c[k]) end   -- keep marks that sat on the lam
        i = n + 1
      else
        local joinsNext = #forms == 4 and n and F[c[n]] and #F[c[n]] >= 2
        local f
        if joinsPrev and joinsNext then f = forms[4]
        elseif joinsPrev then f = forms[2]
        elseif joinsNext then f = forms[3]
        else f = forms[1] end
        out[#out + 1] = utf8char(f); i = i + 1
      end
    end
  end
  return table.concat(out)
end

-- Display order for a right-to-left line: reverse the run order, reverse inside RTL runs,
-- keep LTR runs (digits, Latin) as they are. Spaces/punctuation between RTL runs stay with RTL.
function A.visual(s)
  local c = cps(A.shape(s))
  local hasRTL = false
  for _, cp in ipairs(c) do if isRTL(cp) then hasRTL = true; break end end
  if not hasRTL then return s end
  local runs, cur, curRTL = {}, {}, nil
  for _, cp in ipairs(c) do
    local strongLTR = (cp >= 48 and cp <= 57) or (cp >= 65 and cp <= 90) or (cp >= 97 and cp <= 122) or (cp >= 0xC0 and cp <= 0x24F)
    local r = not strongLTR                      -- neutral characters ride with the RTL paragraph
    if curRTL ~= nil and r ~= curRTL then runs[#runs + 1] = {rtl = curRTL, c = cur}; cur = {} end
    cur[#cur + 1] = cp; curRTL = r
  end
  if #cur > 0 then runs[#runs + 1] = {rtl = curRTL, c = cur} end
  local out = {}
  for k = #runs, 1, -1 do
    local run = runs[k]
    if run.rtl then for j = #run.c, 1, -1 do out[#out + 1] = utf8char(run.c[j]) end
    else for j = 1, #run.c do out[#out + 1] = utf8char(run.c[j]) end end
  end
  return table.concat(out)
end

function A.isArabic(s) for _, cp in ipairs(cps(s)) do if isRTL(cp) then return true end end; return false end

return A
