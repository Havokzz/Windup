"""Windup in combat: the whole add-on against game.py and combat.py.

    python tools/test_combat.py [path to another copy's Windup.toc]

Forever hides health, power, cast and other values at times. They may be drawn, but not compared or used in maths.
Windup is on screen for the whole fight, so every event it listens to is fired with hidden values too.
"""
import pathlib
import sys

from game import Game, Tests, clean

TOC = pathlib.Path(__file__).resolve().parent.parent / "Windup" / "Windup.toc"
if len(sys.argv) > 1:
    TOC = pathlib.Path(sys.argv[1])

# CLASS is set by each test. A two second cast is running while `casting` is set.
WORLD = r"""
casting, channeling, inRange, queued = false, false, true, false
Enum.PlayerSwingType = { MainHand = 0, OffHand = 1, Ranged = 2 }
Enum.PowerType = { Rage = 1, Energy = 3, ComboPoints = 4 }
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
function UnitClass() return CLASS, CLASS, 1 end
function UnitPowerType() if CLASS == "ROGUE" then return 3, "ENERGY" end return 1, "RAGE" end
function UnitHealth() return 540 end
function UnitHealthMax() return 600 end
function UnitHealthPercent() return 90 end
function UnitPower(_, kind) return kind == 4 and 2 or 60 end
function UnitPowerMax(_, kind) return kind == 4 and 5 or 100 end
function UnitPowerPercent() return 60 end
function UnitGetIncomingHeals() return 40 end
function UnitGetTotalAbsorbs() return 120 end
function GetComboPoints() return 2 end
CurveConstants = { ScaleTo100 = 1 }
function UnitCastingInfo()
  if casting then
    return "Fireball", "Fireball", 135812, GetTime() * 1000, GetTime() * 1000 + 2000, false, "cast-1", false, 133
  end
end
function UnitChannelInfo()
  if channeling then return "Evocation", "Channeling", 1, GetTime() * 1000, GetTime() * 1000 + 8000, false, false, 12051 end
end
function UnitCastingDuration() return casting and "a duration" or nil end
function UnitChannelDuration() return channeling and "a duration" or nil end
function GetInventoryItemID(_, slot) return slot == 17 and 2092 or 2092 end
C_Item.GetItemInfoInstant = function() return 2092, "", "", "INVTYPE_WEAPON" end
C_CVar = { GetCVar = function() return "400" end }
C_Spell.GetSpellName = function(id) return "Spell" .. id end
C_Spell.IsCurrentSpell = function() return queued end
C_Spell.GetSpellPowerCost = function() return { { type = 1, cost = 15 } } end
C_SwingTimer = { EnableRangeCheck = function() end, IsTargetWithinSwingRange = function() return inRange end }
Cover("UnitHealth", "UnitHealthMax", "UnitHealthPercent", "UnitPower", "UnitPowerMax", "UnitPowerPercent",
  "UnitPowerType", "UnitGetIncomingHeals", "UnitGetTotalAbsorbs", "GetComboPoints", "UnitCastingInfo", "UnitChannelInfo",
  "GetInventoryItemID", "C_CVar.GetCVar", "C_Spell.IsCurrentSpell", "C_Spell.GetSpellPowerCost",
  "C_SwingTimer.IsTargetWithinSwingRange")

local function H(v) if COMBAT.hidden then return Secret(v) end return v end
PAYLOAD = {
  PLAYER_SWING = function() return H(2.4), H(0) end,
  PLAYER_SWING_RANGE_UPDATE = function() return H(0), H(true), H(true) end,
  PLAYER_EQUIPMENT_CHANGED = function() return 17 end,
}
for _, e in ipairs({ "START", "STOP", "DELAYED", "INTERRUPTED", "SUCCEEDED", "CHANNEL_START", "CHANNEL_UPDATE",
  "CHANNEL_STOP" }) do
  PAYLOAD["UNIT_SPELLCAST_" .. e] = function() return "player", H("cast-1"), H(133) end
end
for _, e in ipairs({ "UNIT_POWER_FREQUENT", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER" }) do
  PAYLOAD[e] = function() return "player", H("COMBO_POINTS") end
end

function Cast(e) Fire("UNIT_SPELLCAST_" .. e, PAYLOAD["UNIT_SPELLCAST_" .. e]()) end
function Everything()
  for _, options in ipairs({ {}, { resourceCurrent = true, resourceMax = true, resourcePercent = true,
      healthCurrent = true, healthPercent = true, swingVisibility = "ALWAYS" }, { swingVisibility = "SWINGING" } }) do
    for k, v in pairs(options) do ADDON.db[k] = v end
    ADDON.Set("locked", true)
    casting = true; EveryEvent(); Cast("START"); Tick(0.5); Cast("DELAYED"); Tick(0.5); Cast("SUCCEEDED"); Cast("STOP")
    casting, channeling = false, true; Cast("CHANNEL_START"); Tick(1); Cast("CHANNEL_UPDATE"); Cast("CHANNEL_STOP")
    channeling = false; EveryEvent(); Tick(1); Tick(5)
  end
  for _, c in ipairs({ "unlock", "lock", "help", "", "reset" }) do Command(c); Tick(1) end
  ADDON.Set("locked", true)
end
-- the bars drawn now whose value is what's asked for
function Drawn(want)
  local n = 0
  for _, f in ipairs(FRAMES) do
    local v = rawget(f, "__value")
    if f:IsShown() and v ~= nil and want(v, f) then n = n + 1 end
  end
  return n
end
function Red() return Drawn(function(_, f) local c = rawget(f, "__color") return c and c[1] == 0.9 and c[2] == 0.15 end) end
"""

