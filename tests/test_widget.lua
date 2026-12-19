-- ============================================================================
-- Banc de test & simulateur EdgeTX 480x320 pour le widget F3A TX15
-- ============================================================================

local ROOT = arg and arg[1] or "SD_CARD"

-- 1. Constantes EdgeTX
LCD_W = 480
LCD_H = 320
VALUE = 1
SOURCE = 2
BOOL = 3
COLOR = 4
STRING = 5

SMLSIZE = 1
MIDSIZE = 2
DBLSIZE = 4
XXLSIZE = 8
BOLD    = 16
CENTER  = 32
RIGHT   = 64
SOLID   = 1
DOTTED  = 2

EVT_TOUCH_FIRST       = 101
EVT_TOUCH_TAP         = 102
EVT_TOUCH_SLIDE       = 103
EVT_TOUCH_BREAK       = 104
EVT_VIRTUAL_NEXT      = 201
EVT_VIRTUAL_PREV      = 202
EVT_VIRTUAL_ENTER     = 203
EVT_VIRTUAL_NEXT_PAGE = 204
EVT_VIRTUAL_PREV_PAGE = 205

-- 2. Etat simule de la radio
local sim = {
  time = 1000,
  sensors = {
    VFAS = 39.6,
    RxBt = 7.4,
    RQly = 98,
    ["tx-voltage"] = 7.9,
  },
  switches = {
    sb = 0,      -- SB milieu par defaut
    se = -1024,  -- SE desarme (SAFE) par defaut
  },
  timers = {
    [0] = { name = "VOL F3A", start = 480, value = 412 },
    [1] = { name = "MOT",     start = 0,   value = 185 },
  },
  fmIdx = 0,
  fmName = "NORMAL",
  wavExists = false,
  playedFiles = {},
  playedNumbers = {},
  playedTones = {},
  drawOps = 0,
}

-- 3. Mocks des API EdgeTX
lcd = {
  RGB = function(r, g, b)
    return (r * 65536) + (g * 256) + b
  end,
  drawFilledRectangle = function(x, y, w, h, col)
    assert(type(x) == "number" and type(y) == "number" and type(w) == "number" and type(h) == "number", "drawFilledRectangle args")
    sim.drawOps = sim.drawOps + 1
  end,
  drawRectangle = function(x, y, w, h, col, t)
    assert(type(x) == "number" and type(y) == "number", "drawRectangle args")
    sim.drawOps = sim.drawOps + 1
  end,
  drawLine = function(x1, y1, x2, y2, pat, col)
    assert(pat == SOLID or pat == DOTTED, "drawLine pattern must be SOLID or DOTTED")
    sim.drawOps = sim.drawOps + 1
  end,
  drawText = function(x, y, txt, flags)
    assert(type(txt) == "string", "drawText expects string, got " .. type(txt))
    sim.drawOps = sim.drawOps + 1
  end,
  sizeText = function(txt, flags)
    local cw = 8
    if flags == SMLSIZE then cw = 6 elseif flags == MIDSIZE then cw = 11 end
    return #txt * cw, 16
  end,
}

model = {
  getTimer = function(idx)
    return sim.timers[idx]
  end,
}

function getTime() return sim.time end
function getFlightMode() return sim.fmIdx, sim.fmName end

function getFieldInfo(name)
  if sim.sensors[name] ~= nil then
    return { id = name, name = name }
  end
  return nil
end

function getValue(src)
  if sim.switches[src] ~= nil then
    return sim.switches[src]
  end
  return sim.sensors[src]
end

function fstat(path)
  if sim.wavExists then
    return { size = 12345 }
  end
  return nil
end

