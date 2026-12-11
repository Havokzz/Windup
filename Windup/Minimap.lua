local _, W = ...

-- The minimap button: left-click opens the options, right-click locks or unlocks the bars, and
-- dragging slides it around the minimap's edge. Built by hand, so no libraries are needed.

local ICON = "Interface\\AddOns\\Windup\\Media\\logo" -- drawn by tools/make_logo.py

local button = CreateFrame("Button", "WindupMinimapButton", Minimap)
button:SetSize(31, 31)
button:SetFrameStrata("MEDIUM")
button:SetFrameLevel(8)
button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
button:RegisterForDrag("LeftButton")
button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
button:Hide()

local background = button:CreateTexture(nil, "BACKGROUND")
background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
background:SetSize(20, 20)
background:SetPoint("TOPLEFT", 7, -5)

local icon = button:CreateTexture(nil, "ARTWORK")
icon:SetTexture(ICON)
-- just the crossed sword and staff: the button's own border is the ring
-- (the border art's opening sits a little right of and below the button's own centre)
icon:SetSize(18, 18)
icon:SetPoint("CENTER", button, "TOPLEFT", 16.5, -15.5)

local border = button:CreateTexture(nil, "OVERLAY")
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
border:SetSize(53, 53)
border:SetPoint("TOPLEFT")

-- Puts the button on the minimap's edge at the saved angle (degrees, 0 = east, 90 = north).
local function Place()
  local angle = math.rad(W.db.minimapAngle or 215)
  local radius = Minimap:GetWidth() / 2 + 5
  button:ClearAllPoints()
  button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function FollowCursor()
  local centerX, centerY = Minimap:GetCenter()
  local x, y = GetCursorPosition()
  local scale = Minimap:GetEffectiveScale()
  W.db.minimapAngle = math.deg(math.atan2(y / scale - centerY, x / scale - centerX))
  Place()
end

local function ShowTooltip()
  GameTooltip:SetOwner(button, "ANCHOR_LEFT")
  GameTooltip:AddLine("Windup")
  GameTooltip:AddLine(W.T("Left-click: options"), 1, 1, 1)
  GameTooltip:AddLine(W.T(W.db.locked and "Right-click: unlock the bars" or "Right-click: lock the bars"), 1, 1, 1)
  GameTooltip:AddLine(W.T("Drag: move this button"), 1, 1, 1)
  GameTooltip:Show()
end

button:SetScript("OnDragStart", function(self)
  GameTooltip:Hide()
  self:SetScript("OnUpdate", FollowCursor)
end)
button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)

button:SetScript("OnClick", function(self, mouseButton)
  if mouseButton == "RightButton" then
    W.Set("locked", not W.db.locked)
    W.Print(W.db.locked and "locked." or "unlocked: drag the bars into place, then lock them.")
    if GameTooltip:IsOwned(self) then ShowTooltip() end
  else
    W.OpenOptions()
  end
end)

button:SetScript("OnEnter", ShowTooltip)
button:SetScript("OnLeave", function() GameTooltip:Hide() end)

W.AddLayout(function()
  button:SetShown(W.db.showMinimap)
  if W.db.showMinimap then Place() end
end)
