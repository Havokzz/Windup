local _, W = ...

-- The cast bar: spell icon on the left, name, and the time as "1.2 / 2.0".
--
-- On Forever the player's own cast times are plain numbers, in and out of combat (probed on
-- build 71139), so the bar is driven from them. If a build ever hides them, the bar falls back
-- to the client's duration object, which a status bar can animate without the add-on reading it.

local Num, Str, IsSecret = W.Num, W.Str, W.IsSecret

local FADE = 0.3           -- seconds a finished bar takes to fade out
local HOLD_INTERRUPT = 0.5 -- seconds "Interrupted" stays before fading
local HOLD_SUCCESS = 0.1

local COLOR_CAST = { 1.0, 0.7, 0.0 }
local COLOR_CHANNEL = { 0.3, 0.75, 0.3 }
local COLOR_SUCCESS = { 0.4, 0.9, 0.4 }
local COLOR_FAIL = { 0.85, 0.2, 0.2 }

local root = W.root

local cast = CreateFrame("Frame", nil, root)
cast:Hide() -- placed in the layout below

local icon = cast:CreateTexture(nil, "ARTWORK")
icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
local iconBacking = cast:CreateTexture(nil, "BACKGROUND")
iconBacking:SetColorTexture(0, 0, 0, 0.65)
iconBacking:SetPoint("TOPLEFT", icon, -1, 1)
iconBacking:SetPoint("BOTTOMRIGHT", icon, 1, -1)

local bar = W.NewBar(cast)

local spark = bar:CreateTexture(nil, "OVERLAY")
spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
spark:SetBlendMode("ADD")

local nameText = bar:CreateFontString(nil, "OVERLAY")
local timeText = bar:CreateFontString(nil, "OVERLAY")
nameText:SetWordWrap(false)
timeText:SetWordWrap(false)

-- What the bar is doing now.
local state = {
  active = false,   -- a cast or channel is running
  channel = false,
  timed = false,    -- start and finish are readable numbers
  start = 0,
  finish = 0,
  castID = nil,     -- the cast's ID, to tell its events from another spell's
  success = false,
  fadeAt = nil,     -- when the finished bar starts fading
  preview = false,
}

local function SetColor(color)
  bar:SetStatusBarColor(color[1], color[2], color[3])
end

local function TimeString(shown, total)
  if W.db.timeFormat == "REMAINING" then
    local left = state.channel and shown or (total - shown)
    return ("%.1f"):format(left < 0 and 0 or left)
  end
  return ("%.1f / %.1f"):format(shown, total)
end

-- A usable icon: a file ID above zero or a path. Nil for anything else.
local function Icon(value)
  if IsSecret(value) then return nil end
  if type(value) == "number" and value > 0 then return value end
  if type(value) == "string" and value ~= "" then return value end
  return nil
end

-- The icon of the item a crafting spell makes, tried a few ways since not every one answers for
-- every recipe. Nil when none does, and the game's own icon is kept.
local function CraftedIcon(spellID, name)
  local trade = C_TradeSkillUI
  if spellID and trade then
    if trade.GetRecipeOutputItemData then
      local ok, output = pcall(trade.GetRecipeOutputItemData, spellID)
      if ok and type(output) == "table" then
        local icon = Icon(output.icon)
        if icon then return icon end
        local itemID = Num(output.itemID)
        if itemID and C_Item and C_Item.GetItemIconByID then
          local okIcon, itemIcon = pcall(C_Item.GetItemIconByID, itemID)
          if okIcon and Icon(itemIcon) then return itemIcon end
        end
      end
    end
    if trade.GetRecipeInfo then
      local ok, info = pcall(trade.GetRecipeInfo, spellID)
      if ok and type(info) == "table" and Icon(info.icon) then return info.icon end
    end
  end
  -- last try: an item with the same name as the cast, if the game has it on record
  local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if name and getInfo then
    local ok, _, _, _, _, _, _, _, _, _, itemIcon = pcall(getInfo, name)
    if ok and Icon(itemIcon) then return itemIcon end
  end
  return nil
end

