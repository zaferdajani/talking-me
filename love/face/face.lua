-- Talking face (handover §4.3): geometry from 4 dots, blinks, brows, lip-sync from the playback level,
-- drawn through facewarp.glsl. The prototype uses a DRAWN demo face so no real photo is in the repo;
-- the shader does not care whether the image is a drawing or his photo.
local fft = require("fft")
local Face = {}; Face.__index = Face

-- A cartoon face painted once into an image. Returns the image and its 4 dots (0..1) plus chin/lip line.
function Face.demoImage(size)
  size = size or 768
  local cv = love.graphics.newCanvas(size, size)
  local S = size
  love.graphics.push("all"); love.graphics.setCanvas(cv); love.graphics.origin()
  love.graphics.clear(0.80, 0.90, 0.98, 1)
  local skin = {0.96, 0.80, 0.68}
  love.graphics.setColor(0.30, 0.20, 0.14); love.graphics.ellipse("fill", 0.5 * S, 0.36 * S, 0.33 * S, 0.30 * S)  -- hair
  love.graphics.setColor(skin); love.graphics.rectangle("fill", 0.42 * S, 0.70 * S, 0.16 * S, 0.30 * S)        -- neck
  love.graphics.ellipse("fill", 0.21 * S, 0.47 * S, 0.05 * S, 0.07 * S); love.graphics.ellipse("fill", 0.79 * S, 0.47 * S, 0.05 * S, 0.07 * S)
  love.graphics.ellipse("fill", 0.5 * S, 0.50 * S, 0.29 * S, 0.33 * S)                                          -- face
  love.graphics.setColor(0.30, 0.20, 0.14); love.graphics.arc("fill", 0.5 * S, 0.33 * S, 0.30 * S, math.pi, 2 * math.pi) -- fringe
  love.graphics.setColor(0.98, 0.70, 0.66, 0.55)
  love.graphics.circle("fill", 0.33 * S, 0.58 * S, 0.05 * S); love.graphics.circle("fill", 0.67 * S, 0.58 * S, 0.05 * S)       -- cheeks
  for _, ex in ipairs({0.39, 0.61}) do
    love.graphics.setColor(1, 1, 1); love.graphics.ellipse("fill", ex * S, 0.45 * S, 0.055 * S, 0.035 * S)
    love.graphics.setColor(0.33, 0.22, 0.12); love.graphics.circle("fill", ex * S, 0.45 * S, 0.027 * S)
    love.graphics.setColor(0.05, 0.05, 0.05); love.graphics.circle("fill", ex * S, 0.45 * S, 0.013 * S)
    love.graphics.setColor(1, 1, 1); love.graphics.circle("fill", ex * S + 0.008 * S, 0.443 * S, 0.006 * S)
    love.graphics.setColor(0.30, 0.20, 0.14); love.graphics.setLineWidth(0.012 * S)
    love.graphics.arc("line", "open", ex * S, 0.40 * S, 0.06 * S, -2.5, -0.64)                                  -- brow
  end
  love.graphics.setColor(0.85, 0.62, 0.52); love.graphics.setLineWidth(0.008 * S)
  love.graphics.arc("line", "open", 0.5 * S, 0.555 * S, 0.03 * S, 0.3, math.pi - 0.3)                           -- nose
  love.graphics.setColor(0.85, 0.42, 0.45); love.graphics.ellipse("fill", 0.5 * S, 0.64 * S, 0.075 * S, 0.022 * S) -- lips
  love.graphics.setColor(0.55, 0.22, 0.25); love.graphics.setLineWidth(0.005 * S)
  love.graphics.line(0.43 * S, 0.64 * S, 0.5 * S, 0.645 * S, 0.57 * S, 0.64 * S)                                 -- lip line
  love.graphics.setCanvas(); love.graphics.pop()
  local img = love.graphics.newImage(cv:newImageData())
  return img, {e1 = {0.39, 0.45}, e2 = {0.61, 0.45}, m1 = {0.43, 0.64}, m2 = {0.57, 0.64}, my = 0.642, chin = 0.82,
               b1 = {0.39, 0.385}, b2 = {0.61, 0.385}}
end

