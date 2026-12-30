local _, W = ...

-- The optional health bar: your own health, above the resource bar (or straight on the cast bar
-- when the resource bar is off). On for a new install; it can be turned off in the options.
--
-- As with the resource bar, the current amount may be a hidden value on Forever, so it goes
-- straight from UnitHealth into SetValue and SetFormattedText and is never read or compared
-- here. The percentage comes from the game too (UnitHealthPercent).

local root = W.root

local MIN_TEXT_HEIGHT = 11 -- the bar is at least this tall while it carries text
-- The bar's colours, by the healthColor setting. GREEN is the default: deep enough that white
-- text on it stays readable. CLASS is looked up from the player's class.
local COLORS = {
  GREEN = { 0.13, 0.58, 0.2 },
  BRIGHT = { 0.25, 0.8, 0.3 },
  BLIZZARD = { 0, 1, 0 }, -- what the game puts on its own health bars
  DARK = { 0.08, 0.4, 0.14 },
  RED = { 0.72, 0.14, 0.14 },
}

-- The colour for a healthColor choice (the one in use when none is given).
local function Color(choice)
  choice = choice or W.db.healthColor
  if choice == "CLASS" then
    local _, class = UnitClass("player")
    local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if color then return color.r, color.g, color.b end
  end
  local color = COLORS[choice] or COLORS.GREEN
  return color[1], color[2], color[3]
end
W.HealthColor = Color -- the options show a sample of each choice

local bar = W.NewBar(root)
bar:Hide()

-- Incoming heals: a fainter stretch of the bar's colour running on from the end of the health
-- fill, as the game's own frames show it. It is a second status bar the width of the health bar,
-- starting where the fill ends, with the maximum as its range and the incoming amount as its
-- value, so the game sizes it and the hidden amounts are never read. A frame that clips its
-- children stops it at the bar's end, should more be coming than health is missing.
-- Incoming heals are green, as on the game's own frames, whatever colour the health is: a bright
-- green, or a pale one on a green health bar so the two can be told apart.
local HEAL_COLOR = { 0.3, 1.0, 0.4, 0.75 }
local HEAL_COLOR_ON_GREEN = { 0.75, 1.0, 0.75, 0.75 }

local healClip = CreateFrame("Frame", nil, bar)
healClip:SetAllPoints(bar)
healClip:SetClipsChildren(true)
healClip:SetFrameLevel(bar:GetFrameLevel() + 1)

-- A status bar has no fill texture until one is set, and anchoring to that missing texture puts
-- whatever is anchored somewhere else entirely, so each bar gets one before anything uses it.
local healBar = CreateFrame("StatusBar", nil, healClip)
healBar:SetStatusBarTexture(W.TEXTURE)
healBar:SetPoint("TOPLEFT", bar:GetStatusBarTexture(), "TOPRIGHT", 0, 0)
healBar:SetPoint("BOTTOMLEFT", bar:GetStatusBarTexture(), "BOTTOMRIGHT", 0, 0)
healBar:SetMinMaxValues(0, 1)
healBar:SetValue(0)
healBar:Hide()

