local _, W = ...

-- The swing timer: a thin bar under the cast bar that fills up to your next auto attack.
--
-- Forever fires PLAYER_SWING(swingDuration, swingType) each time one of your auto attacks goes
-- off, and the duration is a plain number even in combat (probed on build 71139). Main-hand and
-- ranged swings (bow, gun, wand) share one bar, because you only ever do one of them at a time.
-- Off-hand swings get an optional second bar underneath.

local Num = W.Num

local MAIN, OFF, RANGED = 0, 1, 2
if Enum and Enum.PlayerSwingType then
  MAIN = Enum.PlayerSwingType.MainHand or MAIN
  OFF = Enum.PlayerSwingType.OffHand or OFF
  RANGED = Enum.PlayerSwingType.Ranged or RANGED
end

local COLOR_MELEE = { 0.35, 0.85, 0.4 }
local COLOR_RANGED = { 0.2, 0.65, 1.0 }
local COLOR_OFF = { 1.0, 0.6, 0.15 }
local COLOR_OUT_OF_RANGE = { 0.9, 0.15, 0.15 }
local COLOR_QUEUED = { 1.0, 0.85, 0.2 } -- set from the skin

local LINGER = 0.6    -- seconds a finished swing stays before the bar hides ("only while swinging")
local IDLE_ALPHA = 0.45

local root = W.root

local function NewSwing()
  local bar = W.NewBar(root)
  bar.start, bar.length, bar.running = 0, 0, false
  bar.lastLength = nil -- the last readable swing length, used if one arrives hidden
  bar:Hide()
  return bar
end

local main = NewSwing()
local off = NewSwing()

main.color, off.color = COLOR_MELEE, COLOR_OFF
main.kind = nil -- MAIN or RANGED: what the shared bar last swung with (nil until it has swung)

local preview = false

-- Range. The game reports, per kind of swing, whether the target is within auto-attack range:
-- true, false, or nil when there's nothing to check (no target, can't be attacked, no weapon).
-- Nil is never treated as out of range.
local inRange = {}

local function OutOfRange(bar)
  if not W.db.swingRange then return false end
  if bar == off then return inRange[OFF] == false end
  if main.kind then return inRange[main.kind] == false end
  -- not swung yet: red only when no weapon can reach (a hunter at bow range is in range)
  if inRange[MAIN] == true or inRange[RANGED] == true then return false end
  return inRange[MAIN] == false or inRange[RANGED] == false
end

