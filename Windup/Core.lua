local ADDON, W = ...

-- Windup: a player cast bar with a thin swing timer attached underneath, and an optional
-- resource bar on top. Everything hangs off one root frame, so the block moves as one piece.

W.defaults = {
  width = 240,            -- of the whole block, in pixels
  castHeight = 20,
  swingHeight = 3,
  resourceHeight = 6,
  showIcon = true,
  timePosition = "RIGHT", -- LEFT, CENTER or RIGHT
  timeFormat = "BOTH",    -- BOTH ("1.2 / 2.0") or REMAINING ("0.8")
  showQueue = true,       -- mark the spell queue window at the end of the cast bar
  queueColor = "DARK",    -- DARK (subtle), CLASS, GOLD, RED, WHITE, GREEN or BLUE
  offHandBar = true,     -- a second swing bar for the off-hand, once it has swung
  showResource = true,
  resourceCurrent = false, -- text on the resource bar: the current amount,
  resourceMax = false,     -- the maximum,
  resourcePercent = false, -- and a percentage on the right
  resourceCost = true,     -- lighten the part of the bar the spell being cast will use
  showHealth = true,       -- a health bar above the resource bar (off for profiles from before it)
  healthHeight = 6,
  healthHeals = true,      -- show incoming heals on it
  healthShields = true,    -- and shields (damage absorbs)
  healthColor = "GREEN",   -- GREEN, BRIGHT, DARK, BLIZZARD, RED or CLASS
  healthCurrent = false,   -- text on it: current and maximum health,
  healthPercent = false,   -- and a percentage on the right
  showCombo = true,       -- combo point pips on top (only appears for rogues and cat-form druids)
  comboHeight = 6,
  swingVisibility ="COMBAT", -- ALWAYS, COMBAT or SWINGING
  swingPosition = "ABOVE", -- ABOVE the cast bar (directly under the resource bar), or BELOW it
  swingQueued = true,     -- the swing bar changes colour while an attack is queued on the next swing
  swingRange = true,      -- the swing bar turns red while the target is out of auto-attack range
  hideBlizzard = true,   -- hide the game's own player cast bar
  showMinimap = true,     -- the minimap button
  minimapAngle = 215,     -- where it sits on the minimap's edge, in degrees
  skin = "CLASSIC",       -- the bars' look: see W.skins
  font = "DEFAULT",       -- DEFAULT, EXPRESSWAY, BARLOW, FRIZ or ARIAL: see W.FontPath
  locked = false,
  point = { "CENTER", "CENTER", 0, -180 },
}

W.TEXTURE = "Interface\\TargetingFrame\\UI-StatusBar"

-- Skins ---------------------------------------------------------------------------------------------
--
-- A skin is a whole look: the bars' texture, how solid the dark background is, and the colours
-- that aren't fixed by meaning. (Red for out of range or a failed cast, and the resource and
-- combo point colours, are the same in every skin.) The player picks one by name; there are no
-- separate texture or colour settings. A colour of "CLASS" means the character's class colour.
local GLOSSY = W.TEXTURE
local FLAT = "Interface\\Buttons\\WHITE8X8"

local CAST, CHANNEL = { 1.0, 0.7, 0.0 }, { 0.3, 0.75, 0.3 }
local MELEE, RANGED, OFF = { 0.35, 0.85, 0.4 }, { 0.2, 0.65, 1.0 }, { 1.0, 0.6, 0.15 }
-- the swing bar while an attack is queued on the next swing: yellow beside a green melee bar,
-- purple in the skins whose melee bar is already gold
local QUEUED, QUEUED_ON_GOLD = { 1.0, 0.85, 0.2 }, { 0.7, 0.45, 1.0 }

-- Whether an add-on is in the AddOns folder, switched on or not. Its fonts and textures can be
-- used from there either way, which is how a skin borrows a UI pack's look without Windup
-- carrying any of that pack's files.
local function Installed(name)
  local api = C_AddOns
  if not api then return false end
  if api.DoesAddOnExist then
    local ok, exists = pcall(api.DoesAddOnExist, name)
    if ok then return exists and true or false end
  end
  if api.GetAddOnInfo then
    local ok, found, _, _, _, reason = pcall(api.GetAddOnInfo, name)
    return ok and found ~= nil and reason ~= "MISSING"
  end
  return false
