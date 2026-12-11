local _, W = ...

-- The root frame: the cast bar's rectangle. The swing bars hang below it and the resource bar
-- sits above it, so its position is the position of the whole block. With the swing bars set to
-- sit above the cast bar, they take the top of this rectangle and the cast bar is pushed down.

local root = CreateFrame("Frame", "WindupFrame", UIParent)
root:SetFrameStrata("MEDIUM")
root:SetMovable(true)
root:SetClampedToScreen(true)
W.root = root

-- A flat dark button with a thin edge and centred text: gold under the mouse, greyed out while
-- disabled. Used on the unlock notice and the options page.
function W.FlatButton(parent, width)
  local button = CreateFrame("Button", nil, parent)
  button:SetSize(width, 22)
  local edge = button:CreateTexture(nil, "BACKGROUND")
  edge:SetAllPoints()
  local backing = button:CreateTexture(nil, "BORDER")
  backing:SetColorTexture(0.06, 0.06, 0.06, 1)
  backing:SetPoint("TOPLEFT", 1, -1)
  backing:SetPoint("BOTTOMRIGHT", -1, 1)
  local label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  label:SetPoint("CENTER", 0, 0)
  label:SetWordWrap(false)
  function button:SetText(text) label:SetText(text) end

  -- Whether the mouse is on the button, kept from the enter and leave events themselves. (Asking
  -- the button as the mouse arrives can still answer "no" at its very edge, and then the
  -- highlight only came on later.)
  local hovered = false
  local function Look()
    if not button:IsEnabled() then
      edge:SetColorTexture(0.25, 0.25, 0.25, 1)
      label:SetTextColor(0.5, 0.5, 0.5)
    elseif hovered then
      edge:SetColorTexture(1, 0.82, 0, 0.8)
      label:SetTextColor(1, 0.82, 0)
    else
      edge:SetColorTexture(0.4, 0.4, 0.4, 1)
      label:SetTextColor(1, 1, 1)
    end
  end
  button:SetScript("OnEnter", function() hovered = true Look() end)
  button:SetScript("OnLeave", function() hovered = false Look() end)
  button:SetScript("OnHide", function() hovered = false end)
  button:SetScript("OnEnable", Look)
  button:SetScript("OnDisable", Look)
  button:SetScript("OnShow", Look)
  -- the text dips while the button is held down
  button:SetScript("OnMouseDown", function()
    if button:IsEnabled() then label:SetPoint("CENTER", 1, -1) end
  end)
  button:SetScript("OnMouseUp", function() label:SetPoint("CENTER", 0, 0) end)
  Look()
  return button
end

-- Shown only while unlocked: a notice above the block with a Lock button and a shortcut to the
-- options, and an outline around the cast bar so it reads as "being edited".
local notice = CreateFrame("Frame", nil, root)
notice:SetSize(250, 46)
notice:Hide()

local noticeBacking = notice:CreateTexture(nil, "BACKGROUND")
noticeBacking:SetAllPoints()
noticeBacking:SetColorTexture(0, 0, 0, 0.75)

local hint = notice:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
hint:SetPoint("TOP", 0, -5)
hint:SetWordWrap(false)

local lock = W.FlatButton(notice, 90)
lock:SetSize(90, 20)
lock:SetPoint("BOTTOMRIGHT", notice, "BOTTOM", -3, 4)
lock:SetScript("OnClick", function()
  W.Set("locked", true)
  W.Print("locked. /windup unlock to move the bars again.")
end)

local options = W.FlatButton(notice, 90)
options:SetSize(90, 20)
options:SetPoint("BOTTOMLEFT", notice, "BOTTOM", 3, 4)
options:SetScript("OnClick", function() W.OpenOptions() end)

local outline = {}
for i = 1, 4 do
  outline[i] = root:CreateTexture(nil, "OVERLAY")
  outline[i]:SetColorTexture(1, 0.82, 0, 0.9)
  outline[i]:Hide()
end
outline[1]:SetHeight(1) outline[2]:SetHeight(1) -- top, bottom
outline[3]:SetWidth(1)  outline[4]:SetWidth(1)  -- left, right (placed in the layout below)

-- Moving starts on the press itself. (A registered drag only starts after the mouse has travelled
-- a few pixels, which felt laggy.) The notice drags the block too, so there's a big target.
local moving = false

local function StartMove(_, button)
  if button ~= "LeftButton" or W.db.locked or moving then return end
  moving = true
  root:StartMoving()
