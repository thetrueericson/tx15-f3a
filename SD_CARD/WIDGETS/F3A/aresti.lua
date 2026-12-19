-- ============================================================================
-- Moteur de dessin Aresti vectoriel pour Widget F3A TX15 (EdgeTX 480x320)
-- Dessine la trajectoire Aresti de chacune des 73 figures (Promo, Nat A,
-- Nat B/A-27, FAI P-27, FAI F-27) directement en vectoriel (zero bitmap).
--
-- Convention Aresti :
--   - Rond plein cyan    : depart de figure
--   - Trait plein blanc  : trajectoire ventre (positive)
--   - Trait tirete ambre : trajectoire dos (negative)
--   - Fleche cyan        : tonneau / fractions de tonneau
--   - Triangle rouge     : declenche (snap roll)
--   - Spirale rouge      : vrille (spin)
--   - Barre verticale    : fin de figure
-- ============================================================================

local M = {}

local RAD = math.pi / 180

-- ----------------------------------------------------------------------------
-- Primitives bas niveau (coordonnees normalisees 0..100 -> rectangle ecran)
-- ----------------------------------------------------------------------------
local function mapPt(nx, ny, bx, by, bw, bh)
  local px = bx + math.floor((nx * bw) / 100 + 0.5)
  local py = by + math.floor((ny * bh) / 100 + 0.5)
  return px, py
end

local function drawThickLine(x1, y1, x2, y2, col, dashed)
  if dashed then
    -- Ligne tiretee nette (compatible tous firmwares EdgeTX couleur)
    local dx = x2 - x1
    local dy = y2 - y1
    local dist = math.sqrt(dx * dx + dy * dy)
    if dist < 2 then return end
    local step = 6
    local n = math.max(1, math.floor(dist / step))
    for i = 0, n - 1, 2 do
      local t1 = i / n
      local t2 = math.min(1, (i + 1) / n)
      local ax = math.floor(x1 + dx * t1 + 0.5)
      local ay = math.floor(y1 + dy * t1 + 0.5)
      local bx = math.floor(x1 + dx * t2 + 0.5)
      local by = math.floor(y1 + dy * t2 + 0.5)
      lcd.drawLine(ax, ay, bx, by, SOLID, col)
    end
  else
    lcd.drawLine(x1, y1, x2, y2, SOLID, col)
    -- Double passe legere pour la lisibilite en plein soleil
    if math.abs(x2 - x1) >= math.abs(y2 - y1) then
      lcd.drawLine(x1, y1 + 1, x2, y2 + 1, SOLID, col)
    else
      lcd.drawLine(x1 + 1, y1, x2 + 1, y2, SOLID, col)
    end
  end
end

local function drawArc(cx, cy, r, a1, a2, bx, by, bw, bh, col, dashed)
  local span = math.abs(a2 - a1)
  local steps = math.max(6, math.floor(span / 15))
  local px, py = nil, nil
  for i = 0, steps do
    local ang = (a1 + (a2 - a1) * (i / steps)) * RAD
    local nx = cx + r * math.cos(ang)
    local ny = cy + r * math.sin(ang)
    local sx, sy = mapPt(nx, ny, bx, by, bw, bh)
    if px ~= nil then
      if (not dashed) or (i % 2 == 1) then
        lcd.drawLine(px, py, sx, sy, SOLID, col)
        lcd.drawLine(px, py + 1, sx, sy + 1, SOLID, col)
      end
    end
    px, py = sx, sy
  end
end