end

-- EllesmereUI's font: the one the player picked there when it is running, its default when it
-- is only installed, nil without it.
local ELLESMERE_FONT = "Interface\\AddOns\\EllesmereUI\\media\\fonts\\EUI Highway.ttf"
local function EllesmereFont()
  local theirs = _G.EllesmereUI
  if type(theirs) == "table" and type(theirs.GetFontPath) == "function" then
    local ok, file = pcall(theirs.GetFontPath)
    if ok and type(file) == "string" and file ~= "" then return file end
  end
  return Installed("EllesmereUI") and ELLESMERE_FONT or nil
end

-- DaylightUI's font and bar fill, the same way.
local DAYLIGHT_FONT = "Interface\\AddOns\\DaylightUI\\Media\\fonts\\ExpresswayFree.ttf"
local DAYLIGHT_FILL = "Interface\\AddOns\\DaylightUI\\Media\\bar-plain.tga"
local function DaylightFont()
  local theirs = _G.DaylightUI
  local style = type(theirs) == "table" and theirs.Style
  if type(style) == "table" and type(style.FONT) == "string" and style.FONT ~= "" then return style.FONT end
  return Installed("DaylightUI") and DAYLIGHT_FONT or nil
end
local function DaylightFill()
  return Installed("DaylightUI") and DAYLIGHT_FILL or FLAT
end

W.skins = {
  CLASSIC = { texture = GLOSSY, backing = 0.65,
    cast = CAST, channel = CHANNEL, melee = MELEE, ranged = RANGED, off = OFF, queued = QUEUED },
  FLAT = { texture = FLAT, backing = 0.75,
    cast = CAST, channel = CHANNEL, melee = MELEE, ranged = RANGED, off = OFF, queued = QUEUED },
  CLASS = { texture = FLAT, backing = 0.75,
    cast = "CLASS", channel = "CLASS", melee = MELEE, ranged = RANGED, off = OFF, queued = QUEUED },
  -- EllesmereUI's own defaults for its cast bar and swing timer (flat fill, 70% black behind it,
  -- these colours, channels in the cast colour, text with a drop shadow), and its font when it
  -- is installed. `iconGap = 1` puts the icon against the bar with one dark line between them,
  -- as its cast bar has. (Checked against its settings and gallery pictures.)
  ELLESMERE = { texture = FLAT, backing = 0.7, font = EllesmereFont, textShadow = true, iconGap = 1,
    cast = { 0.898, 0.729, 0.267 }, channel = { 0.898, 0.729, 0.267 },
    melee = { 0.898, 0.702, 0.267 }, ranged = { 0.267, 0.729, 0.898 }, off = { 0.898, 0.451, 0.267 },
    queued = QUEUED_ON_GOLD },
  -- DaylightUI's defaults: every fill runs from a deep shade to a light one (these are the light
  -- ends of its cast and swing colour pairs; `gradient` is how deep the other end goes), with its
  -- font and bar fill when it is installed. `slant` leans the cast bar's right end as its cast bar's is:
  -- the lean's width as a share of the bar's height (0.21 is DaylightUI's own figure). A skin can
  -- set `slantLeft` to lean the left end as well. `frame` is the thickness of the solid dark
  -- border drawn round the cast bar and its icon, with a soft shadow, in place of the usual
  -- hairline. `spark = false` drops the glowing line at the fill's edge, and `textShadow` gives
  -- text a drop shadow where the other skins outline it. (Checked against its gallery pictures.)
  DAYLIGHT = { texture = DaylightFill, backing = 0.8, font = DaylightFont, gradient = 0.5, slant = 0.21, frame = 2,
    spark = false, textShadow = true,
    cast = { 1.0, 0.85, 0.30 }, channel = { 0.50, 1.0, 0.60 },
    melee = { 1.0, 0.80, 0.35 }, ranged = { 0.60, 0.95, 0.45 }, off = { 0.85, 0.78, 0.62 },
    queued = QUEUED_ON_GOLD },
}
-- the order and names shown in the options
W.SKIN_CHOICES = {
  { "CLASSIC", "Classic" }, { "FLAT", "Flat" }, { "CLASS", "Class colour" },
  { "ELLESMERE", "EllesmereUI style" }, { "DAYLIGHT", "DaylightUI style" },
}