end

local function StopMove()
  if not moving then return end
  moving = false
  root:StopMovingOrSizing()
  local point, _, relativePoint, x, y = root:GetPoint(1)
  W.db.point = { point, relativePoint, x, y }
end

root:SetScript("OnMouseDown", StartMove)
root:SetScript("OnMouseUp", StopMove)
root:SetScript("OnHide", StopMove)
notice:EnableMouse(true)
notice:SetScript("OnMouseDown", StartMove)
notice:SetScript("OnMouseUp", StopMove)

W.AddLayout(function()
  local db = W.db
  -- set here, once the language is known
  hint:SetText(W.T("|cffffd100Windup is unlocked.|r Drag to move, then lock it."))
  lock:SetText(W.T("Lock"))
  options:SetText(W.T("Options"))
  root:SetSize(db.width, db.castHeight)
  root:ClearAllPoints()
  local point = db.point
  root:SetPoint(point[1], UIParent, point[2], point[3], point[4])
  root:EnableMouse(not db.locked)
  -- the clickable area also covers the bars stacked above (resource bar, combo points) and
  -- whatever is below: the swing bars, or the cast bar when the swing bars have pushed it down
  local push = W.SwingStackHeight and W.SwingStackHeight() or 0
  local stacked = (W.ResourceHeight and W.ResourceHeight() or 0) + (W.ComboHeight and W.ComboHeight() or 0)
    + (W.HealthHeight and W.HealthHeight() or 0)
  local top = stacked + 4
  local bottom = push + 4
  if push == 0 then bottom = (db.swingHeight + 2) * (db.offHandBar and 2 or 1) + 4 end
  root:SetHitRectInsets(-4, -4, -top, -bottom)
  -- the outline follows the cast bar
  for i = 1, 4 do outline[i]:ClearAllPoints() end
  outline[1]:SetPoint("TOPLEFT", -2, 2 - push)     outline[1]:SetPoint("TOPRIGHT", 2, 2 - push)
  outline[2]:SetPoint("BOTTOMLEFT", -2, -2 - push) outline[2]:SetPoint("BOTTOMRIGHT", 2, -2 - push)
  outline[3]:SetPoint("TOPLEFT", -2, 2 - push)     outline[3]:SetPoint("BOTTOMLEFT", -2, -2 - push)
  outline[4]:SetPoint("TOPRIGHT", 2, 2 - push)     outline[4]:SetPoint("BOTTOMRIGHT", 2, -2 - push)
  notice:ClearAllPoints()
  local above = 6 + stacked
  notice:SetPoint("BOTTOM", root, "TOP", 0, above)
  notice:SetShown(not db.locked)
  for i = 1, 4 do outline[i]:SetShown(not db.locked) end
end)

-- A status bar with a dark backing one pixel larger than itself, used by every bar here.
local bars = {} -- every bar made here, so a change of skin reaches them all

function W.NewBar(parent)
  local skin = W.Skin()
  local bar = CreateFrame("StatusBar", nil, parent)
  bar:SetStatusBarTexture(W.SkinTexture())
  bar:SetMinMaxValues(0, 1)
  bar:SetValue(0)
  local backing = bar:CreateTexture(nil, "BACKGROUND")
  backing:SetColorTexture(0, 0, 0, skin.backing)
  backing:SetPoint("TOPLEFT", -1, 1)
  backing:SetPoint("BOTTOMRIGHT", 1, -1)
  bar.backing = backing
  -- colouring a bar also shades it, for skins with gradient fills
  local setColor = bar.SetStatusBarColor
  function bar:SetStatusBarColor(r, g, b, a)
    self.fillColor = { r, g, b, a }
    setColor(self, r, g, b, a)
    W.Shade(self, r, g, b, a)
  end
  bars[#bars + 1] = bar
  return bar
end

-- The skin's texture and background, on every bar. Runs before the bars' own layouts, which put
-- the skin's colours on.
W.AddLayout(function()
  local skin = W.Skin()
  local texture = W.SkinTexture()
  for i = 1, #bars do
    local bar = bars[i]
    bar:SetStatusBarTexture(texture)
    -- put the colour back: a new texture can come back white, and the shading depends on the skin
    local color = bar.fillColor
    if color then bar:SetStatusBarColor(color[1], color[2], color[3], color[4]) end
    bar.backing:SetColorTexture(0, 0, 0, skin.backing)
  end
end)