function Face.new(img, marks)
  local self = setmetatable({img = img, open = 0, wide = 0, blink = 0, brow = 0, kick = 0, t = 0,
    nextBlink = 1.5, blinkAt = -1, doubleAt = nil, giggleT = -1, wiggle = 0, tap = 0}, Face)
  local glsl = love.filesystem.read("face/facewarp.glsl")
  local ok, sh = pcall(love.graphics.newShader, glsl)
  self.shaderOk, self.shaderErr = ok, (not ok) and tostring(sh) or nil
  if ok then self.shader = sh end
  self:setMarks(marks)
  return self
end

function Face:setMarks(k)
  local W, H = self.img:getWidth(), self.img:getHeight()
  local function P(p) return p[1] * W, p[2] * H end
  local e1x, e1y = P(k.e1); local e2x, e2y = P(k.e2); local m1x, m1y = P(k.m1); local m2x, m2y = P(k.m2)
  local g = {W = W, H = H, e1x = e1x, e1y = e1y, e2x = e2x, e2y = e2y}
  g.dEye = math.sqrt((e2x - e1x) ^ 2 + (e2y - e1y) ^ 2)
  g.mx = (m1x + m2x) / 2
  g.cornerY = (m1y + m2y) / 2
  g.my = k.my and k.my * H or g.cornerY
  g.mw = math.max(math.abs(m2x - m1x), 0.35 * g.dEye)
  g.ew = g.dEye * (k.ewr or 0.42); g.eh = g.ew * (k.ehr or 0.55)
  g.chinY = k.chin and k.chin * H or (g.my + 1.2 * g.mw)
  if k.b1 then g.b1x, g.b1y = P(k.b1); g.b2x, g.b2y = P(k.b2)
  else g.b1x, g.b1y, g.b2x, g.b2y = e1x, e1y - 0.36 * g.dEye, e2x, e2y - 0.36 * g.dEye end
  -- card crop: 4.1 x eye distance wide, 1.28 x that tall, centred 40% of the way from the eyes to the mouth
  local cw = 4.1 * g.dEye; local ch = 1.28 * cw
  local cx = (e1x + e2x) / 2; local ey = (e1y + e2y) / 2; local cy = ey + 0.4 * (g.my - ey)
  cw, ch = math.min(cw, W), math.min(ch, H)
  g.crop = {math.max(0, math.min(W - cw, cx - cw / 2)), math.max(0, math.min(H - ch, cy - ch / 2)), cw, ch}
  self.g = g
end

-- blink curve: close linearly in 70 ms, hold 40 ms, open in 120 ms
local function blinkCurve(dt)
  if dt < 0 then return 0 elseif dt < 0.07 then return dt / 0.07 elseif dt < 0.11 then return 1
  elseif dt < 0.23 then return 1 - (dt - 0.11) / 0.12 else return 0 end
end

-- level/spectrum of the sound driving the mouth at this instant: (rms, wide)
function Face.measure(sd, pos, sr)
  local N = 512; local n = sd:getSampleCount()
  if pos < 0 or pos >= n then return 0, 0 end
  local re, im, s = {}, {}, 0
  local a = math.max(0, math.min(n - N, math.floor(pos - N / 2)))
  for i = 1, N do local v = (a + i - 1 < n) and sd:getSample(a + i - 1) or 0; s = s + v * v
    re[i] = v * (0.5 - 0.5 * math.cos(2 * math.pi * (i - 1) / (N - 1))); im[i] = 0 end
  fft(re, im)
  local hz = sr / N; local lo, mid, hi = 0, 0, 0
  for k = 2, N / 2 do
    local f = (k - 1) * hz; local p = re[k] * re[k] + im[k] * im[k]
    if f >= 250 and f < 1100 then lo = lo + p elseif f >= 1100 and f < 3200 then mid = mid + p elseif f >= 3200 and f <= 8000 then hi = hi + p end
  end
  local tot = lo + mid + hi + 1e-9
  local wide = math.max(-1, math.min(1, ((mid + 1.4 * hi) - 1.2 * lo) / tot * 1.6))
  return math.sqrt(s / N), wide
end

