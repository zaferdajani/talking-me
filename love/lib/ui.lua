-- Kid-facing look, matched to the live web game: pastel sky, soft clouds, drifting letters and stars,
-- chunky rounded cards with drop shadows, colour pictures (Twemoji, CC-BY 4.0), the bear buddy.
local U = {}
local fonts, emoji = {}, {}

U.C = {
  ink = {0.36, 0.37, 0.80},      -- blue-purple words (#5c5fcc)
  inkSoft = {0.42, 0.42, 0.58},
  orange = {0.96, 0.69, 0.22},
  green = {0.49, 0.78, 0.53}, greenDark = {0.37, 0.64, 0.42},
  pink = {0.96, 0.72, 0.82},
  card = {1, 1, 1}, tile = {0.94, 0.95, 1.0}, tileSel = {1.0, 0.96, 0.80}, tileBorder = {0.98, 0.82, 0.40},
  shelf = {0.90, 0.77, 0.56},
}

function U.font(size, arabic)
  size = math.max(8, math.floor(size))
  local key = size .. (arabic and "a" or "")
  if not fonts[key] then
    local f = love.graphics.newFont("assets/fonts/Fredoka-SemiBold.ttf", size)
    f:setFallbacks(love.graphics.newFont("assets/fonts/NotoSansArabic-Bold.ttf", size))
    fonts[key] = f
  end
  return fonts[key]
end

-- emoji string -> image (first code point that has a sprite)
function U.emoji(s)
  if emoji[s] ~= nil then return emoji[s] or nil end
  local img = false
  for _, cp in require("utf8").codes(s) do
    if cp ~= 0xFE0F and cp ~= 0x200D then
      local p = string.format("assets/emoji/%x.png", cp)
      if love.filesystem.getInfo(p) then img = love.graphics.newImage(p, {mipmaps = true}); img:setMipmapFilter("linear"); break end
    end
  end
  emoji[s] = img
  return img or nil
end

function U.drawEmoji(s, cx, cy, size)
  local img = U.emoji(s); if not img then return end
  love.graphics.setColor(1, 1, 1)
  local k = size / img:getWidth()
  love.graphics.draw(img, cx, cy, 0, k, k, img:getWidth() / 2, img:getHeight() / 2)
end

-- rounded box with a soft drop shadow (the web build's card style)
function U.box(x, y, w, h, r, col, shadow)
  local s = shadow or math.max(3, h * 0.05)
  love.graphics.setColor(0.35, 0.40, 0.60, 0.16)
  love.graphics.rectangle("fill", x, y + s, w, h, r)
  love.graphics.setColor(col or U.C.card)
  love.graphics.rectangle("fill", x, y, w, h, r)
end

-- pill button with a darker "pressed edge" underneath
function U.pill(x, y, w, h, col, edge)
  love.graphics.setColor(edge or {col[1] * 0.82, col[2] * 0.82, col[3] * 0.82})
  love.graphics.rectangle("fill", x, y + h * 0.08, w, h, h * 0.36)
  love.graphics.setColor(col)
  love.graphics.rectangle("fill", x, y, w, h, h * 0.36)
end

function U.text(s, x, y, w, size, col, align)
  local f = U.font(size); love.graphics.setFont(f)
  love.graphics.setColor(col or U.C.ink)
  love.graphics.printf(s, x, y, w, align or "center")
  return f:getHeight()
end

-- sky, clouds, drifting letters and stars
local deco = nil
function U.background(W, H, t)
  if not deco or deco.W ~= W or deco.H ~= H then
    love.math.setRandomSeed(3)
    deco = {W = W, H = H, letters = {}, stars = {}, clouds = {}}
    local letters = "ABCDGHJKNPSXZ"
    local cols = {{0.66, 0.86, 0.66}, {0.80, 0.72, 0.95}, {0.97, 0.74, 0.84}, {0.98, 0.86, 0.55}, {0.62, 0.78, 0.98}}
    for i = 1, 9 do
      local k = love.math.random(#letters)
      deco.letters[i] = {ch = letters:sub(k, k), x = love.math.random() * W, y = love.math.random() * H,
        c = cols[love.math.random(#cols)], s = 0.06 + love.math.random() * 0.04, ph = love.math.random() * 6}
    end
    for i = 1, 12 do deco.stars[i] = {x = love.math.random() * W, y = love.math.random() * H, r = 0.012 + love.math.random() * 0.014, ph = love.math.random() * 6} end
    deco.clouds = {{0.12, 0.13, 0.20}, {0.92, 0.30, 0.17}, {0.10, 0.82, 0.22}, {0.88, 0.92, 0.18}}
  end
  -- vertical gradient: light sky blue -> soft lilac/pink at the bottom
  local mesh = love.graphics.newMesh({{0, 0, 0, 0, 0.80, 0.89, 0.97, 1}, {W, 0, 1, 0, 0.80, 0.89, 0.97, 1},
    {W, H, 1, 1, 0.95, 0.90, 0.96, 1}, {0, H, 0, 1, 0.95, 0.90, 0.96, 1}}, "fan")
  love.graphics.setColor(1, 1, 1); love.graphics.draw(mesh)
  for _, c in ipairs(deco.clouds) do
    local cx, cy, r = c[1] * W, c[2] * H, c[3] * W
    love.graphics.setColor(1, 1, 1, 0.75)
    love.graphics.circle("fill", cx, cy, r); love.graphics.circle("fill", cx - r * 0.9, cy + r * 0.25, r * 0.7)
    love.graphics.circle("fill", cx + r * 0.9, cy + r * 0.3, r * 0.65)
    love.graphics.rectangle("fill", cx - r * 1.5, cy + r * 0.2, r * 3, r * 0.75, r * 0.37)
  end
  for _, l in ipairs(deco.letters) do
    local f = U.font(W * l.s); love.graphics.setFont(f)
    love.graphics.setColor(l.c[1], l.c[2], l.c[3], 0.55)
    love.graphics.print(l.ch, l.x, l.y + math.sin(t * 0.6 + l.ph) * W * 0.012)
  end
  for _, s in ipairs(deco.stars) do U.star(s.x, s.y + math.sin(t * 0.8 + s.ph) * 4, s.r * W, {1, 0.86, 0.40, 0.7}) end
end

function U.star(cx, cy, r, col)
  local pts = {}
  for i = 0, 9 do
    local a = -math.pi / 2 + i * math.pi / 5; local rr = (i % 2 == 0) and r or r * 0.45
    pts[#pts + 1] = cx + math.cos(a) * rr; pts[#pts + 1] = cy + math.sin(a) * rr
  end
  love.graphics.setColor(col)
  local tris = love.math.triangulate(pts)
  for _, t in ipairs(tris) do love.graphics.polygon("fill", t) end
end

-- the bear buddy (procedural, as in the web build); talk = mouth opening 0..1
function U.bear(cx, cy, r, talk, blink)
  local brown, light, dark = {0.79, 0.58, 0.40}, {0.96, 0.87, 0.75}, {0.28, 0.19, 0.13}
  love.graphics.setColor(brown)
  love.graphics.circle("fill", cx - r * 0.72, cy - r * 0.68, r * 0.36); love.graphics.circle("fill", cx + r * 0.72, cy - r * 0.68, r * 0.36)
  love.graphics.setColor(light)
  love.graphics.circle("fill", cx - r * 0.72, cy - r * 0.68, r * 0.2); love.graphics.circle("fill", cx + r * 0.72, cy - r * 0.68, r * 0.2)
  love.graphics.setColor(brown); love.graphics.circle("fill", cx, cy, r)
  love.graphics.setColor(light); love.graphics.ellipse("fill", cx, cy + r * 0.32, r * 0.55, r * 0.42)
  love.graphics.setColor(0.98, 0.66, 0.70, 0.8)
  love.graphics.circle("fill", cx - r * 0.55, cy + r * 0.18, r * 0.13); love.graphics.circle("fill", cx + r * 0.55, cy + r * 0.18, r * 0.13)
  love.graphics.setColor(dark)
  local eh = r * 0.11 * (1 - (blink or 0) * 0.9)
  love.graphics.ellipse("fill", cx - r * 0.33, cy - r * 0.12, r * 0.1, eh); love.graphics.ellipse("fill", cx + r * 0.33, cy - r * 0.12, r * 0.1, eh)
  love.graphics.ellipse("fill", cx, cy + r * 0.16, r * 0.12, r * 0.08)
  love.graphics.setLineWidth(math.max(2, r * 0.06))
  if talk and talk > 0.05 then love.graphics.ellipse("fill", cx, cy + r * 0.4, r * 0.13, r * 0.04 + r * 0.13 * talk)
  else love.graphics.arc("line", "open", cx, cy + r * 0.28, r * 0.16, 0.35, math.pi - 0.35) end
end

return U
