-- ============================================================================
-- Widget F3A pour RadioMaster TX15 (EdgeTX 480x320)
-- Version : 1.0.0
-- Fonctions :
--   - Annonceur F3A complet (FFAM Promo, Nat A, Nat B/A-27, FAI P-27, FAI F-27)
--   - Pilotage mains libres par inter 3 positions SB (milieu=rien, tire=suivante,
--     pousse=precedente) + armement moteur sur SE + tactile plein ecran
--   - Annonces vocales FR (.wav 32kHz 16-bit mono) avec repli voix native EdgeTX
--   - Tableau de bord electrique simple : Chrono vol (T1/T2), Tension Pack (V + V/c + jauge),
--     Tension Rx (RxBt), Qualite liaison (RQly/RSSI), Armement (SE) et Phase de vol active
--   - Affichage adaptatif : Plein ecran tactile 480x320, Zone moyenne, Zone compacte
-- ============================================================================

local NAME = "F3A TX15"
local WIDGET_DIR = "/WIDGETS/F3A/"
local SOUND_DIR_PRIMARY = "/SOUNDS/fr/f3a/"
local SOUND_DIR_ALT = "/WIDGETS/F3A/sounds/"
local ARM_INVERTED = false -- Mettre true si votre SE arme en position haute (-1024)

-- 5 options max pour compatibilite totale EdgeTX 2.10 et 2.11+
-- Noms <= 10 caracteres, sans espace
local options = {
  { "Prog",    VALUE,  4, 1, 5 },   -- 1:Promo, 2:NatA, 3:NatB/A27, 4:P-27, 5:F-27
  { "SwFig",   SOURCE, 0 },         -- Inter 3 pos figures (0 = SB auto: tire=Suiv, milieu=rien, pousse=Prec)
  { "SwArm",   SOURCE, 0 },         -- Inter armement moteur (0 = SE auto: bas/enfonce=ARME, haut=SAFE)
  { "BattSrc", SOURCE, 0 },         -- Capteur tension pack (0 = auto VFAS / Cels / A2)
  { "Cells",   VALUE,  0, 0, 12 },  -- Nb cellules LiPo (0 = auto-detection 2S..12S)
}

-- Cache global des programmes et du moteur Aresti charges une seule fois
local SCHEDULES = nil
local ARESTI = nil
local LOAD_ERROR = nil

local function loadAresti()
  if ARESTI ~= nil then
    return ARESTI
  end
  local path = WIDGET_DIR .. "aresti.lua"
  local loader = loadScript and loadScript(path) or loadfile(path)
  if type(loader) == "function" then
    local ok, res = pcall(loader)
    if ok and type(res) == "table" and type(res.draw) == "function" then
      ARESTI = res
      return ARESTI
    end
  end
  return nil
end

local function loadSchedules()
  if SCHEDULES ~= nil then
    return SCHEDULES
  end
  local path = WIDGET_DIR .. "schedules.lua"
  local loader = loadScript and loadScript(path) or loadfile(path)
  if type(loader) == "function" then
    local ok, res = pcall(loader)
    if ok and type(res) == "table" and #res > 0 then
      SCHEDULES = res
      LOAD_ERROR = nil
      return SCHEDULES
    else
      LOAD_ERROR = "Erreur chargement schedules.lua"
    end
  else
    LOAD_ERROR = "Fichier manquant: " .. path
  end
  return nil
end

-- ============================================================================
-- Couleurs (theme cockpit sombre fort contraste pour IPS 600 nits TX15)
-- ============================================================================
local function makePalette()
  return {
    bg         = lcd.RGB(13, 19, 29),
    header     = lcd.RGB(20, 31, 48),
    card       = lcd.RGB(23, 34, 50),
    cardAlt    = lcd.RGB(18, 27, 41),
    border     = lcd.RGB(52, 72, 98),
    accent     = lcd.RGB(0, 178, 255),
    accentDark = lcd.RGB(10, 74, 118),
    green      = lcd.RGB(42, 214, 112),
    greenDark  = lcd.RGB(18, 115, 66),
    amber      = lcd.RGB(255, 178, 24),
    amberDark  = lcd.RGB(120, 78, 10),
    red        = lcd.RGB(245, 68, 68),
    redDark    = lcd.RGB(120, 26, 26),
    white      = lcd.RGB(246, 249, 255),
    muted      = lcd.RGB(152, 172, 198),
    dim        = lcd.RGB(92, 112, 138),
    btn        = lcd.RGB(34, 49, 70),
    btnBorder  = lcd.RGB(72, 98, 130),
  }
end

-- ============================================================================
-- Utilitaires audio
-- ============================================================================
local function fileExists(path)
  if fstat then
    return fstat(path) ~= nil
  end
  return false
end

local function beep(freq, dur)
  if playTone then
    playTone(freq, dur, 0, 0)
  end
end

local function announceManeuver(widget)
  if widget.muted then
    return
  end
  local sched = widget.schedules and widget.schedules[widget.progIdx]
  if not sched then return end
  local m = sched.maneuvers[widget.maneuverIdx]
  if not m then return end

  if playFile and m.wav then
    local p1 = SOUND_DIR_PRIMARY .. m.wav .. ".wav"
    if fileExists(p1) then
      playFile(p1)
      return
    end
    local p2 = SOUND_DIR_ALT .. m.wav .. ".wav"
    if fileExists(p2) then
      playFile(p2)
      return
    end
  end

  -- Repli natif EdgeTX si les .wav ne sont pas encore sur la carte SD
  beep(1100, 70)
  if playNumber then
    playNumber(m.n, 0)
  end
end