-- Reads the running cast's times from the game. False when nothing is being cast.
local function ReadTimes()
  local name, text, texture, startMS, endMS, castID, isTradeSkill, spellID, _
  if state.channel then
    name, text, texture, startMS, endMS = UnitChannelInfo("player")
  else
    name, text, texture, startMS, endMS, isTradeSkill, castID, _, spellID = UnitCastingInfo("player")
  end
  if not IsSecret(name) and name == nil then return false end
  -- crafting: the game only gives a generic icon, so show the item being made
  if not IsSecret(isTradeSkill) and isTradeSkill then
    texture = CraftedIcon(Num(spellID), Str(name)) or texture
  end
  -- The second value is the text meant for display, as the game's own cast bar uses. Some
  -- internal spells have names like "Opening - No Text", so the name is only the fallback, and
  -- that suffix is trimmed from it.
  -- A channel's display text is just "Channeling", so channels show the spell's name instead.
  if not state.channel and (IsSecret(text) or (type(text) == "string" and text ~= "")) then
    nameText:SetText(text)
  elseif Str(name) then
    nameText:SetText((name:gsub("%s*%-%s*No Text$", "")))
  else
    nameText:SetText(name)
  end
  icon:SetTexture(texture)
  state.castID = Str(castID)
  startMS, endMS = Num(startMS), Num(endMS)
  if startMS and endMS and endMS > startMS then
    state.timed = true
    state.start, state.finish = startMS / 1000, endMS / 1000
    bar:SetMinMaxValues(0, state.finish - state.start)
  else
    -- hidden times: let the client animate the bar itself
    state.timed = false
    local getDuration = state.channel and UnitChannelDuration or UnitCastingDuration
    local ok, duration = pcall(getDuration, "player")
    if ok and duration ~= nil and bar.SetTimerDuration then
      pcall(bar.SetTimerDuration, bar, duration)
    end
    timeText:SetText("")
    spark:Hide()
  end
  return true
end

-- The sample shown while the bars are unlocked and nothing is being cast.
local function ShowSample()
  state.channel = false
  SetColor(COLOR_CAST)
  bar:SetMinMaxValues(0, 2)
  bar:SetValue(1.2)
  icon:SetTexture(136048) -- Lightning Bolt
  nameText:SetText("Spell name")
  timeText:SetText(TimeString(1.2, 2))
  spark:Show()
  spark:SetPoint("CENTER", bar, "LEFT", bar:GetWidth() * 0.6, 0)
  cast:SetAlpha(1)
  cast:Show()
end

local function Start(channel)
  state.channel = channel
  if not ReadTimes() then return end
  state.active = true
  state.shownTenth = nil
  state.success = false
  state.fadeAt = nil
  SetColor(channel and COLOR_CHANNEL or COLOR_CAST)
  spark:SetShown(state.timed)
  cast:SetAlpha(1)
  cast:Show()
end

-- Ends the running cast: "success", "interrupted" or "stopped".
local function Finish(how)
  if not state.active then return end
  state.active = false
  spark:Hide()
  local now = GetTime()
  if how == "interrupted" then
    SetColor(COLOR_FAIL)
    nameText:SetText(INTERRUPTED or "Interrupted")
    timeText:SetText("")
    state.fadeAt = now + HOLD_INTERRUPT
  elseif how == "success" then
    SetColor(COLOR_SUCCESS)
    if state.timed then
      local total = state.finish - state.start
      bar:SetValue(state.channel and 0 or total)
    end
    state.fadeAt = now + HOLD_SUCCESS
  else
    state.fadeAt = now
  end
end