-- Shields (damage absorbs, such as Power Word: Shield): a striped white stretch after your health
-- and any incoming heals, as the game's own frames draw them. Like the heals it is a status bar
-- sized by the game from the hidden amount, inside the same clipping frame.
--
-- A shield too big for the health you're missing would be cut off there, which at full health is
-- all of it. So when the game says it doesn't fit, the whole shield is drawn instead over the
-- health, from the bar's right end leftwards, at its true size against your maximum health, with
-- a glow on the right edge to mark it. Which of the two shows is the game's own yes or no, which
-- may be hidden, so it is handed to SetAlphaFromBoolean, never tested here.
local SHIELD = {
  fill = { 1, 1, 1, 0.3 },                                            -- tint over the skin's bar texture
  stripes = "Interface\\RaidFrame\\Shield-Overlay",          -- the game's own shield stripes
  stripeAlpha = 0.8,
  -- the "more shield than shows" mark: a thin solid line, so a small shield's stripes beside it
  -- can still be seen (the game's own soft glow was 8 px and covered them)
  glow = "Interface\\Buttons\\WHITE8X8",
  glowColor = { 1, 1, 1, 0.9 },
  glowWidth = 2,
  -- the whole shield drawn over the health: stronger than the stretch after it, since it sits on
  -- a bright fill, with a line where it starts so its size reads at a glance
  overFill = { 1, 1, 1, 0.45 },
  overStripeAlpha = 1,
  edgeWidth = 2,
}

local shieldBar = CreateFrame("StatusBar", nil, healClip)
shieldBar:SetStatusBarTexture(W.TEXTURE)
-- after the incoming heals (or the health, while no heals are coming: their bar is then empty)
shieldBar:SetPoint("TOPLEFT", healBar:GetStatusBarTexture(), "TOPRIGHT", 0, 0)
shieldBar:SetPoint("BOTTOMLEFT", healBar:GetStatusBarTexture(), "BOTTOMRIGHT", 0, 0)
shieldBar:SetMinMaxValues(0, 1)
shieldBar:SetValue(0)
shieldBar:Hide()

local stripes = shieldBar:CreateTexture(nil, "ARTWORK", nil, 2)
stripes:SetAllPoints(shieldBar:GetStatusBarTexture())
stripes:SetTexture(SHIELD.stripes, "REPEAT", "REPEAT")
stripes:SetHorizTile(true)
stripes:SetVertTile(true)
stripes:SetAlpha(SHIELD.stripeAlpha)

-- The whole shield, over the health from the right end, for a shield that doesn't fit.
local overBar = CreateFrame("StatusBar", nil, bar)
overBar:SetStatusBarTexture(W.TEXTURE)
overBar:SetAllPoints(bar)
overBar:SetReverseFill(true)
overBar:SetFrameLevel(bar:GetFrameLevel() + 1)
overBar:SetMinMaxValues(0, 1)
overBar:SetValue(0)
overBar:Hide()

local overStripes = overBar:CreateTexture(nil, "ARTWORK", nil, 2)
overStripes:SetAllPoints(overBar:GetStatusBarTexture())
overStripes:SetTexture(SHIELD.stripes, "REPEAT", "REPEAT")
overStripes:SetHorizTile(true)
overStripes:SetVertTile(true)
overStripes:SetAlpha(SHIELD.overStripeAlpha)

-- The line at the shield's left end. A 0 to 1 bar that any amount fills, so with no shield there
-- is no line, even when the game says "doesn't fit".
local overEdge = CreateFrame("StatusBar", nil, overBar)
overEdge:SetStatusBarTexture(SHIELD.glow)
overEdge:SetStatusBarColor(SHIELD.glowColor[1], SHIELD.glowColor[2], SHIELD.glowColor[3], SHIELD.glowColor[4])
overEdge:SetPoint("TOPLEFT", overBar:GetStatusBarTexture(), "TOPLEFT", 0, 0)
overEdge:SetPoint("BOTTOMLEFT", overBar:GetStatusBarTexture(), "BOTTOMLEFT", 0, 0)
overEdge:SetWidth(SHIELD.edgeWidth)
overEdge:SetMinMaxValues(0, 1)
overEdge:SetValue(0)

-- The glow: shown only when there is a shield (a 0 to 1 bar that any amount fills) and it doesn't
-- fit (the game's own yes or no, which may be hidden, so it sets the alpha itself).
local glowHolder = CreateFrame("Frame", nil, bar)
glowHolder:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, 0)
glowHolder:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 0)
glowHolder:SetWidth(SHIELD.glowWidth)
glowHolder:SetFrameLevel(bar:GetFrameLevel() + 1)
glowHolder:Hide()
local glowSwitch = CreateFrame("StatusBar", nil, glowHolder)
glowSwitch:SetAllPoints(glowHolder)
glowSwitch:SetStatusBarTexture(SHIELD.glow)
glowSwitch:SetStatusBarColor(SHIELD.glowColor[1], SHIELD.glowColor[2], SHIELD.glowColor[3], SHIELD.glowColor[4])
glowSwitch:SetMinMaxValues(0, 1)
glowSwitch:SetValue(0)

-- the text sits on its own layer, above the incoming heals
local textFrame = CreateFrame("Frame", nil, bar)
textFrame:SetAllPoints(bar)
textFrame:SetFrameLevel(bar:GetFrameLevel() + 2)

local amountText = textFrame:CreateFontString(nil, "OVERLAY")
local percentText = textFrame:CreateFontString(nil, "OVERLAY")
amountText:SetWordWrap(false)
percentText:SetWordWrap(false)
amountText:SetPoint("CENTER", bar, "CENTER", 0, 0)
percentText:SetPoint("RIGHT", bar, "RIGHT", -3, 0)

local preview = false

local function HasText()
  local db = W.db
  return db.healthCurrent or db.healthPercent
end

-- How tall the bar is drawn.
local function Height()
  local height = W.db.healthHeight
  if HasText() and height < MIN_TEXT_HEIGHT then height = MIN_TEXT_HEIGHT end
  return height
end

-- How much room the bar takes in the stack above the cast bar (0 when off).
function W.HealthHeight()
  if not W.db.showHealth then return 0 end
  return Height() + 2
end