local function announceSchedule(widget)
  if widget.muted then
    return
  end
  local sched = widget.schedules and widget.schedules[widget.progIdx]
  if not sched then return end

  if playFile and sched.id then
    local p1 = SOUND_DIR_PRIMARY .. "prg_" .. sched.id .. ".wav"
    if fileExists(p1) then
      playFile(p1)
      return
    end
    local p2 = SOUND_DIR_ALT .. "prg_" .. sched.id .. ".wav"
    if fileExists(p2) then
      playFile(p2)
      return
    end
  end
  beep(1500, 90)
end

-- ============================================================================
-- Navigation dans le programme
-- ============================================================================
local function getActiveSchedule(widget)
  if not widget.schedules then return nil end
  local idx = widget.progIdx
  if idx < 1 or idx > #widget.schedules then
    idx = 1
    widget.progIdx = 1
  end
  return widget.schedules[idx]
end

local function stepNext(widget)
  local sched = getActiveSchedule(widget)
  if not sched then return end
  local count = #sched.maneuvers
  if widget.maneuverIdx < count then
    widget.maneuverIdx = widget.maneuverIdx + 1
    widget.completed = false
  else
    -- Fin du programme : retour figure 1 avec double bip
    widget.maneuverIdx = 1
    widget.completed = false
    beep(1800, 120)
  end
  announceManeuver(widget)
end

local function stepPrev(widget)
  local sched = getActiveSchedule(widget)
  if not sched then return end
  if widget.maneuverIdx > 1 then
    widget.maneuverIdx = widget.maneuverIdx - 1
  else
    widget.maneuverIdx = #sched.maneuvers
  end
  widget.completed = false
  announceManeuver(widget)
end

local function resetSequence(widget)
  widget.maneuverIdx = 1
  widget.completed = false
  beep(900, 120)
  announceManeuver(widget)
end

local function cycleSchedule(widget, delta)
  if not widget.schedules or #widget.schedules == 0 then return end
  local n = #widget.schedules
  local nextIdx = widget.progIdx + (delta or 1)
  if nextIdx > n then nextIdx = 1 end
  if nextIdx < 1 then nextIdx = n end
  widget.progIdx = nextIdx
  widget.maneuverIdx = 1
  widget.completed = false
  announceSchedule(widget)
end

-- ============================================================================
-- Lecture des entrees physiques :
--   - SB (SwFig, 3 positions) :
--       milieu (0)         -> rien (repos)
--       tire   (+1024)     -> figure suivante (declenchement immediat)
--       pousse (-1024)     -> figure precedente (declenchement immediat)
--   - SE (SwArm) :
--       bas / enfonce (>0) -> moteur ARME
--       haut / relache     -> moteur DESARME (SAFE)
-- Fonctionne en background() et en refresh()
-- ============================================================================
local function readSourceNumeric(src, defaultName)
  local val = nil
  if src and src ~= 0 then
    val = getValue(src)
  elseif defaultName then
    val = getValue(defaultName)
  end
  if type(val) == "number" then
    return val
  end
  return nil
end

local function getTriState(val)
  if type(val) ~= "number" then
    return 0
  end
  if val > 512 then
    return 1   -- Tire (bas / +1024) -> Suivante
  elseif val < -512 then
    return -1  -- Pousse (haut / -1024) -> Precedente
  end
  return 0     -- Milieu (0) -> Rien
end

local function processSwitchInputs(widget)
  local now = getTime() -- centisecondes (100 = 1 seconde)

  -- 1) SB (ou SwFig) : 3 positions -> milieu=rien, tire=suivante, pousse=precedente
  local figVal = readSourceNumeric(widget.options.SwFig, "sb")
  local pos = getTriState(figVal)

  if not widget.swFigInitialized then
    widget.swFigState = pos
    widget.swFigInitialized = true
  elseif pos ~= widget.swFigState then
    -- Anti-rebond 150 ms (15 centisecondes) lors d'un declenchement
    if pos == 1 and widget.swFigState == 0 and (now - widget.swFigLastTrig >= 15) then
      widget.swFigLastTrig = now
      stepNext(widget)
    elseif pos == -1 and widget.swFigState == 0 and (now - widget.swFigLastTrig >= 15) then
      widget.swFigLastTrig = now
      stepPrev(widget)
    end
    widget.swFigState = pos
  end

  -- 2) SE (ou SwArm) : etat d'armement moteur
  local armVal = readSourceNumeric(widget.options.SwArm, "se")
  if armVal ~= nil then
    local isHigh = (armVal > 0)
    widget.armed = ARM_INVERTED and (not isHigh) or isHigh
  else
    widget.armed = false
  end
end

-- ============================================================================
-- Lecture telemetrie electrique simple (Batterie Pack, RxBt, Lien, Chrono, FM)
-- ============================================================================
local function getSensorValueByName(name)
  if getFieldInfo then
    local info = getFieldInfo(name)
    if not info then
      return nil
    end
    return getValue(info.id)
  end
  return getValue(name)
end

local function readVoltageFromSource(src)
  if not src or src == 0 then
    return nil, nil, nil
  end
  local raw = getValue(src)
  if type(raw) == "table" then
    -- Capteur de cellules individuelles (ex: Cels / FLVSS)
    local sum = 0
    local minC = 99
    local count = 0
    for _, v in pairs(raw) do
      if type(v) == "number" and v > 0.5 then
        sum = sum + v
        if v < minC then minC = v end
        count = count + 1
      end
    end
    if count > 0 then
      return sum, count, minC
    end
    return nil, nil, nil
  elseif type(raw) == "number" then
    return raw, nil, nil
  end
  return nil, nil, nil
end