ABSENT = ["WindupDB", "LibStub", "EllesmereUI", "DaylightUI", "CreateUnitHealPredictionCalculator",
          "UnitGetDetailedHealPrediction"]
CLASSES = ("WARRIOR", "ROGUE", "MAGE")
tests = Tests()


def windup(who="WARRIOR", **how):
    return Game("Windup", TOC, absent=ABSENT, setup=f'CLASS = "{who}"\n' + WORLD, **how)


CALM = {}
for who in CLASSES:
    game = windup(who).start()
    game.lua.execute("Everything()")
    CALM[who] = game.errors()


@tests.case("out of combat it runs clean")
def calm():
    assert not any(CALM.values()), str(CALM)


for who in CLASSES:
    for says in (True, False):
        label = f"{who.lower()}, values hidden" + ("" if says else " without the game saying so")

        @tests.case("everything it does in combat: " + label)
        def fight(who=who, says=says):
            game = windup(who).start()
            game.lua.execute(f"EnterCombat(true, {str(says).lower()}); Everything(); LeaveCombat(); Tick(1)")
            clean(game, CALM[who])

        @tests.case("logging in during a fight: " + label)
        def login(who=who, says=says):
            game = windup(who, combat=True, says=says).start()
            game.lua.execute("Everything(); assert(not Dump(WindupDB):find('HIDDEN'), 'a hidden value was saved')")
            game.lua.execute("LeaveCombat(); Tick(1)")
            clean(game, CALM[who])


@tests.case("logging out in combat leaves the settings alone")
def logout():
    game = windup().start("WindupDB = { profiles = { Default = { width = 300, locked = true } }, chars = {} }")
    game.lua.execute("before = Dump(WindupDB); EnterCombat(); casting = true; EveryEvent(); Tick(1)")
    game.lua.execute("Fire('PLAYER_LOGOUT'); assert(Dump(WindupDB) == before, 'settings changed')")
    clean(game)