-- Symbole de tonneau / declenche / tranche sur un point de la trajectoire
local function drawRollMark(nx, ny, style, bx, by, bw, bh, pal)
  local sx, sy = mapPt(nx, ny, bx, by, bw, bh)
  if style == "s" then
    -- Declenche (triangle rouge vif)
    lcd.drawLine(sx - 5, sy + 4, sx, sy - 5, SOLID, pal.red)
    lcd.drawLine(sx, sy - 5, sx + 5, sy + 4, SOLID, pal.red)
    lcd.drawLine(sx - 5, sy + 4, sx + 5, sy + 4, SOLID, pal.red)
    lcd.drawFilledRectangle(sx - 2, sy - 1, 5, 4, pal.red)
  elseif style == "k" then
    -- Vol tranche (double barre verte)
    lcd.drawLine(sx - 5, sy - 4, sx + 5, sy - 4, SOLID, pal.green)
    lcd.drawLine(sx - 5, sy + 4, sx + 5, sy + 4, SOLID, pal.green)
  elseif style == "q" then
    -- Quarts / huitiemes (losange cyan)
    lcd.drawLine(sx, sy - 4, sx + 4, sy, SOLID, pal.accent)
    lcd.drawLine(sx + 4, sy, sx, sy + 4, SOLID, pal.accent)
    lcd.drawLine(sx, sy + 4, sx - 4, sy, SOLID, pal.accent)
    lcd.drawLine(sx - 4, sy, sx, sy - 4, SOLID, pal.accent)
  elseif style == "h" then
    -- Demi-tonneau (arc/fleche simple cyan)
    lcd.drawLine(sx - 4, sy - 3, sx + 4, sy + 3, SOLID, pal.accent)
    lcd.drawLine(sx + 4, sy - 3, sx - 4, sy + 3, SOLID, pal.accent)
  else
    -- Tonneau complet / multiple (double fleche cyan bien visible)
    lcd.drawRectangle(sx - 4, sy - 4, 9, 9, pal.accent, 1)
    lcd.drawLine(sx - 4, sy, sx + 4, sy, SOLID, pal.accent)
  end
end

-- Symbole de vrille verticale (zigzag rouge descendant)
local function drawSpin(nx, ny1, ny2, bx, by, bw, bh, pal)
  local sx, sy1 = mapPt(nx, ny1, bx, by, bw, bh)
  local _, sy2 = mapPt(nx, ny2, bx, by, bw, bh)
  local steps = 5
  local dy = (sy2 - sy1) / steps
  local px, py = sx, sy1
  for i = 1, steps do
    local dir = (i % 2 == 1) and 6 or -6
    local tx = sx + dir
    local ty = math.floor(sy1 + dy * i + 0.5)
    lcd.drawLine(px, py, tx, ty, SOLID, pal.red)
    px, py = tx, ty
  end
  lcd.drawLine(px, py, sx, sy2, SOLID, pal.red)
end

-- Point de depart (rond plein cyan) et barre de fin (trait vertical blanc)
local function drawStart(nx, ny, bx, by, bw, bh, pal)
  local sx, sy = mapPt(nx, ny, bx, by, bw, bh)
  lcd.drawFilledRectangle(sx - 3, sy - 3, 7, 7, pal.accent)
end

local function drawEnd(nx, ny, bx, by, bw, bh, pal)
  local sx, sy = mapPt(nx, ny, bx, by, bw, bh)
  lcd.drawLine(sx, sy - 6, sx, sy + 6, SOLID, pal.white)
  lcd.drawLine(sx + 1, sy - 6, sx + 1, sy + 6, SOLID, pal.white)
end