-- The skin in use.
function W.Skin()
  return W.skins[W.db and W.db.skin] or W.skins.CLASSIC
end

-- Its bar texture.
function W.SkinTexture()
  local texture = W.Skin().texture
  if type(texture) == "function" then texture = texture() end
  return texture or W.TEXTURE
end

-- Fonts ---------------------------------------------------------------------------------------------
--
-- The `font` setting. DEFAULT is the best match on hand: the skin's own font (a UI pack's, when
-- that pack is installed), else Expressway when another add-on shares it, else Barlow, which
-- ships with Windup. Expressway itself can't ship here: it needs its maker's permission.
local BARLOW = "Interface\\AddOns\\Windup\\Media\\BarlowSemiCondensed-SemiBold.ttf"
local ARIAL = "Fonts\\ARIALN.TTF"

-- A font another add-on has put in the shared media library (Details and Plater both share
-- Expressway). Nil when the library or the font isn't there.
local function SharedFont(name)
  local stub = _G.LibStub
  if type(stub) ~= "table" or type(stub.GetLibrary) ~= "function" then return nil end
  local ok, media = pcall(stub.GetLibrary, stub, "LibSharedMedia-3.0", true)
  if not ok or type(media) ~= "table" or type(media.Fetch) ~= "function" then return nil end
  local okFont, file = pcall(media.Fetch, media, "font", name, true)
  return okFont and type(file) == "string" and file ~= "" and file or nil
end

-- Barlow and Expressway only have Latin letters: on a client in another script the game's own
-- font is the default, so names stay readable.
local NON_LATIN = { koKR = true, zhCN = true, zhTW = true, ruRU = true }

local FONTS = {
  EXPRESSWAY = function() return SharedFont("Expressway") end,
  BARLOW = function() return BARLOW end,
  FRIZ = function() return STANDARD_TEXT_FONT end,
  ARIAL = function() return ARIAL end,
}

-- The font file in use.
function W.FontPath()
  local choice = W.db and W.db.font
  -- Expressway and Barlow have only Latin letters: on a client in another script they'd leave
  -- spell names blank, so the game's font is used instead
  if NON_LATIN[GetLocale()] and (choice == "EXPRESSWAY" or choice == "BARLOW") then choice = nil end
  local pick = FONTS[choice]
  local file = pick and pick()
  if file then return file end
  local skin = W.Skin()
  file = skin.font and skin.font()
  if file then return file end
  if NON_LATIN[GetLocale()] then return STANDARD_TEXT_FONT end
  return SharedFont("Expressway") or BARLOW
end