-- level, wide: from the output currently playing (nil when silent)
function Face:update(dt, level, wide)
  self.t = self.t + dt
  local target = 0
  if level then target = math.max(0, math.min(1, (level - 0.015) * 5.5)) end
  local k = (target > self.open) and 0.55 or 0.28                    -- per-frame attack / release at 60 fps
  k = 1 - (1 - k) ^ (dt * 60)
  self.open = self.open + (target - self.open) * k
  if level then self.wide = self.wide + (wide - self.wide) * (1 - 0.75 ^ (dt * 60)) else self.wide = self.wide * 0.9 ^ (dt * 60) end
  -- blinks every 2.2-5.4 s; 15% chance of a quick double blink 320 ms later
  if self.t >= self.nextBlink then
    self.blinkAt = self.t; self.blinks = (self.blinks or 0) + 1
    self.doubleAt = (love.math.random() < 0.15) and self.t + 0.32 or nil
    self.nextBlink = self.t + 2.2 + love.math.random() * 3.2
  end
  if self.doubleAt and self.t >= self.doubleAt then self.blinkAt = self.t; self.doubleAt = nil end
  self.blink = blinkCurve(self.t - self.blinkAt)
  -- brows: small lift with the mouth plus random kicks (~0.25/s, decaying)
  if love.math.random() < 0.25 * dt then self.kick = 1 end
  self.kick = self.kick * 0.92 ^ (dt * 60)
  self.brow = (0.05 * self.open + 0.04 * self.kick) * self.g.dEye
  self.wiggle = self.wiggle * 0.9 ^ (dt * 60)
end

function Face:draw(x, y, w, h)
  local g = self.g; local cw, ch = g.crop[3], g.crop[4]
  local s = math.min(w / cw, h / ch)
  local bob = math.sin(self.t * 1.6) * 0.012 * h - self.open * 0.02 * h
  local rot = math.sin(self.t * 1.1) * 0.03 + math.sin(self.t * 25) * 0.08 * self.wiggle
  local sc = s * (1 + 0.015 * self.open)
  love.graphics.push(); love.graphics.translate(x + w / 2, y + h / 2 + bob); love.graphics.rotate(rot); love.graphics.scale(sc)
  -- rounded card frame
  love.graphics.setColor(1, 1, 1); love.graphics.rectangle("fill", -cw / 2 - 10 / sc, -ch / 2 - 10 / sc, cw + 20 / sc, ch + 20 / sc, 40 / sc)
  if self.shader then
    if not self.mesh or self.meshW ~= cw or self.meshH ~= ch then
      self.mesh = love.graphics.newMesh({{0, 0, 0, 0}, {cw, 0, 1, 0}, {cw, ch, 1, 1}, {0, ch, 0, 1}}, "fan")
      self.meshW, self.meshH = cw, ch
    end
    local sh = self.shader
    sh:send("T", self.img); sh:send("S", {g.W, g.H}); sh:send("C", g.crop)
    sh:send("M", {g.mx, g.my, g.mw, g.cornerY})
    sh:send("J", {0.5 * g.mw * self.open, self.wide * self.open, g.chinY - 0.15 * g.mw,
                  math.min(g.H + g.mw, g.chinY + math.max(0.9 * g.mw, 1.1 * g.mw * self.open))})
    sh:send("E1", {g.e1x, g.e1y, g.ew, g.eh}); sh:send("E2", {g.e2x, g.e2y, g.ew, g.eh})
    sh:send("BR", {self.blink, self.brow, 0.035 * g.mw * self.open, g.dEye})
    sh:send("BW", {g.b1x, g.b1y, g.b2x, g.b2y})
    love.graphics.setShader(sh); love.graphics.setColor(1, 1, 1)
    love.graphics.draw(self.mesh, -cw / 2, -ch / 2)
    love.graphics.setShader()
  else
    love.graphics.setColor(1, 1, 1)
    love.graphics.draw(self.img, love.graphics.newQuad(g.crop[1], g.crop[2], cw, ch, g.W, g.H), -cw / 2, -ch / 2)
  end
  love.graphics.pop()
  self.box = {x, y, w, h}
end

function Face:hit(px, py) local b = self.box; return b and px >= b[1] and px <= b[1] + b[3] and py >= b[2] and py <= b[2] + b[4] end

return Face