-- ----------------------------------------------------------------------------
-- Constructeurs de formes Aresti classiques
-- ----------------------------------------------------------------------------
local function addLine(ops, x1, y1, x2, y2, inv)
  ops[#ops + 1] = { "L", x1, y1, x2, y2, inv and 1 or 0 }
end

local function addArc(ops, cx, cy, r, a1, a2, inv)
  ops[#ops + 1] = { "A", cx, cy, r, a1, a2, inv and 1 or 0 }
end

local function addRoll(ops, x, y, style)
  ops[#ops + 1] = { "R", x, y, style or "r" }
end

local function addSpin(ops, x, y1, y2)
  ops[#ops + 1] = { "SP", x, y1, y2 }
end

local function addStartEnd(ops, sx, sy, ex, ey)
  ops[#ops + 1] = { "S", sx, sy }
  ops[#ops + 1] = { "E", ex, ey }
end

-- 1) Ligne droite / combinaison de tonneaux (avec ou sans dos)
local function mkRollLine(invStart, invMid, invEnd, marks)
  local ops = {}
  addLine(ops, 8, 52, 34, 52, invStart)
  addLine(ops, 34, 52, 66, 52, invMid)
  addLine(ops, 66, 52, 92, 52, invEnd)
  if marks then
    for i = 1, #marks do
      addRoll(ops, marks[i][1], 52, marks[i][2])
    end
  end
  addStartEnd(ops, 8, 52, 92, 52)
  return ops
end

-- 2) Humpty-Bump (entree bas, montee verticale, 1/2 boucle sommet, descente, sortie bas)
local function mkHumpty(invIn, invOut, upRoll, downRoll)
  local ops = {}
  addLine(ops, 8, 86, 26, 86, invIn)
  addArc(ops, 26, 74, 12, 90, 0, invIn)
  addLine(ops, 38, 74, 38, 26, false)
  addArc(ops, 50, 26, 12, 180, 360, false)
  addLine(ops, 62, 26, 62, 74, false)
  addArc(ops, 74, 74, 12, 180, 90, invOut)
  addLine(ops, 74, 86, 92, 86, invOut)
  if upRoll then addRoll(ops, 38, 50, upRoll) end
  if downRoll then addRoll(ops, 62, 50, downRoll) end
  addStartEnd(ops, 8, 86, 92, 86)
  return ops
end

-- 3) Trombone (depart haut ou bas -> 45 deg -> 1/2 boucle -> descente/sortie)
local function mkTrombone(invIn, invOut, r1, r2, topMark)
  local ops = {}
  addLine(ops, 8, 82, 26, 82, invIn)
  addLine(ops, 26, 82, 64, 26, invIn)
  addArc(ops, 74, 34, 14, 225, 405, false)
  addLine(ops, 84, 44, 56, 82, false)
  addLine(ops, 56, 82, 16, 82, invOut)
  if r1 then addRoll(ops, 45, 54, r1) end
  if r2 then addRoll(ops, 70, 63, r2) end
  if topMark then addRoll(ops, 80, 20, topMark) end
  addStartEnd(ops, 8, 82, 16, 82)
  return ops
end

-- 4) Triangle (pointe en haut ou pointe en bas)
local function mkTriangle(apexDown, invOut, marks)
  local ops = {}
  if apexDown then
    -- Entree haut, descente 45, remontee 45, base horizontale en haut
    addLine(ops, 8, 22, 24, 22, false)
    addLine(ops, 24, 22, 50, 82, false)
    addLine(ops, 50, 82, 76, 22, false)
    addLine(ops, 76, 22, 24, 22, false)
    addLine(ops, 76, 22, 92, 22, invOut)
    addStartEnd(ops, 8, 22, 92, 22)
  else
    -- Entree bas, montee 45, descente 45, sortie bas
    addLine(ops, 8, 84, 24, 84, false)
    addLine(ops, 24, 84, 50, 18, false)
    addLine(ops, 50, 18, 76, 84, false)
    addLine(ops, 76, 84, 92, 84, invOut)
    addStartEnd(ops, 8, 84, 92, 84)
  end
  if marks then
    for i = 1, #marks do
      addRoll(ops, marks[i][1], marks[i][2], marks[i][3])
    end
  end
  return ops
end

-- 5) Aileron de requin (normal: vert up + 45 down | inverse: 45 up + vert down)
local function mkSharkFin(reverse, invOut, r1, r2)
  local ops = {}
  if reverse then
    addLine(ops, 8, 84, 22, 84, false)
    addLine(ops, 22, 84, 68, 18, false)
    addLine(ops, 68, 18, 68, 84, false)
    addLine(ops, 68, 84, 92, 84, invOut)
    if r1 then addRoll(ops, 45, 51, r1) end
    if r2 then addRoll(ops, 68, 52, r2) end
    addStartEnd(ops, 8, 84, 92, 84)
  else
    addLine(ops, 8, 84, 30, 84, false)
    addLine(ops, 30, 84, 30, 18, false)
    addLine(ops, 30, 18, 76, 84, false)
    addLine(ops, 76, 84, 92, 84, invOut)
    if r1 then addRoll(ops, 30, 52, r1) end
    if r2 then addRoll(ops, 53, 51, r2) end
    addStartEnd(ops, 8, 84, 92, 84)
  end
  return ops
end

-- 6) Demi-boucle carree (bas -> haut ou haut -> bas)
local function mkHalfSquare(invOut, rUp, rTop)
  local ops = {}
  addLine(ops, 14, 84, 66, 84, false)
  addArc(ops, 66, 72, 12, 90, 0, false)
  addLine(ops, 78, 72, 78, 28, false)
  addArc(ops, 66, 28, 12, 0, -90, invOut)
  addLine(ops, 66, 16, 14, 16, invOut)
  if rUp then addRoll(ops, 78, 50, rUp) end
  if rTop then addRoll(ops, 42, 16, rTop) end
  addStartEnd(ops, 14, 84, 14, 16)
  return ops