local function updateTelemetry(widget)
  local now = getTime()

  -- 1) Batterie propulsion
  local packV, cellCountFromSensor, minCellFromSensor = readVoltageFromSource(widget.options.BattSrc)
  if packV == nil then
    -- Auto-detection des capteurs courants
    local candidates = { "VFAS", "Cels", "Batt", "A2", "RxBt" }
    for i = 1, #candidates do
      local info = getFieldInfo and getFieldInfo(candidates[i])
      if info then
        local v, cc, mc = readVoltageFromSource(info.id)
        if v ~= nil and v > 0.1 then
          packV = v
          cellCountFromSensor = cc
          minCellFromSensor = mc
          break
        end
      end
    end
  end

  if packV ~= nil and packV > 2.0 then
    widget.lastBattSeen = now
    widget.packV = packV

    -- Determination du nombre de cellules
    local cfgCells = widget.options.Cells or 0
    if cfgCells > 0 then
      widget.cells = cfgCells
    elseif cellCountFromSensor and cellCountFromSensor > 0 then
      widget.cells = cellCountFromSensor
    elseif widget.autoCells == 0 then
      -- Detection initiale a la mise sous tension (pack charge ou mi-charge)
      local est = math.ceil(packV / 4.25)
      if est < 1 then est = 1 end
      if est > 12 then est = 12 end
      widget.autoCells = est
      widget.cells = est
    else
      widget.cells = widget.autoCells
    end

    local perCell = minCellFromSensor or (packV / math.max(1, widget.cells))
    widget.cellV = perCell
    if widget.minCellV == nil or perCell < widget.minCellV then
      widget.minCellV = perCell
    end
  else
    widget.packV = nil
    widget.cellV = nil
    -- Si batterie debranchee > 3s, reinitialise autoCells et minCellV pour le pack suivant
    if widget.lastBattSeen > 0 and (now - widget.lastBattSeen > 300) then
      widget.autoCells = 0
      widget.minCellV = nil
      widget.lastBattSeen = 0
    end
  end

  -- 2) Tension Reception (RxBt)
  local rxV = getSensorValueByName("RxBt")
  if type(rxV) == "number" and rxV > 0.1 then
    widget.rxV = rxV
  else
    widget.rxV = nil
  end

  -- 3) Qualite de liaison (ELRS RQly -> FrSky RSSI -> Tension TX)
  local rqly = getSensorValueByName("RQly")
  if type(rqly) == "number" and rqly > 0 then
    widget.linkLabel = "RQly"
    widget.linkText = string.format("%d%%", math.floor(rqly + 0.5))
    widget.linkOk = (rqly >= 70)
    widget.linkWarn = (rqly >= 45 and rqly < 70)
  else
    local rssi = getSensorValueByName("RSSI")
    if type(rssi) == "number" and rssi > 0 then
      widget.linkLabel = "RSSI"
      widget.linkText = string.format("%ddB", math.floor(rssi + 0.5))
      widget.linkOk = (rssi >= 50)
      widget.linkWarn = (rssi >= 40 and rssi < 50)
    else
      local txv = getValue("tx-voltage")
      widget.linkLabel = "TX"
      if type(txv) == "number" and txv > 0 then
        widget.linkText = string.format("%.1fV", txv)
        widget.linkOk = (txv >= 7.0)
        widget.linkWarn = (txv >= 6.6 and txv < 7.0)
      else
        widget.linkText = "--"
        widget.linkOk = false
        widget.linkWarn = false
      end
    end
  end

  -- 4) Chronos EdgeTX (Timer 1 principal, Timer 2 secondaire)
  if model and model.getTimer then
    widget.t1 = model.getTimer(0)
    widget.t2 = model.getTimer(1)
  end

  -- 5) Phase de vol active
  if getFlightMode then
    local fmIdx, fmName = getFlightMode()
    widget.fmIdx = fmIdx or 0
    if fmName and fmName ~= "" then
      widget.fmName = fmName
    else
      widget.fmName = "FM" .. tostring(widget.fmIdx)
    end
  else
    widget.fmName = "NORMAL"
  end
end

-- ============================================================================
-- Helpers graphiques et formatage
-- ============================================================================
local function formatTime(sec)
  if type(sec) ~= "number" then
    return "--:--"
  end
  local neg = sec < 0
  local absSec = math.abs(math.floor(sec))
  local m = math.floor(absSec / 60)
  local s = absSec % 60
  return string.format("%s%02d:%02d", neg and "-" or "", m, s)
end

local function measureText(text, flags)
  if lcd.sizeText then
    local tw = lcd.sizeText(text, flags)
    if type(tw) == "number" then
      return tw
    end
  end
  -- Repli d'estimation calibre sur les fontes EdgeTX 480x320
  local charW = 10
  if flags == (SMLSIZE or 0) then
    charW = 7
  elseif flags == (MIDSIZE or 0) then
    charW = 14
  elseif flags == (DBLSIZE or 0) then
    charW = 22
  end
  return #text * charW
end

