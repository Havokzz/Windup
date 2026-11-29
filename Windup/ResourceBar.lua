local _, W = ...

-- The optional resource bar above the cast bar: mana, rage or energy, whichever the class (or the
-- druid's current form) uses. It can show the current amount, the maximum and a percentage.
--
-- On Forever the current amount is a hidden value even out of combat (probed on build 71139).
-- A status bar can draw it and a font string can print it, so it goes straight from UnitPower
-- into SetValue and SetFormattedText and is never read, compared or done maths on here. The
-- percentage comes from the game too (UnitPowerPercent), for the same reason.

local root = W.root

local MIN_TEXT_HEIGHT = 11 -- the bar is at least this tall while it carries text

local bar = W.NewBar(root)
bar:Hide()

local amountText = bar:CreateFontString(nil, "OVERLAY")
local percentText = bar:CreateFontString(nil, "OVERLAY")
amountText:SetWordWrap(false)
percentText:SetWordWrap(false)
amountText:SetPoint("CENTER", bar, "CENTER", 0, 0)
percentText:SetPoint("RIGHT", bar, "RIGHT", -3, 0)

local FALLBACK = { r = 0.3, g = 0.5, b = 1.0 }
local MANA_COLOR = { r = 0.2, g = 0.45, b = 1.0 }

local function HasText()
  local db = W.db
  return db.resourceCurrent or db.resourceMax or db.resourcePercent
end

-- How tall the bar is drawn, and so how much room it takes above the cast bar (0 when off).
local function Height()
  local db = W.db
  local height = db.resourceHeight
  if HasText() and height < MIN_TEXT_HEIGHT then height = MIN_TEXT_HEIGHT end
  return height
end

function W.ResourceHeight()
  if not W.db.showResource then return 0 end
  return Height() + 2
end

-- Formats values into a font string. Hidden values can refuse a number format on some builds, so
-- a plain "%s" version is the second try. False when neither worked.
local function Format(text, numberFormat, stringFormat, ...)
  if pcall(text.SetFormattedText, text, numberFormat, ...) then return true end
  return (pcall(text.SetFormattedText, text, stringFormat, ...))
end

local function UpdateColor()
  local _, token = UnitPowerType("player")
  token = W.Str(token)
  -- the game's mana blue is a dark, pure blue; ours is a little lighter so it reads better
  local color = (token == "MANA" and MANA_COLOR) or (token and PowerBarColor and PowerBarColor[token]) or FALLBACK
  bar:SetStatusBarColor(color.r or FALLBACK.r, color.g or FALLBACK.g, color.b or FALLBACK.b)
end

local function UpdateMax()
  bar:SetMinMaxValues(0, UnitPowerMax("player"))
end

local function UpdateText()
  local db = W.db
  local ok = false
  if db.resourceCurrent and db.resourceMax then
    ok = Format(amountText, "%.0f / %.0f", "%s / %s", UnitPower("player"), UnitPowerMax("player"))
  elseif db.resourceCurrent then
    ok = Format(amountText, "%.0f", "%s", UnitPower("player"))
  elseif db.resourceMax then
    ok = Format(amountText, "%.0f", "%s", UnitPowerMax("player"))
  end
  amountText:SetShown(ok)

  ok = false
  if db.resourcePercent and UnitPowerPercent and CurveConstants and CurveConstants.ScaleTo100 then
    local kind = UnitPowerType("player")
    local okPercent, percent = pcall(UnitPowerPercent, "player", kind, false, CurveConstants.ScaleTo100)
    if okPercent then ok = Format(percentText, "%.0f%%", "%s%%", percent) end
  end
  percentText:SetShown(ok)
end

local function UpdateValue()
  bar:SetValue(UnitPower("player"))
  if HasText() then UpdateText() end
end

local preview = false

local function ShowSample()
  local db = W.db
  UpdateColor()
  bar:SetMinMaxValues(0, 1)
  bar:SetValue(0.75)
  if db.resourceCurrent and db.resourceMax then
    amountText:SetText("120 / 160")
  elseif db.resourceCurrent then
    amountText:SetText("120")
  elseif db.resourceMax then
    amountText:SetText("160")
  end
  amountText:SetShown(db.resourceCurrent or db.resourceMax)
  percentText:SetText("75%")
  percentText:SetShown(db.resourcePercent)
end

local function UpdateAll()
  if not bar:IsShown() then return end
  if preview then
    ShowSample()
    return
  end
  UpdateColor()
  UpdateMax()
  UpdateValue()
  if not HasText() then
    amountText:Hide()
    percentText:Hide()
  end
end

local function OnPower()
  if bar:IsShown() and not preview then UpdateValue() end
end

W.OnEvent("UNIT_POWER_FREQUENT", OnPower, true)
W.OnEvent("UNIT_POWER_UPDATE", OnPower, true)
W.OnEvent("UNIT_MAXPOWER", UpdateAll, true)
W.OnEvent("UNIT_DISPLAYPOWER", UpdateAll, true)
W.OnEvent("PLAYER_ENTERING_WORLD", UpdateAll)

W.AddLayout(function()
  local db = W.db
  local height = Height()
  bar:ClearAllPoints()
  bar:SetPoint("BOTTOMLEFT", root, "TOPLEFT", 0, 2)
  bar:SetPoint("BOTTOMRIGHT", root, "TOPRIGHT", 0, 2)
  bar:SetHeight(height)
  -- the text is sized to sit inside the bar
  local fontSize = math.max(7, math.min(14, height - 2))
  amountText:SetFont(STANDARD_TEXT_FONT, fontSize, "OUTLINE")
  percentText:SetFont(STANDARD_TEXT_FONT, fontSize, "OUTLINE")
  bar:SetShown(db.showResource)
  UpdateAll()
end)

W.AddPreview(function(on)
  preview = on
  UpdateAll()
end)