end

-- 7) Demi-boucle carree sur pointe (45 deg)
local function mkHalfDiamond(invOut, r1, r2)
  local ops = {}
  addLine(ops, 14, 84, 48, 84, false)
  addLine(ops, 48, 84, 82, 50, false)
  addLine(ops, 82, 50, 48, 16, false)
  addLine(ops, 48, 16, 14, 16, invOut)
  if r1 then addRoll(ops, 65, 67, r1) end
  if r2 then addRoll(ops, 65, 33, r2) end
  addStartEnd(ops, 14, 84, 14, 16)
  return ops
end

-- 8) Boucle ronde (depart bas ou depart haut)
local function mkLoop(fromTop, invTop, marks)
  local ops = {}
  if fromTop then
    addLine(ops, 10, 18, 50, 18, true)
    addArc(ops, 50, 50, 32, -90, 270, false)
    addLine(ops, 50, 18, 90, 18, invTop)
    addStartEnd(ops, 10, 18, 90, 18)
  else
    addLine(ops, 10, 82, 50, 82, false)
    addArc(ops, 50, 50, 32, 90, -270, false)
    addLine(ops, 50, 82, 90, 82, false)
    addStartEnd(ops, 10, 82, 90, 82)
  end
  if marks then
    for i = 1, #marks do
      addRoll(ops, marks[i][1], marks[i][2], marks[i][3])
    end
  end
  return ops
end

-- 9) Boucle carree (depart haut ou bas)
local function mkSquareLoop(fromTop, marks)
  local ops = {}
  local yEntry = fromTop and 18 or 82
  addLine(ops, 8, yEntry, 26, yEntry, fromTop)
  addLine(ops, 26, 18, 74, 18, false)
  addLine(ops, 74, 18, 74, 82, false)
  addLine(ops, 74, 82, 26, 82, false)
  addLine(ops, 26, 82, 26, 18, false)
  addLine(ops, 74, yEntry, 92, yEntry, false)
  if marks then
    for i = 1, #marks do
      addRoll(ops, marks[i][1], marks[i][2], marks[i][3])
    end
  end
  addStartEnd(ops, 8, yEntry, 92, yEntry)
  return ops
end

-- 10) Boucle carree sur pointe (losange, depart haut)
local function mkDiamondLoop(invOut, marks)
  local ops = {}
  addLine(ops, 10, 16, 50, 16, true)
  addLine(ops, 50, 16, 82, 50, false)
  addLine(ops, 82, 50, 50, 84, false)
  addLine(ops, 50, 84, 18, 50, false)
  addLine(ops, 18, 50, 50, 16, false)
  addLine(ops, 50, 16, 90, 16, invOut)
  if marks then
    for i = 1, #marks do
      addRoll(ops, marks[i][1], marks[i][2], marks[i][3])
    end
  end
  addStartEnd(ops, 10, 16, 90, 16)
  return ops
end