-- The choices for the options, listing Expressway only where it can be used.
function W.FontChoices()
  local choices = { { "DEFAULT", "Default" } }
  if not NON_LATIN[GetLocale()] then
    if SharedFont("Expressway") then choices[#choices + 1] = { "EXPRESSWAY", "Expressway" } end
    choices[#choices + 1] = { "BARLOW", "Barlow" }
  end
  choices[#choices + 1] = { "FRIZ", "Friz Quadrata (the game's)" }
  choices[#choices + 1] = { "ARIAL", "Arial Narrow" }
  return choices
end

-- Sets a font string to the chosen font at this size. The game's font goes on first, so text
-- always has one even when the chosen font can't be loaded.
-- `outlined` keeps the outline whatever the skin: for the small text on the health and resource
-- bars, which sits on bright colours and is hard to read with a shadow alone.
function W.SetFont(fontString, size, outlined)
  local skin = W.Skin()
  local flags = (skin.textShadow and not outlined) and "" or "OUTLINE"
  fontString:SetFont(STANDARD_TEXT_FONT, size, flags)
  pcall(fontString.SetFont, fontString, W.FontPath(), size, flags)
  if skin.textShadow then
    fontString:SetShadowColor(0, 0, 0, 1)
    fontString:SetShadowOffset(1, -1)
  else
    fontString:SetShadowOffset(0, 0)
  end
end

-- A skin with gradient fills: the bar runs from a deeper shade of its colour up to the colour.
function W.Shade(bar, r, g, b, a)
  local depth = W.Skin().gradient
  if not depth or not CreateColor then return end
  local fill = bar:GetStatusBarTexture()
  if not fill or not fill.SetGradient then return end
  a = a or 1
  pcall(fill.SetGradient, fill, "HORIZONTAL",
    CreateColor(r * depth, g * depth, b * depth, a), CreateColor(r, g, b, a))
end

-- Copies a skin colour into a bar's colour table, so everything holding that table follows.
function W.SkinColor(target, color)
  if color == "CLASS" then
    local _, class = UnitClass("player")
    local classColor = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if classColor then
      target[1], target[2], target[3] = classColor.r, classColor.g, classColor.b
      return
    end
    color = CAST
  end
  target[1], target[2], target[3] = color[1], color[2], color[3]
end

-- Forever hides some values from add-ons ("secret values"): they can be handed to a widget to
-- draw, but comparing or doing maths on one is an error. Check before touching a number.
local IsSecret = issecretvalue or function() return false end
W.IsSecret = IsSecret

-- v when it's a readable number, else nil.
function W.Num(v)
  if IsSecret(v) or type(v) ~= "number" then return nil end
  return v
end

-- v when it's a readable string, else nil.
function W.Str(v)
  if IsSecret(v) or type(v) ~= "string" then return nil end
  return v
end

function W.Print(text, ...)
  print("|cff66ccffWindup|r " .. W.T(text):format(...))
end

-- Events --------------------------------------------------------------------------------------------

local frame = CreateFrame("Frame")
local handlers = {} -- event -> list of functions

-- Calls fn(...) on the event. playerOnly registers a unit event for the player alone.
function W.OnEvent(event, fn, playerOnly)
  local list = handlers[event]
  if not list then
    list = {}
    handlers[event] = list
    local ok
    if playerOnly then
      ok = pcall(frame.RegisterUnitEvent, frame, event, "player")
    else
      ok = pcall(frame.RegisterEvent, frame, event)
    end
    if not ok then return false end -- the client doesn't have this event
  end
  list[#list + 1] = fn
  return true
end

frame:SetScript("OnEvent", function(_, event, ...)
  local list = handlers[event]
  if not list then return end
  for i = 1, #list do list[i](...) end
end)

-- Layout and preview --------------------------------------------------------------------------------

local layouts = {}  -- each bar's function that re-reads the settings
local previews = {} -- each bar's function that shows or hides its sample

function W.AddLayout(fn) layouts[#layouts + 1] = fn end
function W.AddPreview(fn) previews[#previews + 1] = fn end

-- Re-applies every setting. Sizes can't change in combat on some frames, but none of ours are
-- protected, so this is safe at any time.
function W.Apply()
  if not W.db then return end
  for i = 1, #layouts do layouts[i]() end
  for i = 1, #previews do previews[i](not W.db.locked) end
end

function W.Set(key, value)
  W.db[key] = value
  W.Apply()
end

-- Profiles ------------------------------------------------------------------------------------------
--
-- WindupDB = { profiles = { [name] = settings }, chars = { ["Name - Realm"] = profile name } }
-- Every character uses the "Default" profile until it is given another one, so a character only
-- appears in chars once the player has chosen a profile for it. W.db is the profile in use.

local DEFAULT = "Default"
W.DEFAULT_PROFILE = DEFAULT

-- Adds any setting the table is missing.
local function Fill(settings)
  for key, value in pairs(W.defaults) do
    if settings[key] == nil then
      settings[key] = type(value) == "table" and { unpack(value) } or value
    end
  end
  return settings
end

local function Copy(settings)
  local copy = {}
  for key, value in pairs(settings) do
    copy[key] = type(value) == "table" and { unpack(value) } or value
  end
  return copy
end

-- Every profile name, Default first, the rest in alphabetical order.
function W.Profiles()
  local names = {}
  for name in pairs(WindupDB.profiles) do
    if name ~= DEFAULT then names[#names + 1] = name end
  end
  table.sort(names)
  table.insert(names, 1, DEFAULT)
  return names
end

-- Switches this character to a profile that already exists.
function W.UseProfile(name)
  local settings = WindupDB.profiles[name]
  if not settings then return false end
  WindupDB.chars[W.character] = (name ~= DEFAULT) and name or nil
  W.profile = name
  W.db = Fill(settings)
  W.Apply()
  return true
end

-- Makes a new profile that starts as a copy of the current settings, and switches to it.
function W.NewProfile(name)
  if not name or name == "" then return false end
  if not WindupDB.profiles[name] then WindupDB.profiles[name] = Copy(W.db) end
  return W.UseProfile(name)
end

-- Deletes a profile. Any character that was using it goes back to Default.
function W.DeleteProfile(name)
  if name == DEFAULT or not WindupDB.profiles[name] then return false end
  WindupDB.profiles[name] = nil
  for character, used in pairs(WindupDB.chars) do
    if used == name then WindupDB.chars[character] = nil end
  end
  if W.profile == name then W.UseProfile(DEFAULT) end
  return true
end

-- Puts the profile in use back to the default settings.
function W.Reset()
  local settings = W.db
  for key in pairs(settings) do settings[key] = nil end
  Fill(settings)
  W.Apply()
end

-- Startup -------------------------------------------------------------------------------------------

W.OnEvent("ADDON_LOADED", function(name)
  if name ~= ADDON then return end
  WindupDB = WindupDB or {}
  if not WindupDB.profiles then
    -- before profiles existed the settings sat directly in WindupDB: they become Default
    WindupDB = { profiles = { [DEFAULT] = WindupDB }, chars = {} }
  end
  WindupDB.chars = WindupDB.chars or {}
  WindupDB.profiles[DEFAULT] = WindupDB.profiles[DEFAULT] or {}

  -- The health bar is on for a new install, but a profile that was already set up before the
  -- bar existed keeps the layout it had: no bar appears on it by surprise.
  for _, settings in pairs(WindupDB.profiles) do
    if type(settings) == "table" and next(settings) ~= nil and settings.showHealth == nil then
      settings.showHealth = false
    end
  end

  W.character = (UnitName("player") or "?") .. " - " .. (GetRealmName() or "?")
  local profile = WindupDB.chars[W.character]
  if not profile or not WindupDB.profiles[profile] then
    profile = DEFAULT
    WindupDB.chars[W.character] = nil
  end
  W.profile = profile
  W.db = Fill(WindupDB.profiles[profile])
end)

W.OnEvent("PLAYER_LOGIN", function()
  W.Apply()
  if not W.db.locked then
    W.Print("the bars are unlocked: drag them into place, then click Lock above them.")
  end
end)

-- Slash command -------------------------------------------------------------------------------------

SLASH_WINDUP1 = "/windup"
SlashCmdList.WINDUP = function(message)
  local command = (message or ""):lower():match("^%s*(%S*)")
  if command == "lock" then
    W.Set("locked", true)
    W.Print("locked.")
  elseif command == "unlock" or command == "move" then
    W.Set("locked", false)
    W.Print("unlocked: drag the bars, then /windup lock.")
  elseif command == "reset" then
    W.Reset()
    W.Print("settings reset.")
  elseif command == "help" then
    W.Print("commands:")
    print(W.T("  /windup          - open the options"))
    print(W.T("  /windup unlock   - show the bars so they can be dragged"))
    print(W.T("  /windup lock     - lock them in place"))
    print(W.T("  /windup reset    - back to the default settings"))
  else
    W.OpenOptions()
  end
end