-- True when an event's cast ID is the running cast's (or either one can't be read).
local function IsOurs(castID)
  castID = Str(castID)
  return not castID or not state.castID or castID == state.castID
end

cast:SetScript("OnUpdate", function()
  local now = GetTime()
  if state.active then
    if not state.timed then return end
    local total = state.finish - state.start
    local elapsed = now - state.start
    if elapsed < 0 then elapsed = 0 elseif elapsed > total then elapsed = total end
    local shown = state.channel and (total - elapsed) or elapsed
    bar:SetValue(shown)
    -- the text only shows tenths of a second, so it's only rebuilt when the tenth changes
    local tenth = math.floor(shown * 10)
    if tenth ~= state.shownTenth then
      state.shownTenth = tenth
      timeText:SetText(TimeString(shown, total))
    end
    spark:SetPoint("CENTER", bar, "LEFT", bar:GetWidth() * (shown / total), 0)
    -- no end event arrived (it can happen across a loading screen): don't sit on screen forever
    if now > state.finish + 1 then Finish("stopped") end
  elseif state.fadeAt then
    local progress = (now - state.fadeAt) / FADE
    if progress >= 1 then
      state.fadeAt = nil
      if state.preview then ShowSample() else cast:Hide() end
    elseif progress > 0 then
      cast:SetAlpha(1 - progress)
    end
  elseif not state.preview then
    cast:Hide()
  end
end)

-- Events --------------------------------------------------------------------------------------------

W.OnEvent("UNIT_SPELLCAST_START", function() Start(false) end, true)
W.OnEvent("UNIT_SPELLCAST_CHANNEL_START", function() Start(true) end, true)

-- Pushback: the game moves the cast's start and end.
W.OnEvent("UNIT_SPELLCAST_DELAYED", function()
  if state.active and not state.channel then ReadTimes() end
end, true)
W.OnEvent("UNIT_SPELLCAST_CHANNEL_UPDATE", function()
  if state.active and state.channel then ReadTimes() end
end, true)

W.OnEvent("UNIT_SPELLCAST_SUCCEEDED", function(_, castID)
  if state.active and not state.channel and IsOurs(castID) then state.success = true end
end, true)

W.OnEvent("UNIT_SPELLCAST_INTERRUPTED", function(_, castID)
  if state.active and not state.channel and IsOurs(castID) then Finish("interrupted") end
end, true)

W.OnEvent("UNIT_SPELLCAST_STOP", function(_, castID)
  if state.active and not state.channel and IsOurs(castID) then
    Finish(state.success and "success" or "stopped")
  end
end, true)

W.OnEvent("UNIT_SPELLCAST_CHANNEL_STOP", function()
  if state.active and state.channel then
    -- a channel that ran its full length ended by itself; one cut short was stopped
    local full = state.timed and GetTime() >= state.finish - 0.2
    Finish(full and "success" or "stopped")
  end
end, true)

-- Logging in or leaving a loading screen in the middle of a cast.
W.OnEvent("PLAYER_ENTERING_WORLD", function()
  state.active = false
  Start(false)
  if not state.active then Start(true) end
  if not state.active then
    if state.preview then ShowSample() else cast:Hide() end
  end
end)

-- The game's own cast bar -----------------------------------------------------------------------------

local blizzardHidden = false

local function HideBlizzardBar()
  if blizzardHidden then return end
  local theirs = PlayerCastingBarFrame or CastingBarFrame
  if not theirs then return end
  theirs:UnregisterAllEvents()
  theirs:Hide()
  blizzardHidden = true
end

-- Layout --------------------------------------------------------------------------------------------

W.AddLayout(function()
  local db = W.db
  local height = db.castHeight

  -- pushed down by the swing bars when they sit above the cast bar
  local push = W.SwingStackHeight and W.SwingStackHeight() or 0
  cast:ClearAllPoints()
  cast:SetPoint("TOPLEFT", root, "TOPLEFT", 0, -push)
  cast:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", 0, -push)

  icon:ClearAllPoints()
  bar:ClearAllPoints()
  if db.showIcon then
    icon:SetSize(height, height)
    icon:SetPoint("LEFT", cast, "LEFT", 0, 0)
    icon:Show()
    iconBacking:Show()
    bar:SetPoint("TOPLEFT", cast, "TOPLEFT", height + 2, 0)
  else
    icon:Hide()
    iconBacking:Hide()
    bar:SetPoint("TOPLEFT", cast, "TOPLEFT", 0, 0)
  end
  bar:SetPoint("BOTTOMRIGHT", cast, "BOTTOMRIGHT", 0, 0)

  spark:SetSize(16, height * 2.2)

  local fontSize = math.max(8, math.floor(height * 0.55 + 0.5))
  nameText:SetFont(STANDARD_TEXT_FONT, fontSize, "OUTLINE")
  timeText:SetFont(STANDARD_TEXT_FONT, fontSize, "OUTLINE")

  -- the time goes where asked; the name takes the other side
  nameText:ClearAllPoints()
  timeText:ClearAllPoints()
  local barWidth = db.width - (db.showIcon and (height + 2) or 0)
  if db.timePosition == "LEFT" then
    timeText:SetPoint("LEFT", bar, "LEFT", 4, 0)
    timeText:SetJustifyH("LEFT")
    nameText:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
    nameText:SetJustifyH("RIGHT")
    nameText:SetWidth(math.max(10, barWidth * 0.55))
  elseif db.timePosition == "CENTER" then
    timeText:SetPoint("CENTER", bar, "CENTER", 0, 0)
    timeText:SetJustifyH("CENTER")
    nameText:SetPoint("LEFT", bar, "LEFT", 4, 0)
    nameText:SetJustifyH("LEFT")
    nameText:SetWidth(math.max(10, barWidth * 0.35))
  else
    timeText:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
    timeText:SetJustifyH("RIGHT")
    nameText:SetPoint("LEFT", bar, "LEFT", 4, 0)
    nameText:SetJustifyH("LEFT")
    nameText:SetWidth(math.max(10, barWidth * 0.6))
  end

  if db.hideBlizzard then HideBlizzardBar() end
end)

-- While unlocked the bar shows a sample whenever nothing is being cast, so there's something to
-- drag and size. Real casts still play over it.
W.AddPreview(function(on)
  state.preview = on
  if state.active or state.fadeAt then return end
  if on then ShowSample() else cast:Hide() end
end)
