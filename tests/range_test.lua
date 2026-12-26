-- Run from the addon root: lua tests/range_test.lua
local SECRET = {}
function issecretvalue(value) return value == SECRET end

local ns = {}
assert(loadfile("Range.lua"))("Wane", ns)

local count = 0
local function eq(got, want, label)
    count = count + 1
    assert(got == want, ("%s: want %s, got %s"):format(label, tostring(want), tostring(got)))
end

local db = {}
local settings = ns.RangeSettings(db)
eq(db.range, settings, "the settings are kept in the saved table")
eq(settings.enabled, false, "the indicator is off until asked for")
eq(settings.hostile, true, "hostile targets are watched by default")
eq(settings.friendly, false, "friendly ones are not")
eq(settings.combat, true, "it stays in combat")
eq(ns.RangeSettings(db), settings, "and are the same table when asked for again")

eq(ns.RangeSpell(settings, "DRUID", "hostile"), "Wrath", "a class has a spell to measure with")
eq(ns.RangeSpell(settings, "DRUID", "friendly"), nil, "a kind of target that is switched off has none")
settings.friendly = true
eq(ns.RangeSpell(settings, "DRUID", "friendly"), "Healing Touch", "until it is switched on")
eq(ns.RangeSpell(settings, "WARRIOR", "friendly"), nil, "a class with nothing to cast on a friend has none")
eq(ns.RangeSpell(settings, "NOSUCHCLASS", "hostile"), nil, "nor has a class that is not known")
eq(ns.RangeSpell(settings, "DRUID", nil), nil, "nor is there one without a target to measure to")

ns.SetRangeSpell(settings, "DRUID", "hostile", "  Moonfire ")
eq(ns.RangeSpell(settings, "DRUID", "hostile"), "Moonfire", "the player's own spell is used over the class's")
eq(ns.RangeSpell(settings, "MAGE", "hostile"), "Frostbolt", "for that class alone")
eq(ns.OwnRangeSpell(settings, "DRUID", "hostile"), "Moonfire", "it can be read back")
eq(ns.OwnRangeSpell(settings, "MAGE", "hostile"), nil, "and is nothing where none was named")
ns.SetRangeSpell(settings, "DRUID", "hostile", " ")
eq(ns.RangeSpell(settings, "DRUID", "hostile"), "Wrath", "clearing it goes back to the class's")

local asked
local function answer(value)
    return function(spell) asked = spell return value end
end
eq(ns.RangeState(settings, "DRUID", "hostile", answer(true)), "near", "in range")
eq(asked, "Wrath", "of the spell for that kind of target")
eq(ns.RangeState(settings, "DRUID", "hostile", answer(false)), "far", "out of range")
eq(ns.RangeState(settings, "DRUID", "hostile", answer(nil)), nil, "a spell that cannot be cast on the target says nothing")
eq(ns.RangeState(settings, "DRUID", "hostile", answer(SECRET)), "unknown", "an answer that may not be read is not guessed at")
asked = nil
eq(ns.RangeState(settings, "WARRIOR", "friendly", answer(true)), nil, "with no spell there is nothing to show")
eq(asked, nil, "and nothing is asked")

print(("range_test: %d checks passed"):format(count))