-- 11) Demi huit cubain (depart bas ou depart haut)
local function mkHalfCuban(fromTop, mark)
  local ops = {}
  if fromTop then
    addLine(ops, 10, 22, 66, 22, true)
    addArc(ops, 66, 44, 22, -90, 135, false)
    addLine(ops, 50, 60, 20, 22, false)
    addLine(ops, 20, 22, 10, 22, false)
    if mark then addRoll(ops, 35, 41, mark) end
    addStartEnd(ops, 10, 22, 10, 22)
  else
    addLine(ops, 10, 80, 66, 80, false)
    addArc(ops, 66, 56, 24, 90, -135, false)
    addLine(ops, 49, 39, 20, 80, false)
    addLine(ops, 20, 80, 10, 80, false)
    if mark then addRoll(ops, 34, 60, mark) end
    addStartEnd(ops, 10, 80, 10, 80)
  end
  return ops
end

-- 12) Vrille (depart haut, chute verticale en spirale, sortie basse)
local function mkSpinFig(invOut)
  local ops = {}
  addLine(ops, 12, 20, 48, 20, false)
  addSpin(ops, 48, 22, 74)
  addArc(ops, 60, 74, 12, 180, 90, invOut)
  addLine(ops, 60, 86, 88, 86, invOut)
  addStartEnd(ops, 12, 20, 88, 86)
  return ops
end

-- 13) Chapeau (Top Hat)
local function mkTopHat(invOut, rUp, rDown)
  local ops = {}
  addLine(ops, 8, 84, 26, 84, false)
  addLine(ops, 26, 84, 26, 20, false)
  addLine(ops, 26, 20, 74, 20, false)
  addLine(ops, 74, 20, 74, 84, false)
  addLine(ops, 74, 84, 92, 84, invOut)
  if rUp then addRoll(ops, 26, 52, rUp) end
  if rDown then addRoll(ops, 74, 52, rDown) end
  addStartEnd(ops, 8, 84, 92, 84)
  return ops
end

-- 14) Figure M (deux renversements + 1/2 boucle basse)
local function mkFigureM(rMark)
  local ops = {}
  addLine(ops, 6, 82, 20, 82, false)
  addLine(ops, 20, 82, 20, 18, false)
  addArc(ops, 27, 18, 7, 180, 360, false)
  addLine(ops, 34, 18, 34, 72, false)
  addArc(ops, 50, 72, 16, 180, 0, true)
  addLine(ops, 66, 72, 66, 18, false)
  addArc(ops, 73, 18, 7, 180, 360, false)
  addLine(ops, 80, 18, 80, 82, false)
  addLine(ops, 80, 82, 94, 82, false)
  if rMark then
    addRoll(ops, 20, 50, rMark)
    addRoll(ops, 34, 46, rMark)
    addRoll(ops, 66, 46, rMark)
    addRoll(ops, 80, 50, rMark)
  end
  addStartEnd(ops, 6, 82, 94, 82)
  return ops
end

-- 15) Figure ET (normal ou inverse)
local function mkFigureET(reverse, invIn, invOut, r1, r2)
  local ops = {}
  if reverse then
    addLine(ops, 10, 84, 28, 84, invIn)
    addLine(ops, 28, 84, 28, 20, false)
    addArc(ops, 40, 20, 12, 180, 315, false)
    addLine(ops, 48, 12, 84, 84, false)
    addLine(ops, 84, 84, 16, 84, invOut)
    if r1 then addRoll(ops, 28, 52, r1) end
    if r2 then addRoll(ops, 66, 48, r2) end
    addStartEnd(ops, 10, 84, 16, 84)
  else
    addLine(ops, 10, 84, 26, 84, invIn)
    addLine(ops, 26, 84, 74, 20, false)
    addLine(ops, 74, 20, 14, 20, invOut)
    if r1 then addRoll(ops, 50, 52, r1) end
    if r2 then addRoll(ops, 44, 20, r2) end
    addStartEnd(ops, 10, 84, 14, 20)
  end
  return ops
end