-- Formats values into a font string. Hidden values can refuse a number format on some builds, so
-- a plain "%s" version is the second try. False when neither worked.
local function Format(text, numberFormat, stringFormat, ...)
  if pcall(text.SetFormattedText, text, numberFormat, ...) then return true end
  return (pcall(text.SetFormattedText, text, stringFormat, ...))
end

local function UpdateText()
  local db = W.db
  local ok = false
  if db.healthCurrent then
    ok = Format(amountText, "%.0f / %.0f", "%s / %s", UnitHealth("player"), UnitHealthMax("player"))
  end
  amountText:SetShown(ok)

  ok = false
  if db.healthPercent and UnitHealthPercent and CurveConstants and CurveConstants.ScaleTo100 then
    local okPercent, percent = pcall(UnitHealthPercent, "player", false, CurveConstants.ScaleTo100)
    if okPercent then ok = Format(percentText, "%.0f%%", "%s%%", percent) end
  end
  percentText:SetShown(ok)
end

-- What is coming in. On Forever the game fills a heal-prediction calculator with hidden values,
-- capped at the health you're missing; older clients give a plain number. Nil when it can't say.
local calc
local function Incoming()
  if calc == nil then
    calc = CreateUnitHealPredictionCalculator and CreateUnitHealPredictionCalculator() or false
    if calc and Enum and Enum.UnitIncomingHealClampMode then
      pcall(calc.SetIncomingHealClampMode, calc, Enum.UnitIncomingHealClampMode.MissingHealth)
    end
  end
  if calc and UnitGetDetailedHealPrediction then
    pcall(calc.ResetPredictedValues, calc)
    if pcall(UnitGetDetailedHealPrediction, "player", "player", calc) then
      local ok, amount = pcall(calc.GetIncomingHeals, calc)
      if ok then return amount end
    end
  end
  if UnitGetIncomingHeals then
    local ok, amount = pcall(UnitGetIncomingHeals, "player")
    if ok then return amount end
  end
  return nil
end

-- The shield on you, and whether it is bigger than the health you're missing. Either may be
-- hidden. On older clients only the amount is known.
local shieldCalc
local function Shields()
  if shieldCalc == nil then
    shieldCalc = CreateUnitHealPredictionCalculator and CreateUnitHealPredictionCalculator() or false
    if shieldCalc and Enum and Enum.UnitDamageAbsorbClampMode then
      pcall(shieldCalc.SetDamageAbsorbClampMode, shieldCalc, Enum.UnitDamageAbsorbClampMode.MissingHealth)
    end
  end
  if shieldCalc and UnitGetDetailedHealPrediction then
    pcall(shieldCalc.ResetPredictedValues, shieldCalc)
    if pcall(UnitGetDetailedHealPrediction, "player", "player", shieldCalc) then
      local okTotal, total = pcall(shieldCalc.GetTotalDamageAbsorbs, shieldCalc)
      local okFit, _, clamped = pcall(shieldCalc.GetDamageAbsorbs, shieldCalc)
      -- "clamped" may be a hidden yes or no: even "x and y or z" tests it, which is an error, so
      -- it is only ever passed on
      if not okFit then clamped = nil end
      if okTotal then return total, clamped end
    end
  end
  if UnitGetTotalAbsorbs then
    local ok, total = pcall(UnitGetTotalAbsorbs, "player")
    if ok then return total, nil end
  end
  return nil, nil
end

local function HideShields()
  shieldBar:SetValue(0)
  shieldBar:Hide()
  overBar:Hide()
  glowHolder:Hide()
end

-- Shows the shield after the health when it fits ("clamped" false), or the whole of it over the
-- health with the glow when it doesn't. A hidden yes or no can't be tested here, only handed on.
local function ShowFit(clamped)
  if W.IsSecret(clamped) then
    local ok = glowHolder.SetAlphaFromBoolean
      and pcall(glowHolder.SetAlphaFromBoolean, glowHolder, clamped, 1, 0)
      and pcall(overBar.SetAlphaFromBoolean, overBar, clamped, 1, 0)
      and pcall(shieldBar.SetAlphaFromBoolean, shieldBar, clamped, 0, 1)
    if not ok then
      -- can't tell: the stretch after the health only, as on clients without the yes or no
      shieldBar:SetAlpha(1)
      overBar:Hide()
      glowHolder:Hide()
      return
    end
  elseif clamped == nil then
    shieldBar:SetAlpha(1)
    overBar:Hide()
    glowHolder:Hide()
    return
  else
    glowHolder:SetAlpha(clamped and 1 or 0)
    overBar:SetAlpha(clamped and 1 or 0)
    shieldBar:SetAlpha(clamped and 0 or 1)
  end
  overBar:Show()
  glowHolder:Show()
