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

-- The spell queue window: a spell pressed in the last stretch of a cast (the SpellQueueWindow
-- setting, 400ms by default) is queued and goes off the moment the cast ends. That stretch of the
-- bar is marked, so it shows when the next spell can be pressed. A channel drains towards the
-- left, so its zone is at the left end.
--
-- The band is the bar's dark background at a different opacity: the background stops where the
-- band starts, and the band fills the rest. The fill is drawn over both.
--
-- (Quartz marks latency here instead, but Forever starts the bar the instant the key is pressed,
-- so there is no delay to show: measured as 0 on a 150ms connection.)
local queueZone = bar:CreateTexture(nil, "BACKGROUND")
queueZone:Hide()

-- The band's colours, by the queueColor setting. DARK is the default: the background is black at
-- 0.65, so a darker stretch of it is easy to miss unless you look for it. The others are for
-- players who want the band to stand out. CLASS is looked up from the player's class.
local QUEUE_COLORS = {
  DARK = { 0, 0, 0 },
  GOLD = { 1.0, 0.7, 0.0 },
  RED = { 0.9, 0.1, 0.1 },
  WHITE = { 1, 1, 1 },
  GREEN = { 0.3, 0.9, 0.4 },
  BLUE = { 0.3, 0.7, 1.0 },
}
local QUEUE_DARK_ALPHA = 0.9
-- a colour is dimmed and nearly solid, which looks like that colour laid over the dark background
local QUEUE_TINT, QUEUE_TINT_ALPHA = 0.7, 0.86

-- The band's colour for a queueColor choice (the one in use when none is given).
local function QueueColor(choice)
  choice = choice or W.db.queueColor
  local color = QUEUE_COLORS[choice]
  if choice == "CLASS" then
    local _, class = UnitClass("player")
    color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if color then
      return color.r * QUEUE_TINT, color.g * QUEUE_TINT, color.b * QUEUE_TINT, QUEUE_TINT_ALPHA
    end
  elseif color and choice ~= "DARK" then
    return color[1] * QUEUE_TINT, color[2] * QUEUE_TINT, color[3] * QUEUE_TINT, QUEUE_TINT_ALPHA
  end
  return 0, 0, 0, QUEUE_DARK_ALPHA
end
W.QueueColor = QueueColor -- the options show a sample of each choice