-- 16) Renversement central (Stall turn)
local function mkStallTurn()
  local ops = {}
  addLine(ops, 10, 84, 42, 84, false)
  addArc(ops, 42, 72, 12, 90, 0, false)
  addLine(ops, 54, 72, 54, 18, false)
  addArc(ops, 61, 18, 7, 180, 360, false)
  addLine(ops, 68, 18, 68, 72, false)
  addArc(ops, 80, 72, 12, 180, 90, false)
  addLine(ops, 80, 84, 92, 84, false)
  addStartEnd(ops, 10, 84, 92, 84)
  return ops
end

-- 17) Gold Ball / Cercle en tonneaux + boucle (F-27)
local function mkGoldBall()
  local ops = {}
  addLine(ops, 8, 22, 26, 22, true)
  addLine(ops, 26, 22, 26, 74, false)
  addArc(ops, 50, 54, 24, 180, 360, true)
  addLine(ops, 74, 74, 74, 22, false)
  addLine(ops, 74, 22, 92, 22, true)
  addRoll(ops, 26, 48, "q")
  addRoll(ops, 50, 30, "h")
  addRoll(ops, 74, 48, "q")
  addStartEnd(ops, 8, 22, 92, 22)
  return ops
end

local function mkRollingCircleLoop()
  local ops = {}
  -- Cercle horizontal en perspective + boucle en tonneaux
  addArc(ops, 34, 62, 22, 0, 360, false)
  addArc(ops, 68, 46, 24, 90, -270, false)
  addRoll(ops, 34, 40, "r")
  addRoll(ops, 68, 22, "r")
  addStartEnd(ops, 10, 62, 92, 70)
  return ops
end

-- 18) Figures Promotion specifiques (decollage, 360, double immelmann, circuit, atterrissage)
local function mkTakeoff()
  local ops = {}
  addLine(ops, 10, 82, 42, 82, false)
  addLine(ops, 42, 82, 76, 36, false)
  addLine(ops, 76, 36, 92, 36, false)
  addStartEnd(ops, 10, 82, 92, 36)
  return ops
end

local function mkLanding()
  local ops = {}
  addLine(ops, 10, 32, 28, 32, false)
  addLine(ops, 28, 32, 64, 82, false)
  addLine(ops, 64, 82, 92, 82, false)
  addStartEnd(ops, 10, 32, 92, 82)
  return ops
end

local function mkTurn360()
  local ops = {}
  addLine(ops, 8, 66, 30, 66, false)
  addArc(ops, 50, 50, 24, 140, 500, false)
  addLine(ops, 70, 66, 92, 66, false)
  addStartEnd(ops, 8, 66, 92, 66)
  return ops
end

local function mkDoubleHalfLoop()
  local ops = {}
  addLine(ops, 10, 76, 68, 76, false)
  addArc(ops, 68, 52, 24, 90, -90, false)
  addLine(ops, 68, 28, 32, 28, true)
  addArc(ops, 32, 52, 24, 270, 90, false)
  addLine(ops, 32, 76, 90, 76, false)
  addStartEnd(ops, 10, 76, 90, 76)
  return ops
end

local function mkRectCircuit()
  local ops = {}
  addLine(ops, 18, 24, 82, 24, false)
  addLine(ops, 82, 24, 82, 76, false)
  addLine(ops, 82, 76, 18, 76, false)
  addLine(ops, 18, 76, 18, 34, false)
  addStartEnd(ops, 18, 24, 18, 34)
  return ops
end

-- ----------------------------------------------------------------------------
-- Table des 73 figures indexees par code wav (construit a la demande et mis en cache)
-- ----------------------------------------------------------------------------
local CACHE = {}