@tests.case("a hidden swing uses the last known length; with none known, no bar")
def swing():
    game = windup().start("WindupDB = { profiles = { Default = { locked = true } }, chars = {} }")
    game.lua.execute("""
      local function Swings() return Drawn(function(_, f) return rawget(f, "__high") == 2.4 end) end
      EnterCombat(true, false)
      Fire("PLAYER_SWING", Secret(), 0); assert(Swings() == 0, "a bar with no known length")
      Fire("PLAYER_SWING", 2.4, 0); assert(Swings() == 1, "no bar for a readable swing")
      Tick(1); Fire("PLAYER_SWING", Secret(), 0); assert(Swings() == 1, "lost the bar")
    """)
    clean(game)


@tests.case("a hidden range never counts as out of range")
def range_():
    game = windup().start("WindupDB = { profiles = { Default = { locked = true } }, chars = {} }")
    game.lua.execute("""
      EnterCombat(false); Fire("PLAYER_SWING", 2.4, 0)
      Fire("PLAYER_SWING_RANGE_UPDATE", 0, false, true); assert(Red() == 1, "out of range isn't red")
      Fire("PLAYER_SWING_RANGE_UPDATE", 0, Secret(true), true); assert(Red() == 0, "red for a hidden range")
    """)
    clean(game)


@tests.case("hidden health and power are still drawn")
def drawn():
    game = windup().start("WindupDB = { profiles = { Default = { locked = true, showHealth = true } }, chars = {} }")
    game.lua.execute("""
      EnterCombat(true, false)
      Fire("UNIT_HEALTH", "player"); Fire("UNIT_POWER_UPDATE", "player", "RAGE")
      local n = Drawn(function(v) return issecretvalue(v) end)
      assert(n >= 2, "only " .. n .. " bars were given the hidden value")
    """)
    clean(game)


# The game's heal-prediction calculator, giving hidden amounts and a hidden "doesn't fit".
CALCULATOR = r"""
CALCULATED = {}
function CreateUnitHealPredictionCalculator()
  local c = {}
  for _, m in ipairs({ "SetIncomingHealClampMode", "SetDamageAbsorbClampMode", "ResetPredictedValues" }) do
    c[m] = function() end
  end
  function c.GetIncomingHeals() return Secret(40), Secret(40), Secret(0), Secret(false) end
  function c.GetTotalDamageAbsorbs() return Secret(120) end
  function c.GetDamageAbsorbs() return Secret(60), Secret(true) end
  return c
end
function UnitGetDetailedHealPrediction(unit, healer, calc) assert(calc, "no calculator") end
Enum.UnitIncomingHealClampMode = { MissingHealth = 1 }
Enum.UnitDamageAbsorbClampMode = { MissingHealth = 1 }
"""


@tests.case("hidden shields are drawn, from the calculator and without it")
def shields():
    for setup in ("", CALCULATOR):
        game = Game("Windup", TOC, absent=[a for a in ABSENT if not setup or "Predict" not in a],
                    setup='CLASS = "PRIEST"\n' + WORLD + setup)
        game.start("WindupDB = { profiles = { Default = { locked = true, showHealth = true } }, chars = {} }")
        game.lua.execute("""
          EnterCombat(true, false)
          Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player"); Fire("UNIT_HEAL_PREDICTION", "player")
          local n = Drawn(function(v) return issecretvalue(v) end)
          assert(n >= 3, "only " .. n .. " bars were given hidden values")
          ADDON.Set("healthShields", false); Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
          LeaveCombat(); Tick(1)
        """)
        clean(game)


@tests.case("readable again after the fight")
def after():
    game = windup().start("WindupDB = { profiles = { Default = { locked = true, showHealth = true } }, chars = {} }")
    game.lua.execute("""
      EnterCombat(); EveryEvent(); LeaveCombat(); EveryEvent()
      assert(Drawn(function(v) return issecretvalue(v) end) == 0, "still drawing hidden values")
      assert(Drawn(function(v) return v == 540 end) == 1, "health isn't back")
    """)
    clean(game)


if __name__ == "__main__":
    sys.exit(1 if tests.run() else 0)