-- Decoupage propre par mots pour ne jamais deborder d'une carte
local function wrapText(text, maxW, fontFlag, maxLines)
  if not text or text == "" then
    return {}
  end
  local lines = {}
  local current = ""
  for word in string.gmatch(text, "%S+") do
    local candidate = (current == "") and word or (current .. " " .. word)
    if measureText(candidate, fontFlag) <= maxW or current == "" then
      current = candidate
    else
      lines[#lines + 1] = current
      current = word
      if maxLines and #lines >= maxLines then
        -- Tronquer la derniere ligne avec "..." si besoin
        local last = lines[#lines]
        while #last > 3 and measureText(last .. "...", fontFlag) > maxW do
          last = string.sub(last, 1, #last - 1)
        end
        lines[#lines] = last .. "..."
        return lines
      end
    end
  end
  if current ~= "" then
    if maxLines and #lines >= maxLines then
      local last = lines[#lines]
      while #last > 3 and measureText(last .. "...", fontFlag) > maxW do
        last = string.sub(last, 1, #last - 1)
      end
      lines[#lines] = last .. "..."
    else
      lines[#lines + 1] = current
    end
  end
  return lines
end

local function truncateText(text, maxW, fontFlag)
  if not text then return "" end
  if measureText(text, fontFlag) <= maxW then
    return text
  end
  local out = text
  while #out > 3 and measureText(out .. "...", fontFlag) > maxW do
    out = string.sub(out, 1, #out - 1)
  end
  return out .. "..."
end

local function getBatteryColor(cellV, pal)
  if not cellV then return pal.muted end
  if cellV >= 3.80 then return pal.green end
  if cellV >= 3.65 then return pal.amber end
  return pal.red
end

local function getBatteryPercent(cellV)
  if not cellV then return 0 end
  -- Echelle pragmatique en charge : 3.50V = 0%, 4.20V = 100%
  local pct = math.floor(((cellV - 3.50) / (4.20 - 3.50)) * 100 + 0.5)
  if pct < 0 then pct = 0 end
  if pct > 100 then pct = 100 end
  return pct
end

local function getTimerColor(tmr, targetSec, pal)
  if not tmr then return pal.muted end
  local v = tmr.value or 0
  if (tmr.start or 0) > 0 then
    -- Mode decompte
    if v < 0 then return pal.red end
    if v <= 60 then return pal.amber end
    return pal.white
  else
    -- Mode chronometre croissant (limite F3A = 8 min = 480s)
    local lim = targetSec or 480
    if v > lim then return pal.red end
    if v >= (lim - 60) then return pal.amber end
    return pal.white
  end
end

local function drawCard(x, y, w, h, bg, border)
  lcd.drawFilledRectangle(x, y, w, h, bg)
  if border then
    lcd.drawRectangle(x, y, w, h, border, 1)
  end
end

local function drawButton(x, y, w, h, label, bg, border, textColor)
  lcd.drawFilledRectangle(x, y, w, h, bg)
  lcd.drawRectangle(x, y, w, h, border, 1)
  lcd.drawText(x + math.floor(w / 2), y + math.floor((h - 15) / 2), label, textColor + SMLSIZE + CENTER)
end

local function hitTest(x, y, rx, ry, rw, rh)
  return x >= rx and x <= (rx + rw) and y >= ry and y <= (ry + rh)
end

-- ============================================================================
-- Gestion des evenements tactiles et boutons en mode Plein Ecran (480x320)
-- ============================================================================
local function handleFullScreenInput(widget, event, touchState)
  if not event or event == 0 then
    return
  end

  local now = getTime()

  -- 1) Evenements tactiles
  if touchState then
    if event == EVT_TOUCH_SLIDE then
      if (now - widget.lastSwipeTime) > 35 then
        if touchState.swipeLeft then
          widget.lastSwipeTime = now
          stepNext(widget)
        elseif touchState.swipeRight then
          widget.lastSwipeTime = now
          stepPrev(widget)
        end
      end
      return
    end

    if event == EVT_TOUCH_TAP then
      local tx = touchState.x or -1
      local ty = touchState.y or -1
      local fw = LCD_W or 480
      local fh = LCD_H or 320

      -- Bandeau haut (y=0..36) : en plein ecran interactif, lx=6 (pas de logo EdgeTX)
      -- Badge programme (x=6..126)
      if hitTest(tx, ty, 6, 2, 120, 32) then
        cycleSchedule(widget, 1)
        return
      end

      -- Bandeau haut : bouton SON / MUET (x=296..354)
      if hitTest(tx, ty, 294, 2, 60, 32) then
        widget.muted = not widget.muted
        if not widget.muted then
          beep(1200, 60)
        end
        return
      end

      -- Carte figure centrale (y=40..174) : tap = Repeter l'annonce
      if hitTest(tx, ty, 6, 40, fw - 12, 134) then
        announceManeuver(widget)
        return
      end

      -- Barre de boutons inferieure (y=fh-50..fh-4, hauteur 46px)
      local by = fh - 50
      if ty >= by - 2 and ty <= fh then
        if hitTest(tx, ty, 6, by, 88, 46) then
          stepPrev(widget)
        elseif hitTest(tx, ty, 100, by, 92, 46) then
          announceManeuver(widget)
        elseif hitTest(tx, ty, 198, by, 122, 46) then
          stepNext(widget)
        elseif hitTest(tx, ty, 326, by, 74, 46) then
          cycleSchedule(widget, 1)
        elseif hitTest(tx, ty, 406, by, 68, 46) then
          resetSequence(widget)
        end
      end
      return
    end
  end

  -- 2) Molette et boutons physiques de la TX15
  if event == EVT_VIRTUAL_NEXT then
    stepNext(widget)
  elseif event == EVT_VIRTUAL_PREV then
    stepPrev(widget)
  elseif event == EVT_VIRTUAL_ENTER then
    announceManeuver(widget)
  elseif event == EVT_VIRTUAL_NEXT_PAGE then
    cycleSchedule(widget, 1)
  elseif event == EVT_VIRTUAL_PREV_PAGE then
    cycleSchedule(widget, -1)
  end
end

-- ============================================================================
-- Rendu 1 : Plein ecran (480x320) ou Grande Zone (>= 400x220)
-- Note EdgeTX : ne JAMAIS additionner SMLSIZE + BOLD (enum de fontes -> MIDSIZE)
-- ============================================================================
local function drawFullView(widget, x0, y0, w, h, interactive)
  local pal = widget.pal
  local boldF = BOLD or 0
  local sched = getActiveSchedule(widget)
  if not sched then return end

  local totalM = #sched.maneuvers
  local curM = sched.maneuvers[widget.maneuverIdx]
  local nextIdx = (widget.maneuverIdx < totalM) and (widget.maneuverIdx + 1) or 1
  local nextM = sched.maneuvers[nextIdx]

  -- Fond complet
  lcd.drawFilledRectangle(x0, y0, w, h, pal.bg)

  -- --------------------------------------------------------------------------
  -- 1. BANDEAU SUPERIEUR (h = 36, degage a gauche pour le logo EdgeTX 48px)
  -- --------------------------------------------------------------------------
  local hdrH = 36
  lcd.drawFilledRectangle(x0, y0, w, hdrH, pal.header)
  lcd.drawLine(x0, y0 + hdrH, x0 + w - 1, y0 + hdrH, SOLID, widget.armed and pal.red or pal.border)

  local lx = ((not interactive) and x0 == 0 and y0 == 0) and 50 or (x0 + 6)

  -- Badge programme actif
  drawCard(lx, y0 + 5, 114, 26, pal.accentDark, pal.accent)
  lcd.drawText(lx + 57, y0 + 10, truncateText(sched.short, 106, SMLSIZE), pal.white + SMLSIZE + CENTER)

  -- Badge Armement moteur SE
  local armX = lx + 118
  local armBg = widget.armed and pal.redDark or pal.greenDark
  local armBd = widget.armed and pal.red or pal.green
  local armLbl = widget.armed and "SE ARME" or "SE SAFE"
  drawCard(armX, y0 + 5, 82, 26, armBg, armBd)
  lcd.drawText(armX + 41, y0 + 10, armLbl, pal.white + SMLSIZE + CENTER)

  -- Phase de vol active
  local fmX = armX + 86
  drawCard(fmX, y0 + 5, 78, 26, pal.card, pal.border)
  lcd.drawText(fmX + 39, y0 + 10, truncateText(widget.fmName, 70, SMLSIZE), pal.amber + SMLSIZE + CENTER)

  -- Indicateur Audio ON / MUET
  local audX = fmX + 82
  local audBg = widget.muted and pal.redDark or pal.card
  local audBd = widget.muted and pal.red or pal.border
  local audTx = widget.muted and pal.red or pal.green
  drawCard(audX, y0 + 5, 50, 26, audBg, audBd)
  lcd.drawText(audX + 25, y0 + 10, widget.muted and "MUET" or "SON", audTx + SMLSIZE + CENTER)

  -- Compteur progression (ex: 04/17) en police normale BOLD, bien degage a droite
  lcd.drawText(x0 + w - 8, y0 + 8, string.format("%02d/%02d", curM.n, totalM), pal.white + boldF + RIGHT)

  -- --------------------------------------------------------------------------
  -- 2. CARTE PRINCIPALE ANNONCEUR DE FIGURE (hauteur genereuse pour descriptif complet)
  -- --------------------------------------------------------------------------
  local hasButtons = interactive and (h >= 300)
  local hasProgBar = (not hasButtons) and (h >= 270)
  local bottomReserve = hasButtons and 52 or (hasProgBar and 22 or 6)
  local cy = y0 + hdrH + 4
  local availH = (y0 + h - bottomReserve) - cy
  local ch = hasButtons and 134 or math.min(144, math.max(106, math.floor(availH * 0.56)))
  drawCard(x0 + 6, cy, w - 12, ch, pal.card, pal.border)

  -- Badge numero de figure a gauche (50x54 : 04 en MIDSIZE BOLD, K=x en SMLSIZE)
  local diagW = (w >= 400) and math.min(130, math.floor(w * 0.27)) or 0
  local leftMaxX = (diagW > 0) and (x0 + w - 18 - diagW) or (x0 + w - 12)

  local numBg = (curM.k >= 5) and pal.amberDark or pal.accentDark
  local numBd = (curM.k >= 5) and pal.amber or pal.accent
  drawCard(x0 + 12, cy + 6, 50, 54, numBg, numBd)
  lcd.drawText(x0 + 37, cy + 7, string.format("%02d", curM.n), pal.white + MIDSIZE + boldF + CENTER)
  lcd.drawText(x0 + 37, cy + 42, "K=" .. tostring(curM.k), pal.amber + SMLSIZE + CENTER)

  -- Ligne meta : Position (CENTRE / BOUT), Sortie (Ventre / Dos), Total K
  local bx = x0 + 68
  local posColor = (curM.pos == "CENTRE") and pal.accent or pal.muted
  lcd.drawText(bx, cy + 6, curM.pos, posColor + SMLSIZE)

  local isDos = (curM.exit == "Dos")
  local exitBg = isDos and pal.amberDark or pal.cardAlt
  local exitBd = isDos and pal.amber or pal.border
  local exitTx = isDos and pal.amber or pal.green
  drawCard(bx + 56, cy + 4, 92, 18, exitBg, exitBd)
  lcd.drawText(bx + 102, cy + 6, "Sortie: " .. curM.exit, exitTx + SMLSIZE + CENTER)

  if (leftMaxX - (bx + 152)) >= 44 then
    lcd.drawText(leftMaxX, cy + 6, "K=" .. tostring(sched.totalK), pal.dim + SMLSIZE + RIGHT)
  end

  -- Nom de la figure : BOLD si tient sur 2 lignes, sinon normal (0) pour ne jamais tronquer
  local titleMaxW = leftMaxX - bx
  local titleFont = boldF
  local titleLines = wrapText(curM.name, titleMaxW, titleFont, 2)
  if #titleLines >= 2 and string.sub(titleLines[2], -3) == "..." then
    titleFont = 0
    titleLines = wrapText(curM.name, titleMaxW, titleFont, 2)
  end
  lcd.drawText(bx, cy + 24, titleLines[1] or "", pal.white + titleFont)
  if #titleLines >= 2 then
    lcd.drawText(bx, cy + 43, titleLines[2], pal.white + titleFont)
  end

  -- Description detaillee complete sous le badge (jusqu'a 3 lignes SMLSIZE sans troncature)
  local descY = cy + 64
  local descMaxW = leftMaxX - (x0 + 12)
  local ny = cy + ch - 23
  local descAvail = ny - descY
  if descAvail >= 15 then
    local maxDescLines = math.min(3, math.floor(descAvail / 15))
    local descLines = wrapText(curM.desc, descMaxW, SMLSIZE, maxDescLines)
    for i = 1, #descLines do
      lcd.drawText(x0 + 12, descY + (i - 1) * 15, descLines[i], pal.muted + SMLSIZE)
    end
  end

  -- Schema Aresti vectoriel dans le panneau droit de la carte figure
  if diagW > 0 and widget.aresti then
    local diagX = x0 + w - 12 - diagW
    local diagY = cy + 5
    local diagH = (ny - diagY) - 4
    if diagH >= 56 then
      widget.aresti.draw(curM.wav, diagX, diagY, diagW, diagH, pal)
    end
  end

  -- Bandeau "Suivante" en bas de la carte figure (h = 23)
  lcd.drawFilledRectangle(x0 + 7, ny, w - 14, 22, pal.cardAlt)
  lcd.drawLine(x0 + 7, ny, x0 + w - 8, ny, SOLID, pal.border)
  local nextPrefix = (widget.maneuverIdx < totalM)
    and string.format("SUIV. %02d (K%d): ", nextM.n, nextM.k)
    or "FIN -> RETOUR 01: "
  lcd.drawText(x0 + 12, ny + 4, truncateText(nextPrefix .. nextM.name, w - 24, SMLSIZE), pal.accent + SMLSIZE)

  -- --------------------------------------------------------------------------
  -- 3. TELEMETRIE & CHRONO (3 cartes proportionnelles, remplissage harmonieux)
  -- --------------------------------------------------------------------------
  local ty = cy + ch + 5
  local maxTh = (y0 + h - bottomReserve) - ty
  local th = math.min(106, maxTh)
  local innerW = w - 24
  local c1w = math.floor(innerW * 0.33)
  local c2w = math.floor(innerW * 0.39)
  local c3w = innerW - c1w - c2w

  -- CARTE 1 : CHRONO VOL
  local c1x = x0 + 6
  local tColor = getTimerColor(widget.t1, sched.targetSec, pal)
  local tBorder = (tColor == pal.red) and pal.red or pal.border
  drawCard(c1x, ty, c1w, th, pal.card, tBorder)
  local t1Name = (widget.t1 and widget.t1.name and widget.t1.name ~= "") and widget.t1.name or "CHRONO VOL"
  lcd.drawText(c1x + 6, ty + 5, truncateText(t1Name, c1w - 12, SMLSIZE), pal.muted + SMLSIZE)
  local tmrY = ty + math.floor((th - 28) / 2)
  lcd.drawText(c1x + math.floor(c1w / 2), tmrY, formatTime(widget.t1 and widget.t1.value), tColor + MIDSIZE + boldF + CENTER)
  if th >= 74 then
    if widget.t2 and ((widget.t2.value or 0) ~= 0 or (widget.t2.start or 0) > 0) then
      local t2Label = (widget.t2.name and widget.t2.name ~= "") and widget.t2.name or "T2"
      lcd.drawText(c1x + 6, ty + th - 19, truncateText(t2Label .. ": " .. formatTime(widget.t2.value), c1w - 12, SMLSIZE), pal.dim + SMLSIZE)
    else
      lcd.drawText(c1x + 6, ty + th - 19, "Limite : 08:00", pal.dim + SMLSIZE)
    end
  end

  -- CARTE 2 : BATTERIE PROPULSION
  local c2x = c1x + c1w + 6
  local battColor = getBatteryColor(widget.cellV, pal)
  local battBorder = (battColor == pal.red) and pal.red or pal.border
  drawCard(c2x, ty, c2w, th, pal.card, battBorder)
  local cellTag = (widget.cells and widget.cells > 0) and (tostring(widget.cells) .. "S") or "PACK"
  lcd.drawText(c2x + 6, ty + 5, "BATT " .. cellTag, pal.muted + SMLSIZE)
  if widget.minCellV then
    lcd.drawText(c2x + c2w - 6, ty + 5, string.format("Min %.2f", widget.minCellV), pal.dim + SMLSIZE + RIGHT)
  end

  local valY = ty + math.floor(th * 0.28)
  if widget.packV then
    lcd.drawText(c2x + 6, valY, string.format("%.1fV", widget.packV), battColor + boldF)
    lcd.drawText(c2x + c2w - 6, valY + 3, string.format("%.2fV/c", widget.cellV or 0), pal.white + SMLSIZE + RIGHT)
  else
    lcd.drawText(c2x + math.floor(c2w / 2), valY, "--.- V", pal.dim + boldF + CENTER)
  end

  -- Jauge batterie visuelle
  local gx = c2x + 6
  local gy = ty + th - 36
  local gw = c2w - 12
  local gh = 13
  if gy > valY + 18 then
    lcd.drawFilledRectangle(gx, gy, gw, gh, pal.cardAlt)
    lcd.drawRectangle(gx, gy, gw, gh, pal.border, 1)
    local pct = getBatteryPercent(widget.cellV)
    if pct > 0 then
      local fillW = math.floor(((gw - 2) * pct) / 100)
      if fillW > 0 then
        lcd.drawFilledRectangle(gx + 1, gy + 1, fillW, gh - 2, battColor)
      end
    end
    lcd.drawText(c2x + 6, ty + th - 19, widget.packV and (tostring(pct) .. "%") or "Aucun capteur", pal.dim + SMLSIZE)
  end

  -- CARTE 3 : RECEPTION (RxBt) & LIAISON
  local c3x = c2x + c2w + 6
  drawCard(c3x, ty, c3w, th, pal.card, pal.border)
  lcd.drawText(c3x + 6, ty + 5, "RECEPTION", pal.muted + SMLSIZE)

  local rxColor = pal.muted
  local rxText = "--.-V"
  if widget.rxV then
    rxText = string.format("%.1fV", widget.rxV)
    if widget.rxV >= 4.8 then
      rxColor = pal.green
    elseif widget.rxV >= 4.5 then
      rxColor = pal.amber
    else
      rxColor = pal.red
    end
  end
  local r1y = ty + math.floor(th * 0.28)
  lcd.drawText(c3x + 6, r1y + 2, "RxBt", pal.dim + SMLSIZE)
  lcd.drawText(c3x + c3w - 6, r1y, rxText, rxColor + boldF + RIGHT)

  local midY = ty + math.floor(th * 0.57)
  lcd.drawLine(c3x + 6, midY, c3x + c3w - 6, midY, SOLID, pal.border)

  local lkColor = widget.linkOk and pal.green or (widget.linkWarn and pal.amber or pal.muted)
  local r2y = midY + math.floor((th - (midY - ty) - 18) / 2)
  lcd.drawText(c3x + 6, r2y + 2, widget.linkLabel, pal.dim + SMLSIZE)
  lcd.drawText(c3x + c3w - 6, r2y, widget.linkText, lkColor + boldF + RIGHT)

  -- --------------------------------------------------------------------------
  -- 4. BARRE INFERIEURE : BOUTONS TACTILES (plein ecran) ou BARRE PROGRESSION
  -- --------------------------------------------------------------------------
  if hasButtons then
    local by = y0 + h - 50
    drawButton(x0 + 6,   by, 88,  46, "<< PREC",  pal.btn,       pal.btnBorder, pal.white)
    drawButton(x0 + 100, by, 92,  46, "REPETER",  pal.btn,       pal.accent,    pal.accent)
    drawButton(x0 + 198, by, 122, 46, "SUIV >>",  pal.greenDark, pal.green,     pal.white)
    drawButton(x0 + 326, by, 74,  46, "PROG",     pal.btn,       pal.btnBorder, pal.amber)
    drawButton(x0 + 406, by, 68,  46, "RAZ",      pal.redDark,   pal.red,       pal.white)
  elseif hasProgBar then
    local py = y0 + h - 16
    local barX = x0 + 6
    local barW = w - 12
    local segGap = 2
    local segW = math.floor((barW - (totalM - 1) * segGap) / totalM)
    if segW < 4 then segW = 4 end
    for i = 1, totalM do
      local sx = barX + (i - 1) * (segW + segGap)
      local col = pal.card
      if i < widget.maneuverIdx then
        col = pal.greenDark
      elseif i == widget.maneuverIdx then
        col = pal.accent
      end
      lcd.drawFilledRectangle(sx, py, segW, 10, col)
    end
  end
end

-- ============================================================================
-- Rendu 2 : Zone Moyenne (ex: 1/2 ecran sur TX15, w >= 210 et h >= 120)
-- ============================================================================
local function drawMediumView(widget, x0, y0, w, h)
  local pal = widget.pal
  local boldF = BOLD or 0
  local sched = getActiveSchedule(widget)
  if not sched then return end
  local curM = sched.maneuvers[widget.maneuverIdx]
  local totalM = #sched.maneuvers

  lcd.drawFilledRectangle(x0, y0, w, h, pal.bg)
  lcd.drawRectangle(x0, y0, w, h, pal.border, 1)

  -- En-tete compact (programme + armement SE + compteur)
  lcd.drawFilledRectangle(x0 + 1, y0 + 1, w - 2, 24, pal.header)
  lcd.drawText(x0 + 6, y0 + 4, sched.short, pal.accent + SMLSIZE)
  local armCol = widget.armed and pal.red or pal.green
  lcd.drawText(x0 + math.floor(w / 2), y0 + 4, widget.armed and "ARME" or "SAFE", armCol + SMLSIZE + CENTER)
  lcd.drawText(x0 + w - 6, y0 + 4, string.format("%02d/%02d K%d", curM.n, totalM, curM.k), pal.amber + SMLSIZE + RIGHT)

  -- Figure courante
  local lines = wrapText(curM.name, w - 12, SMLSIZE, 2)
  lcd.drawText(x0 + 6, y0 + 30, lines[1] or "", pal.white + SMLSIZE)
  if lines[2] then
    lcd.drawText(x0 + 6, y0 + 48, lines[2], pal.white + SMLSIZE)
  end
  if h >= 145 then
    lcd.drawText(x0 + 6, y0 + 68, truncateText("Sortie " .. curM.exit .. " | " .. curM.pos, w - 12, SMLSIZE), pal.muted + SMLSIZE)
  end

  -- Ligne basse : Chrono | Batterie | RxBt
  local ly = y0 + h - 28
  lcd.drawFilledRectangle(x0 + 1, ly, w - 2, 27, pal.card)
  lcd.drawLine(x0 + 1, ly, x0 + w - 2, ly, SOLID, pal.border)

  local tColor = getTimerColor(widget.t1, sched.targetSec, pal)
  lcd.drawText(x0 + 6, ly + 6, formatTime(widget.t1 and widget.t1.value), tColor + SMLSIZE)

  local bColor = getBatteryColor(widget.cellV, pal)
  local bTxt = widget.packV and string.format("%.1fV (%.2f)", widget.packV, widget.cellV or 0) or "--.-V"
  lcd.drawText(x0 + math.floor(w / 2) + 8, ly + 6, bTxt, bColor + SMLSIZE + CENTER)

  if w >= 300 and widget.rxV then
    lcd.drawText(x0 + w - 6, ly + 6, string.format("Rx %.1fV", widget.rxV), pal.green + SMLSIZE + RIGHT)
  end
end

-- ============================================================================
-- Rendu 3 : Zone Compacte (petit widget)
-- ============================================================================
local function drawCompactView(widget, x0, y0, w, h)
  local pal = widget.pal
  local sched = getActiveSchedule(widget)
  if not sched then return end
  local curM = sched.maneuvers[widget.maneuverIdx]

  lcd.drawFilledRectangle(x0, y0, w, h, pal.bg)
  lcd.drawRectangle(x0, y0, w, h, pal.border, 1)

  lcd.drawText(x0 + 4, y0 + 3, string.format("%s #%02d", sched.short, curM.n), pal.accent + SMLSIZE)
  lcd.drawText(x0 + w - 4, y0 + 3, widget.armed and "ARME" or "SAFE", (widget.armed and pal.red or pal.green) + SMLSIZE + RIGHT)
  lcd.drawText(x0 + 4, y0 + 20, truncateText(curM.name, w - 8, SMLSIZE), pal.white + SMLSIZE)

  if h >= 58 then
    local tColor = getTimerColor(widget.t1, sched.targetSec, pal)
    lcd.drawText(x0 + 4, y0 + h - 20, formatTime(widget.t1 and widget.t1.value), tColor + SMLSIZE)
    if widget.packV then
      local bColor = getBatteryColor(widget.cellV, pal)
      lcd.drawText(x0 + w - 4, y0 + h - 20, string.format("%.1fV", widget.packV), bColor + SMLSIZE + RIGHT)
    end
  end
end

-- ============================================================================
-- Cycle de vie du Widget EdgeTX : create / update / background / refresh
-- ============================================================================
local function create(zone, opts)
  local scheds = loadSchedules()
  local aresti = loadAresti()
  local defaultProg = (opts and opts.Prog) or 4
  if scheds and (defaultProg < 1 or defaultProg > #scheds) then
    defaultProg = 1
  end

  local widget = {
    zone            = zone,
    options         = opts or {},
    schedules       = scheds,
    aresti          = aresti,
    pal             = makePalette(),
    progIdx         = defaultProg,
    maneuverIdx     = 1,
    completed       = false,
    muted           = false,
    -- Etat des inters SB (figures) et SE (armement)
    swFigInitialized = false,
    swFigState       = 0,
    swFigLastTrig    = 0,
    armed            = false,
    lastSwipeTime    = 0,
    -- Etat telemetrie
    packV           = nil,
    cellV           = nil,
    minCellV        = nil,
    cells           = 0,
    autoCells       = 0,
    lastBattSeen    = 0,
    rxV             = nil,
    linkLabel       = "TX",
    linkText        = "--",
    linkOk          = false,
    linkWarn        = false,
    t1              = nil,
    t2              = nil,
    fmIdx           = 0,
    fmName          = "NORMAL",
  }
  return widget
end

local function update(widget, opts)
  widget.options = opts or {}
  if widget.options.Prog and widget.schedules then
    local p = widget.options.Prog
    if p >= 1 and p <= #widget.schedules and p ~= widget.progIdx then
      widget.progIdx = p
      widget.maneuverIdx = 1
    end
  end
  if (widget.options.Cells or 0) > 0 then
    widget.cells = widget.options.Cells
  end
end

local function background(widget)
  processSwitchInputs(widget)
  updateTelemetry(widget)
end

local function refresh(widget, event, touchState)
  processSwitchInputs(widget)
  updateTelemetry(widget)

  local isFull = (event ~= nil)
  local x0 = isFull and 0 or widget.zone.x
  local y0 = isFull and 0 or widget.zone.y
  local w  = isFull and (LCD_W or 480) or widget.zone.w
  local h  = isFull and (LCD_H or 320) or widget.zone.h

  if not widget.schedules then
    lcd.drawFilledRectangle(x0, y0, w, h, widget.pal.redDark)
    lcd.drawText(x0 + 8, y0 + 8, "Widget F3A - Erreur", widget.pal.white + (BOLD or 0))
    lcd.drawText(x0 + 8, y0 + 30, LOAD_ERROR or "schedules.lua introuvable", widget.pal.amber + SMLSIZE)
    return
  end

  if isFull then
    handleFullScreenInput(widget, event, touchState)
    drawFullView(widget, x0, y0, w, h, true)
  elseif w >= 400 and h >= 220 then
    drawFullView(widget, x0, y0, w, h, false)
  elseif w >= 210 and h >= 110 then
    drawMediumView(widget, x0, y0, w, h)
  else
    drawCompactView(widget, x0, y0, w, h)
  end
end

return {
  name       = NAME,
  options    = options,
  create     = create,
  update     = update,
  background = background,
  refresh    = refresh,
}