local BUILDERS = {
  -- 1. FFAM Promotion (9)
  pr_01 = function() return mkTakeoff() end,
  pr_02 = function() return mkTurn360() end,
  pr_03 = function() return mkRollLine(false, false, false, { {50, "r"} }) end,
  pr_04 = function() return mkLoop(false, false, nil) end,
  pr_05 = function() return mkRollLine(false, true, false, { {30, "h"}, {70, "h"} }) end,
  pr_06 = function() return mkDoubleHalfLoop() end,
  pr_07 = function() return mkRollLine(false, false, false, { {35, "r"}, {65, "r"} }) end,
  pr_08 = function() return mkRectCircuit() end,
  pr_09 = function() return mkLanding() end,

  -- 2. FFAM Nationale A 2026-2027 (13)
  na_01 = function() return mkHumpty(false, false, nil, nil) end,
  na_02 = function() return mkHalfCuban(false, "h") end,
  na_03 = function() return mkTriangle(true, false, { {50, 22, "r"} }) end,
  na_04 = function() return mkSharkFin(false, false, nil, "h") end,
  na_05 = function() return mkRollLine(false, false, false, { {50, "r"} }) end,
  na_06 = function() return mkHalfSquare(true, nil, nil) end,
  na_07 = function() return mkLoop(true, true, nil) end,
  na_08 = function() return mkFigureET(true, true, false, nil, nil) end,
  na_09 = function() return mkSpinFig(false) end,
  na_10 = function() return mkTopHat(false, "h", nil) end,
  na_11 = function() return mkRollLine(false, true, false, { {28, "h"}, {72, "h"} }) end,
  na_12 = function() return mkHumpty(false, false, "h", nil) end,
  na_13 = function() return mkStallTurn() end,

  -- 3. FFAM Nationale B / FAI A-27 2026-2027 (17)
  a2_01 = function() return mkHumpty(false, true, "h", nil) end,
  a2_02 = function() return mkTrombone(true, false, nil, "r", nil) end,
  a2_03 = function() return mkTriangle(false, true, { {44, 34, "q"}, {56, 34, "q"} }) end,
  a2_04 = function() return mkSharkFin(true, false, nil, nil) end,
  a2_05 = function() return mkRollLine(false, false, false, { {26, "q"}, {42, "q"}, {58, "q"}, {74, "q"} }) end,
  a2_06 = function() return mkHalfSquare(true, nil, nil) end,
  a2_07 = function() return mkDiamondLoop(true, { {66, 33, "h"}, {34, 67, "h"} }) end,
  a2_08 = function() return mkHalfCuban(true, nil) end,
  a2_09 = function() return mkSpinFig(false) end,
  a2_10 = function() return mkTopHat(false, "h", nil) end,
  a2_11 = function() return mkRollLine(false, false, false, { {38, "h"}, {62, "h"} }) end,
  a2_12 = function() return mkHumpty(false, false, "h", nil) end,
  a2_13 = function() return mkFigureM("q") end,
  a2_14 = function() return mkHalfDiamond(true, nil, nil) end,
  a2_15 = function() return mkSquareLoop(true, { {74, 50, "h"} }) end,
  a2_16 = function() return mkFigureET(true, false, false, "h", nil) end,
  a2_17 = function() return mkLoop(false, false, { {36, 22, "q"}, {50, 18, "k"}, {64, 22, "q"} }) end,

  -- 4. FAI P-27 2026-2027 (17)
  p2_01 = function() return mkHumpty(false, true, "h", "q") end,
  p2_02 = function() return mkTrombone(true, false, "h", "r", nil) end,
  p2_03 = function() return mkTriangle(false, true, { {36, 52, "h"}, {50, 24, "q"}, {64, 52, "h"} }) end,
  p2_04 = function() return mkSharkFin(true, false, nil, "r") end,
  p2_05 = function() return mkRollLine(false, false, false, { {28, "q"}, {50, "s"}, {72, "q"} }) end,
  p2_06 = function() return mkHalfSquare(true, "r", nil) end,
  p2_07 = function() return mkDiamondLoop(true, { {66, 33, "h"}, {34, 67, "h"} }) end,
  p2_08 = function() return mkHalfCuban(true, "h") end,
  p2_09 = function() return mkSpinFig(false) end,
  p2_10 = function() return mkTopHat(true, "q", "h") end,
  p2_11 = function() return mkRollLine(false, true, true, { {26, "q"}, {50, "q"}, {74, "q"} }) end,
  p2_12 = function() return mkHumpty(true, false, "q", "h") end,
  p2_13 = function() return mkFigureM("q") end,
  p2_14 = function() return mkHalfDiamond(true, "h", "h") end,
  p2_15 = function() return mkSquareLoop(true, { {26, 50, "q"}, {50, 82, "k"}, {74, 50, "q"} }) end,
  p2_16 = function() return mkFigureET(true, false, false, "h", "r") end,
  p2_17 = function() return mkLoop(false, false, { {32, 26, "h"}, {68, 26, "h"} }) end,

  -- 5. FAI F-27 2026-2027 (17)
  f2_01 = function() return mkSquareLoop(false, { {50, 82, "s"}, {74, 50, "q"}, {50, 18, "s"}, {26, 50, "q"} }) end,
  f2_02 = function() return mkSharkFin(true, true, "q", "q") end,
  f2_03 = function() return mkRollLine(false, true, true, { {28, "r"}, {50, "r"}, {72, "r"} }) end,
  f2_04 = function() return mkFigureET(false, false, false, "h", "q") end,
  f2_05 = function() return mkTriangle(false, true, { {32, 62, "q"}, {44, 34, "h"}, {56, 34, "h"}, {68, 62, "q"} }) end,
  f2_06 = function() return mkHalfCuban(false, "s") end,
  f2_07 = function() return mkLoop(false, false, { {26, 34, "h"}, {50, 18, "s"}, {74, 34, "h"} }) end,
  f2_08 = function() return mkHalfSquare(true, "h", "h") end,
  f2_09 = function() return mkSpinFig(true) end,
  f2_10 = function() return mkTrombone(true, false, "q", "q", "k") end,
  f2_11 = function() return mkRollingCircleLoop() end,
  f2_12 = function() return mkFigureET(false, true, true, "q", "h") end,
  f2_13 = function() return mkGoldBall() end,
  f2_14 = function() return mkHalfDiamond(false, "q", "q") end,
  f2_15 = function() return mkRollLine(false, false, true, { {28, "q"}, {50, "s"}, {72, "q"} }) end,
  f2_16 = function() return mkHalfSquare(true, "s", nil) end,
  f2_17 = function() return mkHumpty(false, false, "h", "h") end,
}

