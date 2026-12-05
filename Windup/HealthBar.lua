local _, W = ...

-- The optional health bar: your own health, above the resource bar (or straight on the cast bar
-- when the resource bar is off). Off unless turned on in the options.
--
-- As with the resource bar, the current amount may be a hidden value on Forever, so it goes
-- straight from UnitHealth into SetValue and SetFormattedText and is never read or compared
-- here. The percentage comes from the game too (UnitHealthPercent).

local root = W.root

local MIN_TEXT_HEIGHT = 11 -- the bar is at least this tall while it carries text
local COLOR = { 0.25, 0.8, 0.3 }

local bar = W.NewBar(root)
bar:Hide()

local amountText = bar:CreateFontString(nil, "OVERLAY")
local percentText = bar:CreateFontString(nil, "OVERLAY")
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

local function UpdateValue()
  bar:SetValue(UnitHealth("player"))
  if HasText() then UpdateText() end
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
  bar:SetStatusBarColor(COLOR[1], COLOR[2], COLOR[3])
  if preview then
    ShowSample()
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
  -- the text is sized to sit inside the bar
  local fontSize = math.max(7, math.min(14, height - 2))
  W.SetFont(amountText, fontSize)
  W.SetFont(percentText, fontSize)
  bar:SetShown(db.showHealth)
  UpdateAll()
end)

W.AddPreview(function(on)
  preview = on
  UpdateAll()
end)
