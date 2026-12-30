local ADDON, W = ...
local T = function(text) return W.T(text) end

-- The options page (Esc > Options > AddOns > Windup), also opened by /windup.
-- Every change applies at once, so the bars can be sized while watching them.

local TITLE = "Windup"

local canvas = CreateFrame("Frame")
canvas:Hide()
local scroll = CreateFrame("ScrollFrame", "WindupOptionsScroll", canvas, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", 0, -4)
scroll:SetPoint("BOTTOMRIGHT", -28, 4)
local panel = CreateFrame("Frame", nil, scroll)
panel:SetSize(600, 1)
scroll:SetScrollChild(panel)
scroll:SetScript("OnSizeChanged", function(_, width) panel:SetWidth(width) end)

local refreshers = {}
local Refresh -- re-reads every control from the settings; defined at the end of the page
local y = -16

local function Gap(height) y = y - height end

local function Text(font)
  local text = panel:CreateFontString(nil, "ARTWORK", font)
  text:SetJustifyH("LEFT")
  return text
end

local function Header(label)
  Gap(8)
  local header = Text("GameFontNormal")
  header:SetPoint("TOPLEFT", 16, y)
  header:SetText(T(label))
  local line = panel:CreateTexture(nil, "ARTWORK")
  line:SetColorTexture(1, 0.82, 0, 0.25)
  line:SetHeight(1)
  line:SetPoint("LEFT", header, "RIGHT", 8, 0)
  line:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
  Gap(24)
end

local function Checkbox(key, label, description)
  local check = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
  check:SetSize(26, 26)
  check:SetPoint("TOPLEFT", 20, y)
  local text = Text("GameFontHighlight")
  text:SetPoint("LEFT", check, "RIGHT", 4, 1)
  text:SetText(T(label))
  if description then
    local note = Text("GameFontDisableSmall")
    note:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -3)
    note:SetText(T(description))
  end
  check:SetScript("OnClick", function(self) W.Set(key, self:GetChecked() and true or false) end)
  refreshers[#refreshers + 1] = function() check:SetChecked(W.db[key] and true or false) end
  Gap(description and 40 or 30)
end

-- A slider for a whole number of pixels.
local function Slider(key, label, minimum, maximum)
  local title = Text("GameFontHighlight")
  title:SetPoint("TOPLEFT", 24, y)
  title:SetText(T(label))

  local slider = CreateFrame("Slider", nil, panel)
  slider:SetOrientation("HORIZONTAL")
  slider:SetSize(240, 16)
  slider:SetPoint("TOPLEFT", 200, y + 2)
  slider:SetMinMaxValues(minimum, maximum)
  slider:SetValueStep(1)
  slider:SetObeyStepOnDrag(true)
  slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
  local track = slider:CreateTexture(nil, "BACKGROUND")
  track:SetColorTexture(0, 0, 0, 0.6)
  track:SetPoint("LEFT")
  track:SetPoint("RIGHT")
  track:SetHeight(6)

  local value = Text("GameFontHighlight")
  value:SetPoint("LEFT", slider, "RIGHT", 10, 0)

  slider:SetScript("OnValueChanged", function(_, amount)
    amount = math.floor(amount + 0.5)
    value:SetText(amount .. " px")
    if W.db and W.db[key] ~= amount then W.Set(key, amount) end
  end)
  refreshers[#refreshers + 1] = function()
    slider:SetValue(W.db[key])
    value:SetText(W.db[key] .. " px")
  end
  Gap(30)
end

-- Turns a button into a dropdown. Built by hand so it doesn't depend on which of the game's
-- dropdown systems this client has. GetItems() returns { { value, label }, ... }, GetCurrent()
-- the value in use (shown in gold in the list), and OnPick(value) runs when a row is clicked.
local menus = {}
local function CloseMenus()
  for _, menu in ipairs(menus) do menu:Hide() end
end
canvas:HookScript("OnHide", CloseMenus)

local ROW = 20

-- A small sample of a colour, for dropdowns that choose one. Drawn over black, as the bars are.
local function Swatch(parent)
  local swatch = CreateFrame("Frame", nil, parent)
  swatch:SetSize(26, 10)
  local edge = swatch:CreateTexture(nil, "BACKGROUND")
  edge:SetColorTexture(0.5, 0.5, 0.5, 1)
  edge:SetPoint("TOPLEFT", -1, 1)
  edge:SetPoint("BOTTOMRIGHT", 1, -1)
  local under = swatch:CreateTexture(nil, "BORDER")
  under:SetColorTexture(0, 0, 0, 1)
  under:SetAllPoints()
  local fill = swatch:CreateTexture(nil, "ARTWORK")
  fill:SetAllPoints()
  -- Set(r, g, b, a) shows the colour; Set() hides the sample
  function swatch:Set(r, g, b, a)
    if r then fill:SetColorTexture(r, g, b, a or 1) end
    self:SetShown(r ~= nil)
  end
  swatch:Hide()
  return swatch
end

-- The closed dropdown: a flat dark box with a thin edge, the current choice on the left and an
-- arrow on the right. The edge turns gold under the mouse.
local function DropdownButton(width)
  local button = CreateFrame("Button", nil, panel)
  button:SetSize(width, 22)
  local edge = button:CreateTexture(nil, "BACKGROUND")
  edge:SetColorTexture(0.4, 0.4, 0.4, 1)
  edge:SetAllPoints()
  local backing = button:CreateTexture(nil, "BORDER")
  backing:SetColorTexture(0.06, 0.06, 0.06, 1)
  backing:SetPoint("TOPLEFT", 1, -1)
  backing:SetPoint("BOTTOMRIGHT", -1, 1)
  local arrow = button:CreateTexture(nil, "OVERLAY")
  arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
  arrow:SetSize(14, 14)
  arrow:SetPoint("RIGHT", button, "RIGHT", -6, -3)
  local label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  label:SetPoint("LEFT", 8, 0)
  label:SetPoint("RIGHT", arrow, "LEFT", -4, 3)
  label:SetJustifyH("LEFT")
  label:SetWordWrap(false)
  function button:SetText(text) label:SetText(text) end
  button.swatch = Swatch(button)
  button.swatch:SetPoint("RIGHT", arrow, "LEFT", -6, 3)
  button:SetScript("OnEnter", function() edge:SetColorTexture(1, 0.82, 0, 0.8) end)
  button:SetScript("OnLeave", function() edge:SetColorTexture(0.4, 0.4, 0.4, 1) end)
  return button
end

-- An ordinary button in the same flat style (shared with the unlock notice, so it lives in Root).
local function FlatButton(width)
  return W.FlatButton(panel, width)
end

-- GetSwatch(value), if given, returns the colour to show beside each row.
local function AttachDropdown(button, GetItems, GetCurrent, OnPick, GetSwatch)

  local menu = CreateFrame("Frame", nil, button)
  menu:SetFrameStrata("FULLSCREEN_DIALOG")
  menu:SetPoint("TOPLEFT", button, "BOTTOMLEFT", 0, -2)
  menu:SetPoint("TOPRIGHT", button, "BOTTOMRIGHT", 0, -2)
  menu:EnableMouse(true)
  menu:Hide()
  menus[#menus + 1] = menu
  local edge = menu:CreateTexture(nil, "BACKGROUND")
  edge:SetColorTexture(1, 0.82, 0, 0.6)
  edge:SetPoint("TOPLEFT", -1, 1)
  edge:SetPoint("BOTTOMRIGHT", 1, -1)
  local backing = menu:CreateTexture(nil, "BORDER")
  backing:SetColorTexture(0.06, 0.06, 0.06, 1)
  backing:SetAllPoints()

  -- an invisible sheet behind the list: a click anywhere else closes it
  local catcher = CreateFrame("Button", nil, menu)
  catcher:SetFrameStrata("FULLSCREEN")
  catcher:SetAllPoints(UIParent)
  catcher:SetScript("OnClick", function() menu:Hide() end)

  local rows = {}
  local function Row(i)
    local row = rows[i]
    if row then return row end
    row = CreateFrame("Button", nil, menu)
    row:SetHeight(ROW)
    row:SetPoint("TOPLEFT", 2, -2 - (i - 1) * ROW)
    row:SetPoint("TOPRIGHT", -2, -2 - (i - 1) * ROW)
    local highlight = row:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetColorTexture(1, 0.82, 0, 0.25)
    highlight:SetAllPoints()
    row.label = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    row.label:SetPoint("LEFT", 8, 0)
    row.label:SetPoint("RIGHT", -8, 0)
    row.label:SetJustifyH("LEFT")
    row.label:SetWordWrap(false)
    row.swatch = Swatch(row)
    row.swatch:SetPoint("RIGHT", -8, 0)
    row:SetScript("OnClick", function(self)
      menu:Hide()
      OnPick(self.value)
    end)
    rows[i] = row
    return row
  end

  button:SetScript("OnClick", function()
    if menu:IsShown() then
      menu:Hide()
      return
    end
    CloseMenus()
    local items, current = GetItems(), GetCurrent()
    for i, item in ipairs(items) do
      local row = Row(i)
      row.value = item[1]
      local label = T(item[2])
      row.label:SetText(item[1] == current and ("|cffffd100" .. label .. "|r") or label)
      if GetSwatch then row.swatch:Set(GetSwatch(item[1])) else row.swatch:Set() end
      row:Show()
    end
    for i = #items + 1, #rows do rows[i]:Hide() end
    menu:SetHeight(#items * ROW + 4)
    menu:Show()
  end)
end

-- A dropdown for a short list of choices: { { value, label }, ... }.
-- GetSwatch(value), if given, returns a colour to show beside each choice. `choices` can be a
-- function, for a list that depends on what's installed.
local function Choice(key, label, choices, GetSwatch)
  local function List() return type(choices) == "function" and choices() or choices end
  local title = Text("GameFontHighlight")
  title:SetPoint("TOPLEFT", 24, y)
  title:SetText(T(label))

  local button = DropdownButton(180)
  button:SetPoint("TOPLEFT", 200, y + 4)

  local function Show()
    if GetSwatch then button.swatch:Set(GetSwatch(W.db[key])) end
    local list = List()
    for _, choice in ipairs(list) do
      if choice[1] == W.db[key] then
        button:SetText(T(choice[2]))
        return
      end
    end
    button:SetText(T(list[1][2]))
  end
  AttachDropdown(button, List,
    function() return W.db[key] end,
    function(value)
      W.Set(key, value)
      Show()
    end, GetSwatch)
  refreshers[#refreshers + 1] = Show
  Gap(30)
end

-- The page -------------------------------------------------------------------------------------------

-- Built once the saved settings, and so the language, are in.
local reset
local function BuildPage()

-- Language: shared by every character, and applied by reloading.
StaticPopupDialogs["WINDUP_RELOAD_LANGUAGE"] = {
  text = T("Reload the interface now to switch the language?"),
  button1 = ACCEPT,
  button2 = CANCEL,
  OnAccept = function() ReloadUI() end,
  timeout = 0,
  whileDead = true,
  hideOnEscape = true,
}
Header("Language")
do
  local title = Text("GameFontHighlight")
  title:SetPoint("TOPLEFT", 24, y)
  title:SetText(T("Language"))
  local pick = DropdownButton(180)
  pick:SetPoint("TOPLEFT", 200, y + 4)
  local function Current() return WindupDB.language or "AUTO" end
  local function Show()
    for _, choice in ipairs(W.LANGUAGE_CHOICES) do
      if choice[1] == Current() then pick:SetText(T(choice[2])) end
    end
  end
  AttachDropdown(pick,
    function() return W.LANGUAGE_CHOICES end,
    Current,
    function(value)
      if value == Current() then return end
      WindupDB.language = value ~= "AUTO" and value or nil
      Show()
      StaticPopup_Show("WINDUP_RELOAD_LANGUAGE")
    end)
  refreshers[#refreshers + 1] = Show
  Gap(30)
end

-- Profiles: every character uses Default until it's given a profile of its own.
Header("Profile")
do
  local note = Text("GameFontDisableSmall")
  note:SetPoint("TOPLEFT", 24, y)
  note:SetText(T("All your characters share the Default profile. Give a character its own to set it up differently."))
  Gap(22)

  local title = Text("GameFontHighlight")
  title:SetPoint("TOPLEFT", 24, y)
  title:SetText(T("This character uses"))
  local pick = DropdownButton(240)
  pick:SetPoint("TOPLEFT", 200, y + 4)
  Gap(32)

  AttachDropdown(pick,
    function()
      local items = {}
      for i, name in ipairs(W.Profiles()) do items[i] = { name, name } end
      return items
    end,
    function() return W.profile end,
    function(name)
      W.UseProfile(name)
      Refresh()
    end)

  local create = FlatButton(240)
  create:SetSize(240, 22)
  create:SetPoint("TOPLEFT", 20, y)
  create:SetText(T("New profile for this character"))
  local delete = FlatButton(160)
  delete:SetSize(160, 22)
  delete:SetPoint("LEFT", create, "RIGHT", 8, 0)
  delete:SetText(T("Delete this profile"))
  Gap(30)

  -- the new profile is named after the character and starts as a copy of the current settings
  create:SetScript("OnClick", function()
    W.NewProfile(W.character)
    W.Print("this character now has its own profile, copied from the one it was using.")
    Refresh()
  end)

  StaticPopupDialogs["WINDUP_DELETE_PROFILE"] = {
    text = T('Delete the Windup profile "%s"? Characters using it go back to Default.'),
    button1 = YES,
    button2 = NO,
    OnAccept = function(_, name)
      W.DeleteProfile(name)
      Refresh()
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
  }
  delete:SetScript("OnClick", function()
    local popup = StaticPopup_Show("WINDUP_DELETE_PROFILE", W.profile)
    if popup then popup.data = W.profile end
  end)

  refreshers[#refreshers + 1] = function()
    pick:SetText(T(W.profile))
    CloseMenus()
    create:SetEnabled(WindupDB.profiles[W.character] == nil)
    delete:SetEnabled(W.profile ~= W.DEFAULT_PROFILE)
  end
end

Header("Position")
Checkbox("locked", "Lock the bars",
  "Unlocked, the bars show a sample and can be dragged. Lock them when they're in place.")
Checkbox("showMinimap", "Show the minimap button")

Header("Appearance")
Choice("skin", "Skin", W.SKIN_CHOICES)
Choice("font", "Font", W.FontChoices)

Header("Size")
Slider("width", "Width", 100, 600)
Slider("castHeight", "Cast bar height", 10, 48)
Slider("swingHeight", "Swing bar thickness", 1, 16)

Header("Cast bar")
Checkbox("showIcon", "Show the spell icon")
Choice("timePosition", "Cast time position", {
  { "RIGHT", "Right" }, { "CENTER", "Centre" }, { "LEFT", "Left" },
})
Choice("timeFormat", "Cast time format", {
  { "BOTH", "1.2 / 2.0" }, { "REMAINING", "Time left (0.8)" },
})
Checkbox("showQueue", "Mark the spell queue window",
  "A band at the end of the cast bar. A spell pressed once the bar is inside it is queued and goes off the moment the cast ends. Its length is the game's spell queue setting, 400ms by default.")
Choice("queueColor", "Queue marker colour", {
  { "DARK", "Dark (subtle)" }, { "CLASS", "Class colour" }, { "GOLD", "Gold" }, { "RED", "Red" },
  { "WHITE", "White" }, { "GREEN", "Green" }, { "BLUE", "Blue" },
}, function(value) return W.QueueColor(value) end)
Checkbox("hideBlizzard", "Hide the game's own cast bar",
  "Turning this off takes effect after a /reload.")

Header("Swing timer")
Choice("swingVisibility", "Show the swing bar", {
  { "COMBAT", "In combat" }, { "ALWAYS", "Always" }, { "SWINGING", "Only while swinging" },
})
Choice("swingPosition", "Swing bar position", {
  { "BELOW", "Below the cast bar" }, { "ABOVE", "Above the cast bar" },
})
Checkbox("swingQueued", "Change colour while an attack is queued",
  "Heroic Strike, Cleave, Maul or Raptor Strike waiting for your next swing turns the bar yellow (purple in the EllesmereUI and DaylightUI skins).")
Checkbox("swingRange", "Turn red when the target is out of range",
  "The swing bar goes red while your target is out of reach: too far away, or too close for a bow or gun.")
Checkbox("offHandBar", "Off-hand bar",
  "A second thin bar under the first, for dual wielding. It only appears once your off-hand weapon has swung.")

Header("Resource bar")
Checkbox("showResource", "Show mana, rage or energy above the cast bar")
Slider("resourceHeight", "Resource bar height", 2, 24)
Checkbox("resourceCurrent", "Show the current amount")
Checkbox("resourceMax", "Show the maximum",
  "With both on, the bar reads 120 / 160.")
Checkbox("resourcePercent", "Show the percentage",
  "On the right of the bar. The bar is drawn at least 11 px tall while it shows any text.")

Checkbox("resourceCost", "Show what the spell you're casting will cost",
  "The part of the bar the cast will use up is lightened until it finishes.")

Header("Health bar")
Checkbox("showHealth", "Show your health above the resource bar")
Slider("healthHeight", "Health bar height", 2, 24)
Choice("healthColor", "Health bar colour", {
  { "GREEN", "Green" }, { "BRIGHT", "Bright green" }, { "DARK", "Dark green" },
  { "BLIZZARD", "Blizzard green" },
  { "RED", "Red" }, { "CLASS", "Class colour" },
}, function(value) return W.HealthColor(value) end)
Checkbox("healthHeals", "Show incoming heals",
  "A green stretch past the end of your health: the heals on their way to you.")
Checkbox("healthShields", "Show shields",
  "A striped stretch after your health for shields such as Power Word: Shield. A shield bigger than the health you're missing is drawn over your health instead, from the right end, marked by a thin line.")
Checkbox("healthCurrent", "Show the amount",
  "Current and maximum health, as 540 / 600.")
Checkbox("healthPercent", "Show the percentage",
  "On the right of the bar. The bar is drawn at least 11 px tall while it shows any text.")

Header("Combo points")
Checkbox("showCombo", "Show combo points above the bars",
  "Only appears on a rogue, or a druid in cat form.")
Slider("comboHeight", "Combo point height", 2, 16)

Gap(8)
reset = FlatButton(200)
reset:SetPoint("TOPLEFT", 20, y)
reset:SetSize(200, 22)
reset:SetText(T("Reset this profile to defaults"))
Gap(30)

panel:SetHeight(16 - y)
reset:SetScript("OnClick", function()
  W.Reset()
  Refresh()
end)
end

-- after Core and Locales have read the saved settings
W.OnEvent("ADDON_LOADED", function(name)
  if name == ADDON then BuildPage() end
end)

function Refresh()
  if not W.db then return end
  for _, refresh in ipairs(refreshers) do refresh() end
end
canvas:SetScript("OnShow", Refresh)

local category
if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
  category = Settings.RegisterCanvasLayoutCategory(canvas, TITLE)
  Settings.RegisterAddOnCategory(category)
end

function W.OpenOptions()
  if not category then
    W.Print("the game's options window isn't available. Type /windup help for the commands.")
    return
  end
  if InCombatLockdown() then
    W.Print("the options can't open during combat.")
    return
  end
  Settings.OpenToCategory(category:GetID())
end
