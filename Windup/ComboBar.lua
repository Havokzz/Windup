local _, W = ...

-- Combo points: a row of pips on top of the block, for rogues and for druids in cat form.
--
-- On Forever the points belong to the target, as in the original game, so they're read with
-- GetComboPoints("player", "target"). The count may be a hidden value, so it's never compared
-- here: each pip is a tiny status bar covering one point (pip 3 runs from 2 to 3), and the count
-- is handed to all of them. A pip fills when the count reaches it.

local Num = W.Num

local root = W.root

local COMBO = (Enum and Enum.PowerType and Enum.PowerType.ComboPoints) or 4
local ENERGY = (Enum and Enum.PowerType and Enum.PowerType.Energy) or 3

local COLOR = { 1.0, 0.8, 0.1 }
local COLOR_LAST = { 0.95, 0.25, 0.15 } -- the final pip: time for a finisher
local GAP = 2
local MAX_PIPS = 8

local row = CreateFrame("Frame", nil, root)
row:Hide()

local pips = {}
local count = 5
local preview = false

local _, class = UnitClass("player")

function W.ComboHeight()
  local db = W.db
  if not db.showCombo or not W.UsesComboPoints() then return 0 end
  return db.comboHeight + 2
end

-- Whether this character can have combo points right now.
local function Uses()
  if class == "ROGUE" then return true end
  if class == "DRUID" then return Num(UnitPowerType("player")) == ENERGY end
  return false
end
W.UsesComboPoints = Uses

local function ReadMax()
  local most = Num(UnitPowerMax("player", COMBO))
  if not most or most < 1 then most = 5 end
  if most > MAX_PIPS then most = MAX_PIPS end
  return most
end

local function Arrange()
  local db = W.db
  count = ReadMax()
  local width = (db.width - GAP * (count - 1)) / count
  for i = 1, count do
    local pip = pips[i]
    if not pip then
      pip = W.NewBar(row)
      pips[i] = pip
    end
    pip:SetMinMaxValues(i - 1, i)
    pip:ClearAllPoints()
    pip:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", (i - 1) * (width + GAP), 0)
    pip:SetSize(width, db.comboHeight)
    local color = (i == count) and COLOR_LAST or COLOR
    pip:SetStatusBarColor(color[1], color[2], color[3])
    pip:Show()
  end
  for i = count + 1, #pips do pips[i]:Hide() end
end

local function Update()
  if not row:IsShown() then return end
  local points = 0
  if preview and not InCombatLockdown() then
    points = 3 -- a sample while the bars are unlocked
  else
    local ok, value
    if GetComboPoints then
      ok, value = pcall(GetComboPoints, "player", "target")
    else
      ok, value = pcall(UnitPower, "player", COMBO)
    end
    if ok and (W.IsSecret(value) or type(value) == "number") then points = value end
  end
  for i = 1, count do pips[i]:SetValue(points) end
end

-- Shows or hides the row. The block's other pieces move when it appears, so they're laid out again.
local function Refresh()
  local show = W.db.showCombo and Uses()
  if show ~= row:IsShown() then
    row:SetShown(show)
    W.Apply()
    return
  end
  if show then Update() end
end

local function OnPower(_, powerType)
  local kind = W.Str(powerType)
  if kind == nil or kind == "COMBO_POINTS" then Update() end
end

W.OnEvent("UNIT_POWER_FREQUENT", OnPower, true)
W.OnEvent("UNIT_POWER_UPDATE", OnPower, true)
W.OnEvent("UNIT_COMBO_POINTS", Update, true)
W.OnEvent("PLAYER_TARGET_CHANGED", Update)
W.OnEvent("PLAYER_REGEN_DISABLED", Update)
W.OnEvent("UNIT_MAXPOWER", function() if row:IsShown() then Arrange() Update() end end, true)
W.OnEvent("UNIT_DISPLAYPOWER", Refresh, true) -- a druid changing form
W.OnEvent("PLAYER_ENTERING_WORLD", Refresh)

W.AddLayout(function()
  local db = W.db
  row:SetShown(db.showCombo and Uses())
  if not row:IsShown() then return end
  local above = 2 + (W.ResourceHeight and W.ResourceHeight() or 0)
    + (W.HealthHeight and W.HealthHeight() or 0)
  row:ClearAllPoints()
  row:SetPoint("BOTTOMLEFT", root, "TOPLEFT", 0, above)
  row:SetPoint("BOTTOMRIGHT", root, "TOPRIGHT", 0, above)
  row:SetHeight(db.comboHeight)
  Arrange()
  Update()
end)

W.AddPreview(function(on)
  preview = on
  Update()
end)