end

local function UpdateShields()
  if not W.db.healthShields then
    HideShields()
    return
  end
  if preview then
    shieldBar:SetMinMaxValues(0, 1)
    shieldBar:SetValue(0.06)
    shieldBar:SetAlpha(1)
    shieldBar:Show()
    overBar:Hide()
    glowHolder:Hide()
    return
  end
  local total, clamped = Shields()
  if not W.IsSecret(total) and total == nil then
    HideShields()
    return
  end
  local most = UnitHealthMax("player")
  shieldBar:SetMinMaxValues(0, most)
  shieldBar:SetValue(total)
  shieldBar:Show()
  overBar:SetMinMaxValues(0, most)
  overBar:SetValue(total)
  overEdge:SetValue(total)
  glowSwitch:SetValue(total)
  ShowFit(clamped)
end

local function UpdateHeals()
  if not W.db.healthHeals then
    healBar:SetValue(0)
    healBar:Hide()
    return
  end
  if preview then
    healBar:SetMinMaxValues(0, 1)
    healBar:SetValue(0.08)
    healBar:Show()
    return
  end
  local amount = Incoming()
  -- a hidden value can't be compared with nil, so only a readable nil counts as nothing coming
  if not W.IsSecret(amount) and amount == nil then
    healBar:SetValue(0)
    healBar:Hide()
    return
  end
  healBar:SetMinMaxValues(0, UnitHealthMax("player"))
  healBar:SetValue(amount)
  healBar:Show()
end

local function ColorHeals()
  local r, g, b = Color()
  local heal = (g > r + 0.2 and g > b + 0.2) and HEAL_COLOR_ON_GREEN or HEAL_COLOR
  healBar:SetStatusBarColor(heal[1], heal[2], heal[3], heal[4])
  local fill = SHIELD.fill
  shieldBar:SetStatusBarColor(fill[1], fill[2], fill[3], fill[4])
  local over = SHIELD.overFill
  overBar:SetStatusBarColor(over[1], over[2], over[3], over[4])
end

local function UpdateValue()
  bar:SetValue(UnitHealth("player"))
  if HasText() then UpdateText() end
  UpdateHeals()
  UpdateShields()
end

local function ShowSample()
  local db = W.db
  bar:SetMinMaxValues(0, 1)
  bar:SetValue(0.9)
  amountText:SetText("540 / 600")
  amountText:SetShown(db.healthCurrent)
  percentText:SetText("90%")
  percentText:SetShown(db.healthPercent)
end

local function UpdateAll()
  if not bar:IsShown() then return end
  bar:SetStatusBarColor(Color())
  ColorHeals()
  if preview then
    ShowSample()
    UpdateHeals()
    UpdateShields()
    return
  end
  bar:SetMinMaxValues(0, UnitHealthMax("player"))
  UpdateValue()
  if not HasText() then
    amountText:Hide()
    percentText:Hide()
  end
end

local function OnHealth()
  if bar:IsShown() and not preview then UpdateValue() end
end

W.OnEvent("UNIT_HEALTH", OnHealth, true)
W.OnEvent("UNIT_HEAL_PREDICTION", function()
  if bar:IsShown() then UpdateHeals() UpdateShields() end
end, true)
W.OnEvent("UNIT_ABSORB_AMOUNT_CHANGED", function()
  if bar:IsShown() then UpdateShields() end
end, true)
W.OnEvent("UNIT_MAXHEALTH", UpdateAll, true)
W.OnEvent("PLAYER_ENTERING_WORLD", UpdateAll)

W.AddLayout(function()
  local db = W.db
  local height = Height()
  -- on top of the resource bar, which sits on the cast bar
  local above = 2 + (W.ResourceHeight and W.ResourceHeight() or 0)
  bar:ClearAllPoints()
  bar:SetPoint("BOTTOMLEFT", root, "TOPLEFT", 0, above)
  bar:SetPoint("BOTTOMRIGHT", root, "TOPRIGHT", 0, above)
  bar:SetHeight(height)
  healBar:SetWidth(db.width)
  healBar:SetStatusBarTexture(W.SkinTexture())
  shieldBar:SetWidth(db.width)
  shieldBar:SetStatusBarTexture(W.SkinTexture())
  overBar:SetStatusBarTexture(W.SkinTexture())
  -- the text is sized to sit inside the bar
  local fontSize = math.max(7, math.min(14, height - 2))
  W.SetFont(amountText, fontSize, true)
  W.SetFont(percentText, fontSize, true)
  bar:SetShown(db.showHealth)
  UpdateAll()
end)

W.AddPreview(function(on)
  preview = on
  UpdateAll()
end)
