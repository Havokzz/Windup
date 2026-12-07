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
local HEAL_ALPHA = 0.5

local healClip = CreateFrame("Frame", nil, bar)
healClip:SetAllPoints(bar)
healClip:SetClipsChildren(true)
healClip:SetFrameLevel(bar:GetFrameLevel() + 1)

local healBar = CreateFrame("StatusBar", nil, healClip)
healBar:SetPoint("TOPLEFT", bar:GetStatusBarTexture(), "TOPRIGHT", 0, 0)
healBar:SetPoint("BOTTOMLEFT", bar:GetStatusBarTexture(), "BOTTOMRIGHT", 0, 0)
healBar:SetMinMaxValues(0, 1)
healBar:SetValue(0)
healBar:Hide()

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

local function UpdateHeals()
  if not W.db.healthHeals then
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
    healBar:Hide()
    return
  end
  healBar:SetMinMaxValues(0, UnitHealthMax("player"))
  healBar:SetValue(amount)
  healBar:Show()
end

local function ColorHeals()
  local r, g, b = Color()
  healBar:SetStatusBarColor(r, g, b, HEAL_ALPHA)
end

local function UpdateValue()
  bar:SetValue(UnitHealth("player"))
  if HasText() then UpdateText() end
  UpdateHeals()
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
  if bar:IsShown() then UpdateHeals() end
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