-- Attacks that replace your next melee swing (Heroic Strike, Cleave, Maul, Raptor Strike). The
-- game says one is queued with C_Spell.IsCurrentSpell, asked by name so every rank counts; the
-- names come from the spell IDs, so they are in the game's language.
local ON_NEXT_SWING = {
  WARRIOR = { 78, 845 }, -- Heroic Strike, Cleave
  DRUID = { 6807 },      -- Maul
  HUNTER = { 2973 },     -- Raptor Strike
}
local queueNames = {}
do
  local _, class = UnitClass("player")
  local getName = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
  for _, id in ipairs(ON_NEXT_SWING[class] or {}) do
    local ok, name = pcall(getName, id)
    if ok and type(name) == "string" and name ~= "" then queueNames[#queueNames + 1] = name end
  end
end

local queued = false

local function ReadQueued()
  local isCurrent = (C_Spell and C_Spell.IsCurrentSpell) or IsCurrentSpell
  if not isCurrent or not W.db.swingQueued then return false end
  for _, name in ipairs(queueNames) do
    local ok, current = pcall(isCurrent, name)
    if ok and not W.IsSecret(current) and current == true then return true end
  end
  return false
end

local function ApplyColor(bar)
  local color = bar.color
  if OutOfRange(bar) then
    color = COLOR_OUT_OF_RANGE
  elseif queued and bar == main and main.kind ~= RANGED then
    color = COLOR_QUEUED
  end
  bar:SetStatusBarColor(color[1], color[2], color[3])
end

-- Whether a weapon (not a shield or a held item) is in the off-hand slot.
local function DualWielding()
  local id = GetInventoryItemID("player", 17)
  if not id or W.IsSecret(id) then return false end
  local ok, _, _, _, slot = pcall(C_Item.GetItemInfoInstant, id)
  return ok and (slot == "INVTYPE_WEAPON" or slot == "INVTYPE_WEAPONOFFHAND")
end

-- Whether a bar that isn't mid-swing should be on screen.
local function ShownWhenIdle(bar)
  local mode = W.db.swingVisibility
  if mode == "ALWAYS" then return true end
  -- in combat, but only once this bar has swung: a caster who never melees sees nothing
  if mode == "COMBAT" then return InCombatLockdown() and bar.lastLength ~= nil end
  return bar.endedAt ~= nil and GetTime() - bar.endedAt < LINGER
end

local function Refresh(bar)
  if bar == off and not W.db.offHandBar then
    bar:Hide()
    return
  end
  if bar.running then
    ApplyColor(bar)
    bar:SetAlpha(1)
    bar:Show()
  elseif preview and (bar ~= off or DualWielding()) then
    -- unlocked and not swinging: a sample fill, so the bar can be seen and sized
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(bar == off and 0.35 or 0.7)
    local color = bar == off and COLOR_OFF or COLOR_MELEE
    bar:SetStatusBarColor(color[1], color[2], color[3])
    bar:SetAlpha(1)
    bar:Show()
  elseif ShownWhenIdle(bar) and (bar ~= off or bar.lastLength) then
    -- idle: a full, dimmed bar means "ready"
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(1)
    ApplyColor(bar)
    -- out of range is a warning, so it isn't dimmed
    bar:SetAlpha(OutOfRange(bar) and 1 or IDLE_ALPHA)
    bar:Show()
  else
    bar:Hide()
  end
end

local function OnUpdate(bar)
  if bar.running then
    local elapsed = GetTime() - bar.start
    if elapsed >= bar.length then
      bar.running = false
      bar.endedAt = GetTime()
      Refresh(bar)
    else
      bar:SetValue(elapsed)
    end
  elseif not preview and W.db.swingVisibility == "SWINGING" and not ShownWhenIdle(bar) then
    bar:Hide()
  end
end
main:SetScript("OnUpdate", OnUpdate)
off:SetScript("OnUpdate", OnUpdate)

local function StartSwing(bar, length, color)
  length = Num(length) or bar.lastLength
  if not length or length <= 0 then return end
  bar.lastLength = length
  bar.start, bar.length, bar.running = GetTime(), length, true
  bar.endedAt = nil
  bar:SetMinMaxValues(0, length)
  bar:SetValue(0)
  bar.color = color
  Refresh(bar)
end

local registered = W.OnEvent("PLAYER_SWING", function(duration, swingType)
  swingType = Num(swingType)
  if swingType == OFF then
    StartSwing(off, duration, COLOR_OFF)
  elseif swingType == RANGED then
    main.kind = RANGED
    StartSwing(main, duration, COLOR_RANGED)
  else
    main.kind = MAIN
    StartSwing(main, duration, COLOR_MELEE)
  end
end)
W.swingEventExists = registered

-- PLAYER_SWING_RANGE_UPDATE(swingType, isInRange, checksRange) only fires for kinds of swing we
-- have asked the game to watch, so ask for all three.
local function ReadRange(kind)
  local ok, result = pcall(C_SwingTimer.IsTargetWithinSwingRange, kind)
  if ok and not W.IsSecret(result) and type(result) == "boolean" then
    inRange[kind] = result
  else
    inRange[kind] = nil
  end
end

if C_SwingTimer and C_SwingTimer.EnableRangeCheck and C_SwingTimer.IsTargetWithinSwingRange then
  W.OnEvent("PLAYER_ENTERING_WORLD", function()
    for _, kind in ipairs({ MAIN, OFF, RANGED }) do
      pcall(C_SwingTimer.EnableRangeCheck, kind, true)
      ReadRange(kind)
    end
    Refresh(main)
    Refresh(off)
  end)

  W.OnEvent("PLAYER_SWING_RANGE_UPDATE", function(swingType, isInRange, checksRange)
    swingType = Num(swingType)
    if not swingType then return end
    if W.IsSecret(isInRange) or W.IsSecret(checksRange) or not checksRange then
      inRange[swingType] = nil
    else
      inRange[swingType] = isInRange and true or false
    end
    Refresh(main)
    Refresh(off)
  end)
end

-- Queuing or unqueuing an attack, and the swing that uses it up.
local function CheckQueued()
  local now = ReadQueued()
  if now ~= queued then
    queued = now
    Refresh(main)
  end
end
if #queueNames > 0 then
  W.OnEvent("CURRENT_SPELL_CAST_CHANGED", CheckQueued)
  W.OnEvent("ACTIONBAR_UPDATE_STATE", CheckQueued)
  W.OnEvent("UNIT_SPELLCAST_SUCCEEDED", CheckQueued, true)
  W.OnEvent("PLAYER_SWING", CheckQueued)
end

W.OnEvent("PLAYER_REGEN_DISABLED", function() Refresh(main) Refresh(off) end)
W.OnEvent("PLAYER_REGEN_ENABLED", function() Refresh(main) Refresh(off) end)

-- Putting a weapon on or taking it off: an old off-hand reading no longer means anything.
W.OnEvent("PLAYER_EQUIPMENT_CHANGED", function(slot)
  if slot == 17 then
    off.running, off.lastLength, off.endedAt = false, nil, nil
    W.Apply() -- above the cast bar, the room kept for the off-hand bar depends on the weapon
  end
end)

-- Whether room is kept for the off-hand bar.
local function OffHandRoom()
  return W.db.offHandBar and DualWielding()
end

-- How far the swing bars push the cast bar down when they sit above it. The resource bar and the
-- combo points stay where they are. Zero when the swing bars hang below.
function W.SwingStackHeight()
  local db = W.db
  if db.swingPosition ~= "ABOVE" then return 0 end
  return (db.swingHeight + 2) * (OffHandRoom() and 2 or 1)
end

W.AddLayout(function()
  local db = W.db
  local skin = W.Skin()
  W.SkinColor(COLOR_MELEE, skin.melee)
  W.SkinColor(COLOR_RANGED, skin.ranged)
  W.SkinColor(COLOR_OFF, skin.off)
  W.SkinColor(COLOR_QUEUED, skin.queued or COLOR_QUEUED)
  queued = #queueNames > 0 and ReadQueued()
  main:ClearAllPoints()
  off:ClearAllPoints()
  if db.swingPosition == "ABOVE" then
    -- where the cast bar normally starts, right under the resource bar: main hand, then the
    -- off-hand, then the cast bar, which is pushed down to make room
    main:SetPoint("TOPLEFT", root, "TOPLEFT", 0, 0)
    main:SetPoint("TOPRIGHT", root, "TOPRIGHT", 0, 0)
  else
    main:SetPoint("TOPLEFT", root, "BOTTOMLEFT", 0, -2)
    main:SetPoint("TOPRIGHT", root, "BOTTOMRIGHT", 0, -2)
  end
  off:SetPoint("TOPLEFT", main, "BOTTOMLEFT", 0, -2)
  off:SetPoint("TOPRIGHT", main, "BOTTOMRIGHT", 0, -2)
  main:SetHeight(db.swingHeight)
  off:SetHeight(db.swingHeight)
  Refresh(main)
  Refresh(off)
end)

W.AddPreview(function(on)
  preview = on
  Refresh(main)
  Refresh(off)
end)
