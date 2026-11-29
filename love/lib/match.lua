-- Generous answer matching for little voices (English + Arabic), ported from Talking Me
-- (normTxt, lev, tokOk, matchScore, kidOk, KID_ALIAS, vDecide). Works on UTF-8 strings in plain Lua 5.1.
local M = {}

-- UTF-8 string -> array of code points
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
local function isLetterOrDigit(cp)
  return (cp >= 48 and cp <= 57) or (cp >= 97 and cp <= 122) or (cp >= 0x00C0 and cp <= 0x024F)
      or (cp >= 0x0621 and cp <= 0x064A) or (cp >= 0x0660 and cp <= 0x0669) or (cp >= 0x0671 and cp <= 0x06D3)
end

-- lower-case, strip accents and Arabic diacritics/tatweel, unify alef/taa marbuta/alef maqsura, drop punctuation
function M.norm(s)
  local out, space = {}, true
  for _, cp in ipairs(cps(s or "")) do
    if cp >= 65 and cp <= 90 then cp = cp + 32 end
    if (cp >= 0x064B and cp <= 0x065F) or cp == 0x0670 or cp == 0x0640 or (cp >= 0x0300 and cp <= 0x036F) then cp = nil
    elseif cp == 0x0623 or cp == 0x0625 or cp == 0x0622 then cp = 0x0627         -- أ إ آ -> ا
    elseif cp == 0x0629 then cp = 0x0647                                         -- ة -> ه
    elseif cp == 0x0649 then cp = 0x064A end                                     -- ى -> ي
    if cp then
      if isLetterOrDigit(cp) then out[#out + 1] = utf8char(cp); space = false
      elseif not space then out[#out + 1] = " "; space = true end
    end
  end
  return (table.concat(out):gsub("%s+$", ""))
end

function M.words(s) local t = {}; for w in s:gmatch("%S+") do t[#t + 1] = w end; return t end

function M.lev(a, b)
  a, b = cps(a), cps(b)
  local m, n = #a, #b
  if m == 0 then return n end; if n == 0 then return m end
  local prev = {}; for j = 0, n do prev[j] = j end
  for i = 1, m do
    local cur = {[0] = i}
    for j = 1, n do cur[j] = math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + ((a[i] == b[j]) and 0 or 1)) end
    prev = cur
  end
  return prev[n]
end

local AL = "\216\167\217\132"       -- "ال" (Arabic definite article)
local function stripAl(w) if #cps(w) > 3 and w:sub(1, #AL) == AL then return w:sub(#AL + 1) end; return w end
local function ulen(w) return #cps(w) end

function M.tokOk(h, t)
  h, t = stripAl(h), stripAl(t); if h == t then return true end
  local L = ulen(t); local tol = (L <= 3) and 1 or ((L <= 6) and 2 or 3)
  if M.lev(h, t) <= tol then return true end
  if ulen(h) >= 3 and (h:sub(1, #t) == t or t:sub(1, #h) == h) then return true end
  return false
end

-- fraction of the target's content words heard (Repeat mode: words need 0.99, sentences 0.6)
function M.score(heard, target)
  local H, T = M.norm(heard), M.norm(target); if H == "" then return 0 end
  if H:gsub(" ", ""):find(T:gsub(" ", ""), 1, true) then return 1 end
  local hw, tw, content = M.words(H), M.words(T), {}
  for _, w in ipairs(tw) do if ulen(w) > 2 then content[#content + 1] = w end end
  if #content == 0 then content = tw end
  local hit = 0
  for _, w in ipairs(content) do for _, x in ipairs(hw) do if M.tokOk(x, w) then hit = hit + 1; break end end end
  return hit / #content
end

-- v7.1 "kid" matching: stretched vowels (mooo), same consonants, same first sound for short words
local VOW = {a = 1, e = 1, i = 1, o = 1, u = 1, ["\216\167"] = 1, ["\217\136"] = 1, ["\217\138"] = 1, ["\216\161"] = 1}
local function chars(s) local t = {}; for _, cp in ipairs(cps(s)) do t[#t + 1] = utf8char(cp) end; return t end
local function squeeze(s) local out, last = {}, nil; for _, c in ipairs(chars(s)) do if not (VOW[c] and c == last) then out[#out + 1] = c end; last = c end; return table.concat(out) end
local function consonants(s) local out = {}; for _, c in ipairs(chars(s)) do if not VOW[c] then out[#out + 1] = c end end; return table.concat(out) end
function M.kidOk(h, t)
  h, t = squeeze(M.norm(h)), squeeze(M.norm(t)); if h == "" or t == "" then return false end
  if h == t or h:find(t, 1, true) or t:find(h, 1, true) then return true end
  if M.tokOk(h, t) then return true end
  local hc, tc = consonants(h), consonants(t); if tc ~= "" and hc == tc then return true end
  if ulen(t) <= 4 and chars(h)[1] == chars(t)[1] and math.abs(ulen(h) - ulen(t)) <= 2 then return true end
  return false
end

M.KID_ALIAS = {moo = {"mu", "mooo", "moooo", "muu"}, meow = {"miao", "miaow", "nya"}, woof = {"ruff", "arf", "wuf"},
               quack = {"kwak", "wack"}, yes = {"yeah", "yep", "yea"}, no = {"nope", "nah"}}

-- Verdict from the Whisper forced-choice scores (v7.1).
-- C = {good={...}, bad={...}, kind="word"|"sent"|"qa"}; r = {text=, scores={good..., bad...}} or nil
function M.decide(C, r)
  if r and r.text then for _, g in ipairs(C.good) do if M.kidOk(r.text, g) then return "correct" end end end
  if not r or not r.scores then return "unsure" end
  local g, b = -math.huge, -99
  for i = 1, #C.good do g = math.max(g, r.scores[i]) end
  if #C.bad > 0 then b = -math.huge; for i = #C.good + 1, #r.scores do b = math.max(b, r.scores[i]) end end
  if g >= b and (g >= 0.3 or g - b >= 0.3) then return "correct" end
  if b - g >= 1.5 then return "try-again" end
  if C.kind ~= "sent" and g < 0 and b < 0.5 then return "try-again" end
  return "unsure"                                            -- unsure is treated as a success ("Good try!")
end

return M