function playFile(path)
  sim.playedFiles[#sim.playedFiles + 1] = path
end

function playNumber(val, unit)
  sim.playedNumbers[#sim.playedNumbers + 1] = val
end

function playTone(freq, dur, pause, flags)
  sim.playedTones[#sim.playedTones + 1] = { freq = freq, dur = dur }
end

function loadScript(path)
  -- Redirige /WIDGETS/F3A/... vers le dossier local SD_CARD/WIDGETS/F3A/...
  local localPath = ROOT .. path
  return loadfile(localPath)
end

-- 4. Execution des tests
local function assertEq(actual, expected, msg)
  if actual ~= expected then
    error(string.format("FAIL [%s]: expected '%s', got '%s'", msg, tostring(expected), tostring(actual)))
  end
end

print("=== Test 1 : Chargement du widget et catalogue schedules.lua ===")
local widgetDef = assert(loadScript("/WIDGETS/F3A/main.lua"))()
assertEq(widgetDef.name, "F3A TX15", "widget name")
assert(#widgetDef.options <= 5, "EdgeTX 2.10 compat: <= 5 options")
for i, opt in ipairs(widgetDef.options) do
  assert(#opt[1] <= 10, "option name <= 10 chars: " .. opt[1])
  assert(not opt[1]:find(" "), "no spaces in option name: " .. opt[1])
end

local w = widgetDef.create({ x = 0, y = 0, w = 480, h = 272 }, {
  Prog = 4,
  SwFig = 0,   -- Auto SB
  SwArm = 0,   -- Auto SE
  BattSrc = 0,
  Cells = 0,
})
assert(#w.schedules == 5, "5 schedules expected")

local wavSeen = {}
for si, sched in ipairs(w.schedules) do
  local sumK = 0
  for mi, m in ipairs(sched.maneuvers) do
    assertEq(m.n, mi, "sequential numbering in " .. sched.id)
    assert(#m.wav <= 8, "8.3 wav filename: " .. m.wav)
    assert(not wavSeen[m.wav], "duplicate wav name: " .. m.wav)
    wavSeen[m.wav] = true
    sumK = sumK + m.k
  end
  assertEq(sumK, sched.totalK, "total K check for " .. sched.id)
  print(string.format("  OK %-14s : %2d figures, Total K = %d", sched.short, #sched.maneuvers, sumK))
end

print("=== Test 2 : Rendu dans tous les formats de zones TX15 ===")
-- Plein ecran tactile 480x320
sim.drawOps = 0
widgetDef.refresh(w, 0, nil)
assert(sim.drawOps > 25, "fullscreen draw ops")
assertEq(w.cells, 10, "auto-detect 10S from 39.6V")
assert(math.abs(w.cellV - 3.96) < 0.01, "cellV 3.96V")

-- Grande zone dashboard (480x272)
sim.drawOps = 0
widgetDef.refresh(w, nil, nil)
assert(sim.drawOps > 20, "large zone draw ops")

-- Zone moyenne (230x140)
w.zone = { x = 10, y = 40, w = 230, h = 140 }
sim.drawOps = 0
widgetDef.refresh(w, nil, nil)
assert(sim.drawOps > 8, "medium zone draw ops")

-- Zone compacte (160x80)
w.zone = { x = 10, y = 40, w = 160, h = 80 }
sim.drawOps = 0
widgetDef.refresh(w, nil, nil)
assert(sim.drawOps > 4, "compact zone draw ops")
print("  OK tous les modes d'affichage (480x320, 480x272, 230x140, 160x80)")

print("=== Test 3 : Inter 3 pos SB (milieu/tire/pousse) & Armement SE ===")
assertEq(w.maneuverIdx, 1, "start at maneuver 1")
assertEq(w.armed, false, "SE starts SAFE")

-- SB au milieu -> rien
sim.switches.sb = 0
widgetDef.background(w)
assertEq(w.maneuverIdx, 1, "SB middle -> no change")

-- SB tire (+1024) -> figure suivante (2) immediatement + repli playNumber
sim.time = sim.time + 20
sim.switches.sb = 1024
widgetDef.background(w)
assertEq(w.maneuverIdx, 2, "SB pulled -> maneuver 2")
assertEq(sim.playedNumbers[#sim.playedNumbers], 2, "fallback voice says 2")

-- Rester tire ne doit pas redemarrer une autre figure
sim.time = sim.time + 50
widgetDef.background(w)
assertEq(w.maneuverIdx, 2, "SB held pulled -> stays on 2")

-- Retour au milieu puis tire a nouveau avec WAV presents -> figure 3 via playFile
sim.wavExists = true
sim.switches.sb = 0
widgetDef.background(w)
sim.time = sim.time + 20
sim.switches.sb = 1024
widgetDef.background(w)
assertEq(w.maneuverIdx, 3, "SB middle -> pulled -> maneuver 3")
assertEq(sim.playedFiles[#sim.playedFiles], "/SOUNDS/fr/f3a/p2_03.wav", "playFile p2_03.wav")

-- Retour au milieu puis pousse (-1024) -> figure precedente (2)
sim.switches.sb = 0
widgetDef.background(w)
sim.time = sim.time + 20
sim.switches.sb = -1024
widgetDef.background(w)
assertEq(w.maneuverIdx, 2, "SB pushed -> maneuver 2")

-- Retour milieu -> rien
sim.switches.sb = 0
widgetDef.background(w)
assertEq(w.maneuverIdx, 2, "SB back to middle -> stays on 2")

-- Test SE armement
sim.switches.se = 1024
widgetDef.background(w)
assertEq(w.armed, true, "SE down -> ARME")
sim.switches.se = -1024
widgetDef.background(w)
assertEq(w.armed, false, "SE up -> SAFE")
print("  OK inter 3 pos SB (milieu=rien, tire=suivante, pousse=precedente) et SE (ARME/SAFE)")

print("=== Test 4 : Tactile plein ecran (boutons + swipe + mute + prog) ===")
-- RAZ pour repartir de 1
widgetDef.refresh(w, EVT_TOUCH_TAP, { x = 440, y = 290 })
assertEq(w.maneuverIdx, 1, "Tap RAZ -> 1")
-- Bouton SUIV >> (x=250, y=290)
widgetDef.refresh(w, EVT_TOUCH_TAP, { x = 250, y = 290 })
assertEq(w.maneuverIdx, 2, "Tap SUIV -> 2")
-- Swipe gauche -> 3
sim.time = sim.time + 50
widgetDef.refresh(w, EVT_TOUCH_SLIDE, { swipeLeft = true })
assertEq(w.maneuverIdx, 3, "Swipe left -> 3")
-- Bouton PROG (x=360, y=290) -> passe de P-27 (4) a F-27 (5) et RAZ figure 1
widgetDef.refresh(w, EVT_TOUCH_TAP, { x = 360, y = 290 })
assertEq(w.progIdx, 5, "Tap PROG -> F-27 (5)")
assertEq(w.maneuverIdx, 1, "PROG resets maneuver to 1")
assertEq(sim.playedFiles[#sim.playedFiles], "/SOUNDS/fr/f3a/prg_f27.wav", "announces prg_f27.wav")
-- Bouton SON/MUET (x=320, y=16 en mode plein ecran sans logo EdgeTX)
widgetDef.refresh(w, EVT_TOUCH_TAP, { x = 320, y = 16 })
assertEq(w.muted, true, "Tap SON -> muted")
print("  OK tactile plein ecran (boutons, swipe, changement programme, muet)")

print("=== Test 5 : Capteur cellules Cels (table) & changement de pack ===")
sim.sensors.VFAS = 0
sim.sensors.Cels = nil
sim.time = sim.time + 400 -- > 3s sans batterie -> reset autoCells
widgetDef.background(w)
assertEq(w.autoCells, 0, "autoCells reset after unplug")
assertEq(w.minCellV, nil, "minCellV reset after unplug")

-- Branchement pack 6S via capteur Cels (tableau de cellules)
sim.sensors.Cels = { 4.18, 4.17, 4.15, 4.18, 4.16, 4.19 }
widgetDef.background(w)
assertEq(w.cells, 6, "Cels 6S detected")
assert(math.abs(w.cellV - 4.15) < 0.001, "Cels min cell 4.15V")
print("  OK capteur Cels (table) et reinitialisation au changement de pack")

print("\nTOUS LES TESTS ONT REUSSI !")