-- Slanted ends (a skin's `slant`) ----------------------------------------------------------------
--
-- The bar becomes a parallelogram leaning like "/": its top edge starts `slantCut` pixels in from
-- the left, its bottom edge stops that far short of the right. The background and the queue band
-- are plain images, so their corners are simply moved. The fill is redrawn by the game as a cast
-- runs and loses moved corners, so it is cut to shape by two masks instead, one over each end.
local slantCut = 0
local edge = 1 -- how far the background reaches past the bar: a hairline, or 0 inside a skin's frame
local slantLeft = false -- whether the left end leans too (a skin's `slantLeft`); the right always does

-- Moves a plain image's corners. Corner 1 is the upper left, 2 the lower left, 4 the lower right.
-- The piece at the bar's left end leans in from its top; any piece after it leans its bottom
-- back to meet the one before. Every piece's right edge leans the same way.
local function Shape(texture, leftmost)
  if not texture.SetVertexOffset then return end
  local cut = slantCut
  pcall(texture.SetVertexOffset, texture, 1, (leftmost and slantLeft) and cut or 0, 0)
  pcall(texture.SetVertexOffset, texture, 2, leftmost and 0 or -cut, 0)
  pcall(texture.SetVertexOffset, texture, 4, -cut, 0)
end

local MASK_LEFT = "Interface\\AddOns\\Windup\\Media\\slant-left"
local MASK_RIGHT = "Interface\\AddOns\\Windup\\Media\\slant-right"
local maskLeft, maskRight
local masked = nil -- the fill texture wearing the masks now

local function MaskFill()
  local fill = bar:GetStatusBarTexture()
  local cut = slantCut
  if cut > 0 and fill and fill.AddMaskTexture and bar.CreateMaskTexture then
    if not maskLeft then
      maskLeft = bar:CreateMaskTexture()
      maskLeft:SetTexture(MASK_LEFT, "CLAMP", "CLAMP")
      maskRight = bar:CreateMaskTexture()
      maskRight:SetTexture(MASK_RIGHT, "CLAMP", "CLAMP")
    end
    maskLeft:ClearAllPoints()
    maskLeft:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
    maskLeft:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
    maskLeft:SetWidth(cut)
    -- on the fill's own right edge, so its leading edge leans as it moves and lands flush with
    -- the bar's leaning end when the cast completes
    maskRight:ClearAllPoints()
    maskRight:SetPoint("TOPRIGHT", fill, "TOPRIGHT", 0, 0)
    maskRight:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT", 0, 0)
    maskRight:SetWidth(cut)
    if masked then
      masked:RemoveMaskTexture(maskLeft)
      masked:RemoveMaskTexture(maskRight)
    end
    if slantLeft then fill:AddMaskTexture(maskLeft) end
    fill:AddMaskTexture(maskRight)
    masked = fill
  elseif masked then
    masked:RemoveMaskTexture(maskLeft)
    masked:RemoveMaskTexture(maskRight)
    masked = nil
  end
end

-- Frame (a skin's `frame`) --------------------------------------------------------------------------
--
-- A solid dark border round the bar with a soft shadow under it. The border is two overlapping
-- rectangles, one a pixel wider and one a pixel taller, which leaves each outer corner a pixel
-- short: at this size that reads as a rounded corner. The shadow is two fainter, larger
-- rectangles dropped a pixel. All four sit behind the bar and lean with it.
local FRAME_COLOR = { 0.024, 0.024, 0.027 }
local TRACK_COLOR = { 0.07, 0.07, 0.08 } -- the empty part of the bar, a shade up from the border

local function FramePiece(sublevel)
  local piece = cast:CreateTexture(nil, "BACKGROUND", nil, sublevel)
  piece:Hide()
  return piece
end
local framePieces = {
  -- piece, extra width per side, extra height per side, alpha, drop
  { FramePiece(-8), 2, 2, 0.16, 1 },
  { FramePiece(-7), 1, 1, 0.28, 1 },
  { FramePiece(-6), 0, -1, 1, 0 },
  { FramePiece(-6), -1, 0, 1, 0 },
}

-- Draws the frame `thick` pixels round a bar `inner` pixels tall, or hides it for 0. `lead` is
-- how far it reaches past the bar's left end, to take in the icon.
local function PlaceFrame(thick, inner, lead)
  for _, part in ipairs(framePieces) do
    local piece = part[1]
    if thick > 0 then
      local wide, tall, alpha, drop = thick + part[2], thick + part[3], part[4], part[5]
      piece:ClearAllPoints()
      piece:SetPoint("TOPLEFT", bar, "TOPLEFT", -wide - lead, tall - drop)
      piece:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", wide, -tall - drop)
      if alpha < 1 then
        piece:SetColorTexture(0, 0, 0, alpha)
      else
        piece:SetColorTexture(FRAME_COLOR[1], FRAME_COLOR[2], FRAME_COLOR[3], 1)
      end
      if piece.SetVertexOffset then
        -- taller than the bar, so its lean is wider by the same share
        local cut = slantCut * (inner + 2 * tall) / inner
        pcall(piece.SetVertexOffset, piece, 1, slantLeft and cut or 0, 0)
        pcall(piece.SetVertexOffset, piece, 4, -cut, 0)
      end
      piece:Show()
    else
      piece:Hide()
    end
  end
end

-- No band: the background covers the whole bar again.
local function HideQueue()
  queueZone:Hide()
  bar.backing:ClearAllPoints()
  bar.backing:SetPoint("TOPLEFT", -edge, edge)
  bar.backing:SetPoint("BOTTOMRIGHT", edge, -edge)
  Shape(bar.backing, true)
end

local barWidth = 0

-- The queue window in seconds, or nil when the game doesn't say.
local function QueueWindow()
  local get = (C_CVar and C_CVar.GetCVar) or GetCVar
  if not get then return nil end
  local ok, value = pcall(get, "SpellQueueWindow")
  value = ok and not IsSecret(value) and tonumber(value) or nil
  if not value or value <= 0 then return nil end
  return value / 1000
end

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

-- Marks the queue window on a cast `total` seconds long.
local function ShowQueue(total, channel)
  local seconds = W.db.showQueue and QueueWindow()
  if not seconds or total <= 0 then
    HideQueue()
    return
  end
  local share = seconds / total
  if share > 1 then share = 1 end
  local width = math.max(1, barWidth * share)
  local backing = bar.backing
  queueZone:ClearAllPoints()
  backing:ClearAllPoints()
  -- both reach one pixel past the bar, as the background always has
  if channel then
    queueZone:SetPoint("TOPLEFT", bar, "TOPLEFT", -edge, edge)
    queueZone:SetPoint("BOTTOMRIGHT", bar, "BOTTOMLEFT", width, -edge)
    backing:SetPoint("TOPLEFT", bar, "TOPLEFT", width, edge)
    backing:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", edge, -edge)
  else
    queueZone:SetPoint("TOPLEFT", bar, "TOPRIGHT", -width, edge)
    queueZone:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", edge, -edge)
    backing:SetPoint("TOPLEFT", bar, "TOPLEFT", -edge, edge)
    backing:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -width, -edge)
  end
  -- whichever of the two is at the bar's left end
  Shape(queueZone, channel and true or false)
  Shape(backing, not channel)
  queueZone:SetColorTexture(QueueColor())
  queueZone:Show()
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
    ShowQueue(state.finish - state.start, state.channel)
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
    HideQueue()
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
  -- Lightning Bolt's name as the game has it, so it is in the client's language and font
  local ok, name = pcall(C_Spell and C_Spell.GetSpellName or GetSpellInfo, 403)
  nameText:SetText(ok and type(name) == "string" and name ~= "" and name or "Lightning Bolt")
  timeText:SetText(TimeString(1.2, 2))
  ShowQueue(2, false)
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
  HideQueue()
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

  local skin = W.Skin()
  W.SkinColor(COLOR_CAST, skin.cast)
  W.SkinColor(COLOR_CHANNEL, skin.channel)
  iconBacking:SetColorTexture(0, 0, 0, skin.backing)
  if state.active then SetColor(state.channel and COLOR_CHANNEL or COLOR_CAST) end

  -- pushed down by the swing bars when they sit above the cast bar
  local push = W.SwingStackHeight and W.SwingStackHeight() or 0
  cast:ClearAllPoints()
  cast:SetPoint("TOPLEFT", root, "TOPLEFT", 0, -push)
  cast:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", 0, -push)

  -- a skin with a frame: the bar shrinks inside the cast bar's space to make room for it, so
  -- nothing around the block moves. Too short a bar gets no frame.
  local thick = skin.frame or 0
  if height - 2 * thick < 8 then thick = 0 end
  local inner = height - 2 * thick
  edge = thick > 0 and 0 or 1

  -- a skin with slanted ends: how many pixels wide the lean is at this height
  slantCut, slantLeft = 0, skin.slantLeft and true or false
  if skin.slant and bar.backing.SetVertexOffset and bar.CreateMaskTexture then
    slantCut = math.floor(inner * skin.slant + 0.5)
  end

  icon:ClearAllPoints()
  bar:ClearAllPoints()
  local gap = skin.iconGap or 2 -- between the icon and the bar, outside a frame
  local lead = 0 -- the room the icon takes inside a frame
  if db.showIcon and thick > 0 then
    -- inside the frame with the bar, as tall as the fill
    lead = inner + 1
    icon:SetSize(inner, inner)
    icon:SetPoint("LEFT", cast, "LEFT", thick, 0)
    icon:Show()
    iconBacking:Hide()
    bar:SetPoint("TOPLEFT", cast, "TOPLEFT", thick + lead, -thick)
  elseif db.showIcon then
    icon:SetSize(height, height)
    icon:SetPoint("LEFT", cast, "LEFT", 0, 0)
    icon:Show()
    iconBacking:Show()
    bar:SetPoint("TOPLEFT", cast, "TOPLEFT", height + gap, 0)
  else
    icon:Hide()
    iconBacking:Hide()
    bar:SetPoint("TOPLEFT", cast, "TOPLEFT", thick, -thick)
  end
  bar:SetPoint("BOTTOMRIGHT", cast, "BOTTOMRIGHT", -thick, thick)
  PlaceFrame(thick, inner, lead)
  if thick > 0 then
    bar.backing:SetColorTexture(TRACK_COLOR[1], TRACK_COLOR[2], TRACK_COLOR[3], 1)
  end
  spark:SetAlpha(skin.spark == false and 0 or 1)
  MaskFill()
  -- the background and band take their shape from whichever band is showing
  if queueZone:IsShown() and state.active and state.timed then
    ShowQueue(state.finish - state.start, state.channel)
  else
    HideQueue()
  end

  spark:SetSize(16, height * 2.2)

  local fontSize = math.max(8, math.floor(height * 0.55 + 0.5))
  W.SetFont(nameText, fontSize)
  W.SetFont(timeText, fontSize)

  -- the time goes where asked; the name takes the other side
  nameText:ClearAllPoints()
  timeText:ClearAllPoints()
  barWidth = db.width - (db.showIcon and (thick > 0 and lead or height + gap) or 0) - 2 * thick
  if not db.showQueue then HideQueue() end
  queueZone:SetColorTexture(QueueColor())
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
