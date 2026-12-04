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
  showCombo = true,       -- combo point pips on top (only appears for rogues and cat-form druids)
  comboHeight = 6,
  swingVisibility ="COMBAT", -- ALWAYS, COMBAT or SWINGING
  swingPosition = "ABOVE", -- ABOVE the cast bar (directly under the resource bar), or BELOW it
  swingRange = true,      -- the swing bar turns red while the target is out of auto-attack range
  hideBlizzard = true,   -- hide the game's own player cast bar
  showMinimap = true,     -- the minimap button
  minimapAngle = 215,     -- where it sits on the minimap's edge, in degrees
  locked = false,
  point = { "CENTER", "CENTER", 0, -180 },
}

W.TEXTURE = "Interface\\TargetingFrame\\UI-StatusBar"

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
  print("|cff66ccffWindup|r " .. text:format(...))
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
    print("  /windup          - open the options")
    print("  /windup unlock   - show the bars so they can be dragged")
    print("  /windup lock     - lock them in place")
    print("  /windup reset    - back to the default settings")
  else
    W.OpenOptions()
  end
end