-- ----------------------------------------------------------------------------
-- Point d'entree principal : dessine le schema Aresti de la figure `wav`
-- dans le rectangle (x, y, w, h)
-- ----------------------------------------------------------------------------
function M.draw(wav, x, y, w, h, pal)
  -- Fond blueprint sombre + ligne d'horizon centrale discrete
  lcd.drawFilledRectangle(x, y, w, h, pal.bg)
  lcd.drawRectangle(x, y, w, h, pal.border, 1)
  lcd.drawLine(x + 4, y + math.floor(h / 2), x + w - 5, y + math.floor(h / 2), DOTTED or SOLID, pal.dim)

  local ops = CACHE[wav]
  if not ops then
    local fn = BUILDERS[wav]
    if fn then
      ops = fn()
      CACHE[wav] = ops
    else
      return
    end
  end

  local pad = 5
  local bx = x + pad
  local by = y + pad
  local bw = w - pad * 2
  local bh = h - pad * 2

  for i = 1, #ops do
    local op = ops[i]
    local kind = op[1]
    if kind == "L" then
      local sx1, sy1 = mapPt(op[2], op[3], bx, by, bw, bh)
      local sx2, sy2 = mapPt(op[4], op[5], bx, by, bw, bh)
      local inv = (op[6] == 1)
      drawThickLine(sx1, sy1, sx2, sy2, inv and pal.amber or pal.white, inv)
    elseif kind == "A" then
      local inv = (op[7] == 1)
      drawArc(op[2], op[3], op[4], op[5], op[6], bx, by, bw, bh, inv and pal.amber or pal.white, inv)
    elseif kind == "R" then
      drawRollMark(op[2], op[3], op[4], bx, by, bw, bh, pal)
    elseif kind == "SP" then
      drawSpin(op[2], op[3], op[4], bx, by, bw, bh, pal)
    elseif kind == "S" then
      drawStart(op[2], op[3], bx, by, bw, bh, pal)
    elseif kind == "E" then
      drawEnd(op[2], op[3], bx, by, bw, bh, pal)
    end
  end
end

return M
