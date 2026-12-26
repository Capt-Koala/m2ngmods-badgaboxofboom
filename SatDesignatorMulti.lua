-- =====================================================================
-- SatDesignatorMulti.lua -- fork of SatDesignatorTest v15, for REPEAT
-- and MULTI strikes.  F5: open the satellite designator view, aim,
-- F5 again for the ordnance menu, pick a round, get a PACKAGE of them.
-- =====================================================================
-- ---------------------------------------------------------------------
-- knobs
-- ---------------------------------------------------------------------
-- camera height above the character, in world units.  The resident
-- default is 170; lower is closer and renders at a better LOD.
local ZOOM      = 100
local ZOOM_MIN  = 40
local ZOOM_MAX  = 400
local ZOOM_STEP = 25

-- the map radius handed to SetPDAMapMode.  Vanilla pairs 100 with its
-- 170 camera; left at the stock value here.  If the view shows empty
-- ground around the edges once the camera is lower, drop this with it.
local RADIUS    = 100

-- pause between tearing the view down and letting the round go, so the
-- camera is back on the character before the bomb is in the air.
local DROP_SETTLE = 0.4

-- FAB cloud orientation, straight up from the AiO mod (0 = locked 12 o'clock).
local FAB_HEIGHT_OFFSET = 0
local FAB_CLOUD_ROLL_DEG = 0

-- the package.  SALVO is how many rounds one pick sends, SPREAD the radius
-- of the ring they land on (0 = a column on one point), GAP the seconds
-- between them.  The menu cycles all three; the defaults here are what a
-- fresh session starts at.
local SALVO       = 3
local SALVO_STEPS = { 1, 2, 3, 5 }
local SPREAD      = 20
local SPREAD_STEPS = { 0, 10, 20, 40, 80 }
local GAP         = 0.35          -- MrxCarpetBomb's own nTimeInterval
local GAP_STEPS    = { 0, 0.35, 0.8, 1.5 }

-- the built-in carpet line, straight from MrxCarpetBomb.Create
local CARPET_LINES     = 7
local CARPET_PER_LINE  = 5
local CARPET_SPACING   = 15
local CARPET_INTERVAL  = 0.35
local CARPET_ALTITUDE  = 100      -- MrxCarpetBomb flies its lines at +100

-- ---------------------------------------------------------------------

local function importSafe(name)
  if import then
    pcall(function() import(name) end)
  end
end

importSafe("WifVzBoundary")
importSafe("mrxsatelliteguidedbomb")
importSafe("mrxsupportdesignatorsatellite")
importSafe("MrxGui")
importSafe("MrxGuiBase")
importSafe("MrxGuiManager")
importSafe("MrxGuiSatellite")
importSafe("MrxSupport")
importSafe("MrxSupportManager")
importSafe("MrxSound")

local function log(s)
  if Loader and Loader.Printf then
    Loader.Printf("[satdesm] " .. tostring(s))
  end
end

-- our support's identity keys: neither matches a real freebie/stockpile
-- name, so BeginSupportSequence charges nothing, and the recruit slot is
-- ours alone so it never fights a vanilla cooldown.
local SUPPORT_NAME = "SatDesMultiStrike"
local RECRUIT_NAME = "SatDesMultiRecruit"

local function DoNothing() end

-- ---------------------------------------------------------------------
-- state
-- ---------------------------------------------------------------------
local function satModule()
  local m = _G["mrxsatelliteguidedbomb"] or _G["MrxSatelliteGuidedBomb"]
  if type(m) == "table" then return m end
  return nil
end

local function satDesignatorModule()
  local m = _G["mrxsupportdesignatorsatellite"] or _G["MrxSupportDesignatorSatellite"]
  if type(m) == "table" then return m end
  return nil
end

local function getState()
  local S = _G.__satdesMulti
  if type(S) ~= "table" then
    local m = satModule()
    if m and type(m.__satdesMultiState) == "table" then
      S = m.__satdesMultiState
    else
      S = { open = false }
    end
    _G.__satdesMulti = S
  end
  local m = satModule()
  if m then m.__satdesMultiState = S end
  S.zoom = tonumber(S.zoom) or ZOOM
  S.salvo = tonumber(S.salvo) or SALVO
  S.spread = tonumber(S.spread) or SPREAD
  S.gap = tonumber(S.gap) or GAP
  return S
end

-- ---------------------------------------------------------------------
-- handles
-- ---------------------------------------------------------------------
local function uPlayer()
  local ok, p = pcall(function() return Player.GetLocalPlayer() end)
  if ok and p then return p end
  return nil
end

local function uChar()
  local ok, c = pcall(function() return Player.GetLocalCharacter() end)
  if ok and c then return c end
  return nil
end

local function overlay(uP)
  if not uP or not MrxGui or not MrxGui.GetWidgetByNameAndOwner then return nil end
  local ok, o = pcall(function()
    return MrxGui.GetWidgetByNameAndOwner("Satellite overlay", uP)
  end)
  if ok and o then return o end
  return nil
end

local function overlayActive(oSat)
  if not oSat then return nil end
  local ok, b = pcall(function() return oSat.CustomData.bActivated end)
  if ok then return b end
  return nil
end

-- Where the camera actually is, so the log can prove whether PDA map mode
-- took (map mode sits ZOOM units above the character, straight down).
local function pointOf(uObj)
  if not uObj then return nil end
  local ok, x, y, z = pcall(function() return Object.GetPosition(uObj) end)
  if ok then return tostring(x) .. "," .. tostring(y) .. "," .. tostring(z) end
  return "?"
end

local function probe(uP, tag)
  local okC, uC = pcall(function() return Player.GetCharacter(uP) end)
  if not okC then uC = nil end
  local okK, uCam = pcall(function() return Player.GetCamera(uP) end)
  if not okK then uCam = nil end
  log("  [" .. tag .. "] char=" .. tostring(pointOf(uC)) ..
      " camera=" .. tostring(pointOf(uCam)) .. " camGuid=" .. tostring(uCam))
end

-- ---------------------------------------------------------------------
-- minigame suppression (saved + restored so vanilla supports keep theirs)
-- ---------------------------------------------------------------------
local function suppressMinigame(st)
  if not MrxGuiSatellite then return end
  local ok, cur = pcall(function() return MrxGuiSatellite.UseMinigame() end)
  st.minigameWas = (ok and cur) or true
  pcall(function() MrxGuiSatellite._bUseMinigame = false end)
  local now = select(2, pcall(function() return MrxGuiSatellite.UseMinigame() end))
  log("  minigame: was=" .. tostring(st.minigameWas) .. " now=" .. tostring(now))
end

local function restoreMinigame(st)
  if st.minigameWas == nil then return end
  if MrxGuiSatellite then
    local was = st.minigameWas
    pcall(function() MrxGuiSatellite._bUseMinigame = was end)
  end
  st.minigameWas = nil
end

local function later(nTime, fFunc, tData)
  if not Event or not Event.Create then return end
  pcall(function() Event.Create(Event.TimerRelative, {nTime}, fFunc, tData) end)
end

-- ---------------------------------------------------------------------
-- teardown (mirrors mrxsupportdesignatorsatellite.SatelliteTargettingCancel)
-- ---------------------------------------------------------------------
-- leftovers the vanilla path does not clean up for itself
local function clearDesignatorState(uP)
  pcall(function() Airstrike.RemoveDesignator(uP) end)
  pcall(function()
    local uC = Player.GetCharacter(uP)
    if uC and MrxSupportManager and MrxSupportManager.CurrentlyEquippedSupport then
      MrxSupportManager.CurrentlyEquippedSupport[uC] = nil
    end
  end)
end

local function teardown(uP, st)
  st = st or getState()

  -- GUI overlay off (SetActivated early-outs when already off)
  local oSat = overlay(uP)
  if oSat then
    pcall(function() oSat:SetActivated(false, false, false) end)
  end
  pcall(function() MrxGuiManager.ToggleSatellite(uP, false) end)

  -- engine map mode off
  pcall(function() Player.SetPDAMapMode(uP, false) end)
  pcall(function() Player.SetPDAMapModeCallback(uP, true, DoNothing, {}) end)
  pcall(function() Player.SetPDAMapModeCancelCallback(uP, DoNothing, {}) end)

  pcall(function() MrxSound.ExitSatelliteView() end)

  clearDesignatorState(uP)

  st.open = false
  st.support = nil
  st.designator = nil
  st.player = nil
  restoreMinigame(st)
  log("  torn down")
end

-- ---------------------------------------------------------------------
-- Ess (optional): toasts, safe calls, and the drill-down menu
-- ---------------------------------------------------------------------
local function ess()
  local E = _G.Ess
  if type(E) == "table" then return E end
  return nil
end

local function toast(msg)
  local E = ess()
  if E and E.Easy and E.Easy.Toast then
    pcall(function() E.Easy.Toast(tostring(msg)) end)
  elseif E and E.UI and E.UI.Toast then
    pcall(function() E.UI.Toast(tostring(msg)) end)
  else
    log("toast: " .. tostring(msg))
  end
end

-- Ess.Safe.call records lastError for us; without it a plain pcall is fine.
-- Only a nil is rejected here: engine bindings are functions, but a mock or
-- a wrapped handle need not report itself as one, and pcall catches the rest.
local function call(fn, ...)
  if fn == nil then return false, "missing function" end
  local E = ess()
  if E and E.Safe and type(E.Safe.call) == "function" then
    -- tail call, not `local ok, res = ...`: Airstrike.SpawnCarpetBombLine
    -- answers with the next line's x AND z, and binding to two locals
    -- throws the second one away (the carpet chain then walked off with a
    -- nil coordinate).
    return E.Safe.call(fn, ...)
  end
  return pcall(fn, ...)
end

local function api(tbl, method, ...)
  if type(tbl) ~= "table" then return false, "missing " .. tostring(method) end
  return call(tbl[method], ...)
end

-- ---------------------------------------------------------------------
-- the ordnance menu's runtime handle, and how it is opened
-- ---------------------------------------------------------------------
-- Ess keeps a menu's open/list state per id across runs while the menu
-- OBJECT is rebuilt every press, so closing the object built by this run
-- closes the shared state.  Declared down here and not with teardown
-- because it needs ess(): a closure resolves its upvalues where it is
-- written, so anything above this point sees a nil global instead.
local ordnanceMenuRef = nil

local function closeMenu()
  local m = ordnanceMenuRef
  if m then pcall(function() m:close() end) end
end

-- Opening the menu, with the wake-up the satellite view steals from it.
--
-- mrxguisatellite.SetActivated runs MrxGuiManager.ToggleHud(owner, false,
-- "satellite") when the view opens, and MrxGuiManager answers with
-- SetAllWidgetsSleep(oHud, true) -- every widget in the HUD's
-- AddedWidgetList put to sleep so mods stop painting over the map.  The
-- view's close wakes them all again.
--
-- Ess's menu is a widget inside ONE shared movie widget, added to that list
-- by Ess.Gfx.widget.  So a movie built WHILE the satellite view is up
-- misses the sleep pass and draws happily -- the first menu always worked.
-- One that lives past a satellite off/on cycle gets slept, and
-- SetVisible(true) does not wake it: the menu reports open, keeps its key
-- focus, and paints nothing.  That is the whole bug.
--
-- So ask the movie's engine widget before opening, wake it if it is asleep,
-- and log what both sides said.
local function showMenu(m)
  local E = ess()
  local S = E and E.UI and E.UI._S
  local rt = S and S.rt
  local g = rt and rt.gfx            -- the shared movie: {raw = <engine widget>, shown = }
  local raw = g and g.raw

  -- GetSleeping reads _GuiInternal.GetWidgetSleep; nil back means there was
  -- nothing to ask, and then waking it unconditionally is the cheap guess.
  local sleeping, woke = nil, false
  if raw then
    if raw.GetSleeping then
      sleeping = select(2, pcall(function() return raw:GetSleeping() end))
    end
    if raw.SetSleeping and (sleeping == nil or sleeping == true or sleeping == 1) then
      woke = pcall(function() raw:SetSleeping(false) end)   -- pcall's own true, not its result
    end
  end

  m:open()

  local l = m._rt and m._rt.list
  local vis = nil
  if raw then
    if raw.GetVisible then
      vis = select(2, pcall(function() return raw:GetVisible() end))
    end
    if not vis or vis == 0 or vis == false then
      if E and E.Gfx then pcall(function() E.Gfx.setVisible(g, true) end) end
      vis = "re-set"
    end
  end

  log("  menu:" .. (woke and " WOKE THE MOVIE (the satellite view had put it to sleep)" or "") ..
      " sleeping=" .. tostring(sleeping) ..
      " engineVisible=" .. tostring(vis) ..
      " rtReady=" .. tostring(rt and rt.ready) ..
      " id=" .. tostring(l and l._rtid) ..
      " shown=" .. tostring(l and l._shown) ..
      " items=" .. tostring(l and l._items and #l._items) ..
      " focus=" .. tostring(S and S.focus == l) ..
      " openId=" .. tostring(S and S.openId))
  return m
end

-- ---------------------------------------------------------------------
-- drop effects (mirrors the AiO ordnance snippet, so a satellite drop looks
-- and lands like the same round dropped from the F4 menu)
-- ---------------------------------------------------------------------
local function fx(proto, x, y, z)
  local E = ess()
  if E and E.Easy and E.Easy.Spawn and type(E.Easy.Spawn.fx) == "function" then
    local ok = pcall(function() return E.Easy.Spawn.fx(proto, x, y, z) end)
    if ok then return true end
  end
  local ok = pcall(function()
    if Pg and type(Pg.Spawn) == "function" then
      return Pg.Spawn(proto, x, y, z)
    end
    return false
  end)
  if not ok then log("  fx failed: " .. tostring(proto)) end
  return ok
end

local function spawnFABCloud(x, y, z)
  -- FAB_CLOUD_ROLL_DEG = 0 keeps this locked to 12 o'clock, so no view yaw needed.
  local dx, dy, dz = 0, -1, 0
  if FAB_CLOUD_ROLL_DEG ~= 0 then
    local yawRad = math.rad(0)
    local rollRad = math.rad(FAB_CLOUD_ROLL_DEG)
    local rightX = math.cos(yawRad)
    local rightZ = -math.sin(yawRad)
    dx = rightX * math.sin(rollRad)
    dy = -math.cos(rollRad)
    dz = rightZ * math.sin(rollRad)
    local len = math.sqrt(dx * dx + dy * dy + dz * dz)
    if len > 0 then dx, dy, dz = dx / len, dy / len, dz / len end
  end

  local ok, res = api(Airstrike, "SpawnDirectedObject", "global_particle_airstrike_fuelairbomb", x, y, z, dx, dy, dz)
  if ok and res ~= false then return true end
  return fx("global_particle_airstrike_fuelairbomb", x, y, z)
end

local function fallTime(ord)
  return (ord.dist or 80) / math.max(1, math.abs(ord.vel or -90))
end

local function impactY(ord, groundY)
  local spawnY = groundY + (ord.height or 80)
  local detY = spawnY + (ord.vel or -90) * fallTime(ord)
  return math.max(detY, groundY - 2)
end

local function playFX(ord, bx, detY, bz)
  local fxType = ord.fx or "DEFAULT"

  local function defaultBlast()
    fx("Explosion (Bombing Run)", bx, detY, bz)
    fx("global_particle_exp_shockwave_ground", bx, detY, bz)
  end

  if fxType == "NUKE" then
    fx("global_particle_airstrike_tactnuke", bx, detY, bz)
    later(1.0, function()
      fx("global_particle_exp_shockwave_ground_tactnuke", bx, math.max(0, detY), bz)
    end, {})

  elseif fxType == "FAB" then
    local fabY = detY + FAB_HEIGHT_OFFSET
    spawnFABCloud(bx, fabY, bz)
    later(1.6, function()
      fx("Light_airstrike_fuelairbomb_sml", bx, fabY, bz)
      fx("global_particle_exp_falling_debris_airstrike", bx, fabY, bz)
      pcall(function()
        if Sound and type(Sound.CueSound) == "function" then
          Sound.CueSound(0, "exp_oiltrucker")
        end
      end)
    end, {})
    later(1.75, function()
      fx("Explosion (Fuel Air Bomb)", bx, fabY, bz)
      fx("Light_airstrike_fuelairbomb_lrg_flash", bx, fabY, bz)
      fx("global_particle_exp_shockwave_ground", bx, fabY, bz)
    end, {})

  elseif fxType == "CLUSTER" then
    for i = 1, 6 do
      local a = (i - 1) * (2 * math.pi / 6)
      fx("Explosion (Bombing Run)", bx + math.sin(a) * 12, detY, bz + math.cos(a) * 12)
    end
    fx("global_particle_exp_shockwave_ground", bx, detY, bz)

  else
    defaultBlast()
  end
end

-- ---------------------------------------------------------------------
-- the ordnance list (same rounds as the AiO spawn menu snippet)
-- ---------------------------------------------------------------------
local ORDNANCE = {
  { label = "Gunship Shell",     proto = "Gunship Shell",                    height = 30,  vel = -90,  dist = 40,  fx = "DEFAULT" },
  { label = "Heavy Artillery",   proto = "Artillery Shell",                  height = 40,  vel = -90,  dist = 50,  fx = "DEFAULT" },
  { label = "Rocket Artillery",  proto = "Rocket Artillery Projectile",      height = 80,  vel = -90,  dist = 90,  fx = "DEFAULT" },
  { label = "Cluster Bomb",      proto = "Cluster Bomb Projectile",          height = 90,  vel = -90,  dist = 90,  fx = "CLUSTER" },
  { label = "Laser Guided Bomb", proto = "Laser Guided Bomb Projectile",     height = 60,  vel = -100, dist = 65,  fx = "DEFAULT" },
  { label = "Fuel Air Bomb",     proto = "Fuel Air Bomb Projectile",         height = 90,  vel = -90,  dist = 105, fx = "FAB" },
  { label = "Smart Bomb",        proto = "Smart Bomb Projectile",            height = 70,  vel = -95,  dist = 75,  fx = "DEFAULT" },
  { label = "Daisy Cutter",      proto = "Daisy Cutter Projectile",          height = 100, vel = -75,  dist = 110, fx = "DEFAULT" },
  { label = "Cruise Missile",    proto = "Cruise Missile Projectile",        height = 70,  vel = -85,  dist = 80,  fx = "DEFAULT" },
  { label = "MOAB",              proto = "MOAB Projectile",                  height = 120, vel = -65,  dist = 130, fx = "DEFAULT" },
  { label = "Tactical Nuke",     proto = "Nuclear Bunker Buster Projectile", height = 80,  vel = -90,  dist = 100, fx = "NUKE" },
}

local function findOrdnance(label)
  for i = 1, #ORDNANCE do
    if ORDNANCE[i].label == label then return ORDNANCE[i] end
  end
  return nil
end

-- ---------------------------------------------------------------------
-- OPEN
-- ---------------------------------------------------------------------
local function openViewport()
  local st = getState()
  local uP = uPlayer()
  if not uP then
    log("no local player (Player.GetLocalPlayer is nil) -- load a mission first")
    return false
  end
  local uC = uChar()
  log("uPlayer=" .. tostring(uP) .. "  uChar=" .. tostring(uC))
  probe(uP, "before")

  local M = satModule()
  if not M then
    log("support module 'mrxsatelliteguidedbomb' not loaded")
    return false
  end

  suppressMinigame(st)

  local oSupport, oDesignator
  local ok, oErr = pcall(function()
    oSupport = M:Create(uP)               -- PLAYER guid, not the character
    oSupport:SetSupportName(SUPPORT_NAME)
    oSupport:SetFuelCost(0)
    oSupport:SetCashCost(0)
    oSupport:SetRecruit(RECRUIT_NAME)
    oSupport:SetCost(0)
    oDesignator = oSupport:GetDesignator()
  end)
  if not ok then
    log("  create failed: " .. tostring(oErr))
    restoreMinigame(st)
    return false
  end
  if not oSupport or not oDesignator then
    log("  create returned support=" .. tostring(oSupport) .. " designator=" .. tostring(oDesignator))
    restoreMinigame(st)
    return false
  end

  -- v14: the camera height.  SetZoomLimits(min, max, start) on the
  -- DESIGNATOR -- BeginSatelliteDesignation reads nStartZoom off it when
  -- it opens map mode.  min = max = start keeps the wheel deltas the
  -- resident code passes (0, 0), so only the height changes.
  local zoom = st.zoom or ZOOM
  local okZ, zErr = pcall(function() oDesignator:SetZoomLimits(zoom, zoom, zoom) end)
  log("  zoom limit -> " .. tostring(zoom) .. (okZ and "" or (" (" .. tostring(zErr) .. ")")))
  pcall(function() oDesignator:SetRadius(RADIUS) end)

  -- a leftover cooldown would make MrxSupport:Commence bail out early
  pcall(function()
    if MrxSupportManager and not MrxSupportManager.IsRecruitAvailable(RECRUIT_NAME) then
      MrxSupportManager.MakeRecruitAvailable(RECRUIT_NAME)
    end
  end)

  st.player = uP
  st.support = oSupport
  st.designator = oDesignator

  -- the vanilla support-menu call: fire immediately, install
  -- BeginSupportSequence, register in CurrentlyEquippedSupport.
  local okC, res = pcall(function() return oSupport:Commence(true) end)
  log("  Commence(true) -> ok=" .. tostring(okC) .. " res=" .. tostring(res))
  if not okC then
    log("  Commence error: " .. tostring(res))
    st.open = false
    st.support, st.designator, st.player = nil, nil, nil
    restoreMinigame(st)
    return false
  end
  if res == false or res == nil then
    log("  !! EquipDesignator returned " .. tostring(res) ..
        " -- the engine did not arm the designator (check the owner guid)")
  end

  st.open = true
  log("viewport OPEN -- aim, F5 for the ordnance menu")

  -- prove, in the log, whether the engine actually moved the camera.
  -- Event.Create hands the callback the tData entries UNPACKED (see
  -- mrxsupportdesignatorsatellite.PostEndStep), not the table.
  -- 1.2 s, not 0.5: re-entering map mode straight after a teardown needs
  -- the engine's exit transition to finish first, and a check that early
  -- reads the half-open view as a dead one.
  local S = st
  later(1.2, function(uP2, bResync)
    local oSat = overlay(uP2)
    log("  [verify] overlay=" .. tostring(oSat and "found" or "missing") ..
        " bActivated=" .. tostring(overlayActive(oSat)))
    probe(uP2, "after")
    -- if the engine already closed it (its own confirm/cancel button),
    -- stop pretending we are still open.
    if bResync and S.open and overlayActive(oSat) == false then
      log("  [verify] overlay already inactive -- state re-synced")
      S.open = false
      S.support, S.designator, S.player = nil, nil, nil
      restoreMinigame(S)
    end
  end, {uP, true})

  return true
end

-- ---------------------------------------------------------------------
-- CONFIRM: the vanilla satellite strike at whatever is under the reticle
-- ---------------------------------------------------------------------
local function reticleTarget(uP)
  local ok, x, y, z, uGuid = pcall(function() return Player.GetTargetUnderReticle(uP) end)
  if ok and x and y and z then return x, y, z, uGuid end
  ok, x, y, z = pcall(function() return Pg.FindPointFromCamera(0, 0) end)
  if ok and x and y and z then return x, y, z, nil end
  return nil
end

local function confirmAndFire()
  local st = getState()
  local uP = st.player or uPlayer()
  local oD = st.designator

  closeMenu()

  -- stale state: the engine (or a previous press) already closed it.
  if not oD then
    log("no designator in state (already closed?) -- clearing")
    teardown(uP, st)
    return false
  end
  if overlayActive(overlay(uP)) == false then
    log("note -- overlay reports inactive but a designator is live; firing anyway")
  end

  local x, y, z, uGuid = reticleTarget(uP)
  if not x then
    log("no target under the reticle -- closing instead of firing")
    teardown(uP, st)
    return false
  end
  log("satellite strike at " .. tostring(x) .. "," .. tostring(y) .. "," .. tostring(z))

  local M2 = satDesignatorModule()
  if M2 and M2.SatelliteTargettingEnd then
    -- the resident confirm handler: overlay off, map mode off,
    -- ExitSatelliteView, then PostEndStep -> CompleteDesignation -> jet + bomb
    local ok, err = pcall(function() M2.SatelliteTargettingEnd(oD, uGuid, x, y, z) end)
    log("  SatelliteTargettingEnd -> " .. tostring(ok) .. (ok and "" or (" " .. tostring(err))))
  else
    -- fallback: do the resident steps by hand
    teardown(uP, st)
    pcall(function() oD:SetTargetLocation(x, y, z) end)
    local ok, err = pcall(function() oD:CompleteDesignation() end)
    log("  fallback CompleteDesignation -> " .. tostring(ok) .. (ok and "" or (" " .. tostring(err))))
  end

  st.open = false
  st.support, st.designator, st.player = nil, nil, nil
  -- after PostEndStep (0.2 s) has had the bomb away: drop the equipped
  -- designator and put the minigame flag back.
  local S, uP2 = st, uP
  later(0.6, function()
    clearDesignatorState(uP2)
    restoreMinigame(S)
  end, {})
  log("done")
  return true
end

-- ---------------------------------------------------------------------
-- DROP: a package of rounds, on and around the reticle
-- ---------------------------------------------------------------------
-- The resident strikes repeat the same way: a chain of
-- Event.Create(TimerRelative) callbacks (MrxCarpetBomb), or N timers all
-- armed up front at 3 + i*(T/N) (MrxRocketArtillery).  Same idea here,
-- with the spread from MrxRocketArtillery's box reduced to a ring so the
-- count and the radius are both readable in one glance.

local function rnd()
  if math.randf then
    local ok, v = pcall(math.randf)
    if ok and v then return v end
  end
  return math.random()
end

-- Round i of n on a ring of the given radius, so n=1 or spread=0 puts
-- every round on one point (a column).  rot spins the ring per package so
-- two salvos on the same spot never land identically.
local function ringOffset(i, n, spread, rot)
  if n <= 1 or spread <= 0 then return 0, 0 end
  local a = rot + (i - 1) * (2 * math.pi / n)
  return math.cos(a) * spread, math.sin(a) * spread
end

local function strikeAt(ord, bx, by, bz, bQuiet)
  local ty = by + (ord.height or 80)

  local ok, res = api(Airstrike, "SpawnOrdnance",
                      ord.proto, bx, ty, bz,
                      0, ord.vel or -90, 0,
                      "distance", ord.dist or 80)

  if not ok or res == false then
    log("  spawn failed: " .. tostring(ord.proto) .. (ok and "" or (" -- " .. tostring(res))))
    if not bQuiet then toast("Spawn failed: " .. tostring(ord.label)) end
    return false
  end

  log("  " .. tostring(ord.label) .. " away at " ..
      tostring(bx) .. "," .. tostring(by) .. "," .. tostring(bz))
  if not bQuiet then toast("Dropped: " .. tostring(ord.label)) end

  local detY = impactY(ord, by)
  later(fallTime(ord), function() playFX(ord, bx, detY, bz) end, {})

  return true
end

-- The package itself, from a point already known: no view, no reticle.
-- Which is what makes REPEAT LAST possible without re-designating.
local function launchSalvo(ord, x, y, z, n, spread, gap, rot, bQuiet)
  n = math.max(1, n or 1)
  for i = 1, n do
    local dx, dz = ringOffset(i, n, spread or 0, rot or 0)
    local bx, bz = x + dx, z + dz
    local d = (gap or 0) * (i - 1)
    local o = ord
    if d <= 0 then
      strikeAt(o, bx, y, bz, bQuiet)
    else
      later(d, function() strikeAt(o, bx, y, bz, bQuiet) end, {})
    end
  end
  log("  package: " .. tostring(n) .. " x " .. tostring(ord.label) ..
      "  spread=" .. tostring(spread or 0) .. "  gap=" .. tostring(gap or 0) ..
      "  at " .. tostring(x) .. "," .. tostring(y) .. "," .. tostring(z))
  if not bQuiet then
    toast("Salvo x" .. tostring(n) .. ": " .. tostring(ord.label))
  end
  return true
end

local function dropSalvo(ord)
  local st = getState()
  local uP = st.player or uPlayer()

  closeMenu()

  -- The reticle only means something over the map: once the view is down
  -- it is back on the character, and a drop would land on our own head.
  if not st.open then
    log("drop " .. tostring(ord.label) .. ": the satellite view is not open")
    toast("Satellite view is closed -- F5 to reopen")
    return false
  end

  -- read the target while the map camera is still up: after the teardown
  -- the reticle is back over the character and the point changes.
  local x, y, z = reticleTarget(uP)
  if not x then
    log("drop " .. tostring(ord.label) .. ": no target under the reticle")
    toast("No target under the reticle")
    return false
  end
  log("drop " .. tostring(ord.label) .. " on " .. tostring(x) .. "," .. tostring(y) .. "," .. tostring(z))

  local n = st.salvo or SALVO
  local spread = st.spread or SPREAD
  local gap = st.gap or GAP
  local rot = rnd() * 2 * math.pi

  -- remember the whole package, so REPEAT LAST needs neither the view nor
  -- the reticle -- just the point it went in on.
  st.last = { ord = ord, x = x, y = y, z = z, n = n, spread = spread, gap = gap }

  teardown(uP, st)
  local o, S = ord, st
  later(DROP_SETTLE, function()
    launchSalvo(o, S.last.x, S.last.y, S.last.z, S.last.n, S.last.spread, S.last.gap, rot, false)
  end, {})
  return true
end

-- The last package again, on the same point, with a fresh ring rotation.
-- No view, no designator: the point is the one we stored when it went in.
local function repeatLast()
  local st = getState()
  local L = st.last
  closeMenu()
  if not L then
    log("repeat: nothing fired yet")
    toast("No strike yet")
    return false
  end
  log("repeat: " .. tostring(L.n) .. " x " .. tostring(L.ord.label) .. " on the same point")
  later(DROP_SETTLE, function()
    launchSalvo(L.ord, L.x, L.y, L.z, L.n, L.spread, L.gap, rnd() * 2 * math.pi, true)
  end, {})
  toast("Repeating: " .. tostring(L.ord.label))
  return true
end

-- ---------------------------------------------------------------------
-- the built-in carpet line, for comparison with our own salvo
-- ---------------------------------------------------------------------
-- MrxCarpetBomb's own numbers and its own call, step for step: a line of
-- five every 0.35 s, nTotalLines of them, along the camera's heading.  No
-- spread maths of ours in here -- if this looks better than the ring, the
-- ring is what to change.
local function cameraHeading(uP)
  local ok, yaw = pcall(function()
    return Camera.GetYaw(Player.GetCamera(uP))
  end)
  if ok and tonumber(yaw) then return yaw end
  return 0
end

local function carpetLine()
  local st = getState()
  local uP = st.player or uPlayer()

  closeMenu()

  if not st.open then
    log("carpet: the satellite view is not open")
    toast("Satellite view is closed -- F5 to reopen")
    return false
  end
  local x, y, z = reticleTarget(uP)
  if not x then
    log("carpet: no target under the reticle")
    toast("No target under the reticle")
    return false
  end

  local heading = cameraHeading(uP)
  local nLines = CARPET_LINES
  local perLine, spacing = CARPET_PER_LINE, CARPET_SPACING
  local interval = CARPET_INTERVAL
  local cx, cy, cz = x, y + CARPET_ALTITUDE, z

  log("carpet: " .. nLines .. " lines x " .. perLine .. " every " .. interval ..
      " s, heading " .. tostring(heading) .. ", from " .. tostring(cx) .. "," .. tostring(cy) .. "," .. tostring(cz))

  teardown(uP, st)

  -- one line now, then the rest chained off its return, exactly as
  -- MrxCarpetBomb.DropBomb -> NextExplosionCallback does it.
  local remaining = nLines - 1
  local step
  step = function(nx, ny, nz)
    local ok, r1, r2 = api(Airstrike, "SpawnCarpetBombLine", nx, ny, nz, heading, uP, nil, perLine, spacing)
    if not ok then
      log("  SpawnCarpetBombLine failed: " .. tostring(r1))
      return
    end
    log("  carpet line away at " .. tostring(nx) .. "," .. tostring(ny) .. "," .. tostring(nz))
    remaining = remaining - 1
    if remaining > 0 then
      later(interval, function() step(r1, ny + (10 + rnd() * 20), r2) end, {})
    end
  end

  later(DROP_SETTLE, function()
    local ok, r1, r2 = api(Airstrike, "SpawnCarpetBombLine", cx, cy, cz, heading, uP, nil, perLine, spacing)
    if not ok then
      log("  SpawnCarpetBombLine failed on the first line: " .. tostring(r1))
      toast("Carpet line unavailable")
      return
    end
    log("  carpet line away at " .. tostring(cx) .. "," .. tostring(cy) .. "," .. tostring(cz))
    step(r1, cy + (10 + rnd() * 20), r2)
  end, {})

  toast("Carpet line: " .. nLines)
  return true
end

-- ---------------------------------------------------------------------
-- CLOSE without dropping
-- ---------------------------------------------------------------------
local function closeViewport()
  local st = getState()
  local uP = st.player or uPlayer()
  log("closing")
  teardown(uP, st)
  return true
end

local function cancelStrike()
  local st = getState()
  local uP = st.player or uPlayer()
  log("strike cancelled")
  toast("Strike cancelled")
  teardown(uP, st)
  return true
end

-- ---------------------------------------------------------------------
-- camera height, live (the menu re-opens the view so it takes effect now)
-- ---------------------------------------------------------------------
local function nudgeZoom(delta)
  local st = getState()
  local z = delta and ((st.zoom or ZOOM) + delta) or ZOOM
  st.zoom = math.max(ZOOM_MIN, math.min(ZOOM_MAX, z))
  log("camera height -> " .. tostring(st.zoom))
  toast("Camera height: " .. tostring(st.zoom))

  closeMenu()

  -- Re-entering map mode 0.3 s after leaving it does not take: the engine
  -- is still running its exit transition and the view comes back with the
  -- overlay dark (that is what locked the session in the log -- the next
  -- F5 then opened a SECOND designator on top).  Give it 0.8 s.
  local uP = st.player or uPlayer()
  if st.open then teardown(uP, st) end
  later(0.8, function() openViewport() end, {})
  return st.zoom
end

-- ---------------------------------------------------------------------
-- the package knobs: stepped from the menu, held in state
-- ---------------------------------------------------------------------
-- The labels are read when the menu is BUILT, and the menu is rebuilt on
-- every F5, so a press shows the value the next press will use.
local function nextIn(steps, cur)
  cur = tonumber(cur) or steps[1]
  for i = 1, #steps do
    if steps[i] == cur then return steps[(i % #steps) + 1] end
  end
  return steps[1]
end

local function cycle(key, steps, fallback)
  local st = getState()
  local cur = tonumber(st[key]) or fallback
  local n = nextIn(steps, cur)
  st[key] = n
  local unit = (key == "gap") and " s" or ""
  log("  " .. key .. " -> " .. tostring(n) .. unit)
  toast(key:sub(1, 1):upper() .. key:sub(2) .. ": " .. tostring(n) .. unit)
  return n
end

-- the same three knobs, set straight from the console
local function setKnob(key, n, fallback)
  local st = getState()
  st[key] = tonumber(n) or fallback
  log("  " .. key .. " -> " .. tostring(st[key]))
  return st[key]
end

-- ---------------------------------------------------------------------
-- the menu
-- ---------------------------------------------------------------------
local function ordnanceMenu()
  local E = ess()
  if not (E and E.UI and type(E.UI.Menu) == "function") then return nil end

  local m = E.UI.Menu{ title = "SATELLITE ORDNANCE (multi)", id = "SatDesMultiOrdnance", key = "f5" }

  m:entry("Satellite Bomb (vanilla flyby)", function()
    if getState().open then
      confirmAndFire()
    else
      closeMenu()
    end
  end)

  m:header("DIRECT DROPS")
  for i = 1, #ORDNANCE do
    local ord = ORDNANCE[i]
    m:entry(ord.label, function() dropSalvo(ord) end)
  end

  m:header("PACKAGE")
  m:entry("Salvo rounds: x" .. tostring(getState().salvo or SALVO) ..
          "  (next: x" .. tostring(nextIn(SALVO_STEPS, getState().salvo or SALVO)) .. ")",
          function() cycle("salvo", SALVO_STEPS, SALVO) end)
  m:entry("Spread: " .. tostring(getState().spread or SPREAD) ..
          "  (next: " .. tostring(nextIn(SPREAD_STEPS, getState().spread or SPREAD)) .. ")",
          function() cycle("spread", SPREAD_STEPS, SPREAD) end)
  m:entry("Gap: " .. tostring(getState().gap or GAP) .. " s" ..
          "  (next: " .. tostring(nextIn(GAP_STEPS, getState().gap or GAP)) .. " s)",
          function() cycle("gap", GAP_STEPS, GAP) end)
  m:entry("Carpet line (" .. CARPET_LINES .. " x " .. CARPET_PER_LINE .. ", built in)",
          function() carpetLine() end)
  m:entry("Repeat last package", function() repeatLast() end)

  m:header("CAMERA HEIGHT")
  m:entry("Lower   (-" .. ZOOM_STEP .. ")", function() nudgeZoom(-ZOOM_STEP) end)
  m:entry("Higher (+" .. ZOOM_STEP .. ")", function() nudgeZoom(ZOOM_STEP) end)
  m:entry("Reset (" .. ZOOM .. ")", function() nudgeZoom(nil) end)

  m:header("EXIT")
  m:entry("Cancel Strike", function()
    closeMenu()
    cancelStrike()
  end)

  ordnanceMenuRef = m
  return m
end

-- ---------------------------------------------------------------------
-- DIAGNOSTIC
-- ---------------------------------------------------------------------
local function diagnose()
  local st = getState()
  local uP = uPlayer()
  local E = ess()
  log("--- diagnostic: satellite multi ---")
  log("uPlayer (GetLocalPlayer)  = " .. tostring(uP))
  log("uChar   (GetLocalCharacter) = " .. tostring(uChar()))
  log("owner on designator      = " .. tostring(st.designator and st.designator.uOwner))
  local oSat = overlay(uP)
  log("overlay: " .. (oSat and ("exists, bActivated=" .. tostring(overlayActive(oSat))) or "NOT FOUND"))
  log("modules: satbomb=" .. tostring(satModule() ~= nil) ..
       " satdesignator=" .. tostring(satDesignatorModule() ~= nil) ..
       " guimanager=" .. tostring(MrxGuiManager ~= nil) ..
       " guisatellite=" .. tostring(MrxGuiSatellite ~= nil) ..
       " sound=" .. tostring(MrxSound ~= nil) ..
       " supportmanager=" .. tostring(MrxSupportManager ~= nil) ..
       " ess=" .. tostring(E ~= nil))
  if MrxGuiSatellite then
    log("UseMinigame() = " .. tostring(select(2, pcall(function() return MrxGuiSatellite.UseMinigame() end))))
  end
  log("state.open = " .. tostring(st.open) .. "  zoom = " .. tostring(st.zoom))
  log("package: salvo = " .. tostring(st.salvo or SALVO) ..
      "  spread = " .. tostring(st.spread or SPREAD) ..
      "  gap = " .. tostring(st.gap or GAP))
  if st.last then
    log("last: " .. tostring(st.last.n) .. " x " .. tostring(st.last.ord and st.last.ord.label) ..
        " at " .. tostring(st.last.x) .. "," .. tostring(st.last.y) .. "," .. tostring(st.last.z))
  end
  probe(uP, "diag")
  log("--- end diagnostic ---")
end

-- ---------------------------------------------------------------------
-- PUBLIC API
-- ---------------------------------------------------------------------
_G.SatDesignatorMulti = {
  open     = openViewport,
  close    = closeViewport,
  fire     = confirmAndFire,
  zoom     = function(n)
    local st = getState()
    st.zoom = math.max(ZOOM_MIN, math.min(ZOOM_MAX, tonumber(n) or ZOOM))
    log("camera height -> " .. tostring(st.zoom))
    return st.zoom
  end,
  drop     = function(label)
    local ord = findOrdnance(label)
    if not ord then
      log("no ordnance named '" .. tostring(label) .. "'")
      return false
    end
    return dropSalvo(ord)
  end,
  salvo    = function(n) return setKnob("salvo", n, SALVO) end,
  spread   = function(n) return setKnob("spread", n, SPREAD) end,
  gap      = function(n) return setKnob("gap", n, GAP) end,
  carpet   = carpetLine,
  repeatLast = repeatLast,
  ["repeat"] = repeatLast,
  menu     = function()
    local st = getState()
    local m = ordnanceMenu()
    if not m then
      log("Ess.UI.Menu not available -- open the view only")
      return openViewport()
    end
    if not st.open then openViewport() end
    return showMenu(m)
  end,
  diagnose = diagnose,
  status   = function()
    local st = getState()
    return {
      open = st.open,
      zoom = st.zoom,
      support = st.support,
      designator = st.designator,
    }
  end,
}

-- ---------------------------------------------------------------------
-- hotkey entry: F5 opens the view, then toggles the ordnance menu
-- ---------------------------------------------------------------------
local st = getState()

if not st.open then
  openViewport()

else
  -- view is up: F5 toggles the ordnance menu.  Without Ess there is no
  -- menu to show, so fall back to v13's fire-on-F5.
  local m = ordnanceMenu()
  if not m then
    log("Ess.UI.Menu not available -- F5 fires the vanilla satellite bomb")
    confirmAndFire()
  elseif m:isOpen() then
    m:close()
    log("menu closed -- still viewing, F5 to pick again")
  else
    showMenu(m)
    log("menu open -- pick a round, or BACK to keep aiming")
  end
end