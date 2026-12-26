-- Run from the addon root: lua tests/core_test.lua
local ns = {}
assert(loadfile("Core.lua"))("Wane", ns)

local count = 0
local function eq(got, want, label)
    count = count + 1
    assert(got == want, ("%s: want %s, got %s"):format(label, tostring(want), tostring(got)))
end
local function near(got, want, label)
    count = count + 1
    assert(math.abs(got - want) < 1e-9, ("%s: want %s, got %s"):format(label, tostring(want), tostring(got)))
end

-- Easings: every curve starts at 0, ends at 1 and never goes backwards.
for name, ease in pairs(ns.Easings) do
    eq(ease(0), 0, name .. " starts at 0")
    near(ease(1), 1, name .. " ends at 1")
    local last = 0
    for step = 1, 20 do
        local value = ease(step / 20)
        assert(value >= last, name .. " goes backwards at step " .. step)
        last = value
    end
end
count = count + 1

-- Target: the highest alpha among the active conditions wins, the resting alpha otherwise.
local group = ns.NewGroup({
    rest = 0.1,
    conditions = { hover = {}, combat = { alpha = 0.7 }, target = { alpha = 0.4 } },
})
eq(ns.Target(group), 0.1, "nothing active is the resting alpha")
ns.SetCondition(group, "target", true, 0)
eq(ns.Target(group), 0.4, "one active condition")
ns.SetCondition(group, "combat", true, 0)
eq(ns.Target(group), 0.7, "higher alpha wins")
ns.SetCondition(group, "hover", true, 0)
eq(ns.Target(group), 1, "a condition's alpha defaults to 1")
ns.SetCondition(group, "hover", false, 0)
eq(ns.Target(group), 0.7, "an ended condition drops out")
ns.SetCondition(group, "mounted", true, 0)
eq(ns.Target(group), 0.7, "a condition the group does not list is ignored")

-- Update: fades to the target over the fade time, along the easing curve.
local function linearGroup(conditions)
    return ns.NewGroup({
        fadeIn = 2, fadeOut = 4, easeIn = "linear", easeOut = "linear",
        conditions = conditions or { hover = {} },
    })
end
group = linearGroup()
local alpha, busy = ns.Update(group, 0)
eq(alpha, 0, "starts at the resting alpha")
eq(busy, false, "nothing to do at rest")
ns.SetCondition(group, "hover", true, 10)
alpha, busy = ns.Update(group, 10)
eq(alpha, 0, "a fade starts from the current alpha")
eq(busy, true, "busy while fading")
near(ns.Update(group, 11), 0.5, "halfway through the fade in")
alpha, busy = ns.Update(group, 12)
eq(alpha, 1, "fade in finished")
eq(busy, false, "settled once the fade is done")
eq(ns.Update(group, 99), 1, "holds while the condition is active")

-- Retargeting: a fade that changes direction continues from where it is, and a partial
-- swing takes a matching part of the fade time.
group = linearGroup()
ns.SetCondition(group, "hover", true, 0)
ns.Update(group, 0)
near(ns.Update(group, 1), 0.5, "halfway in")
ns.SetCondition(group, "hover", false, 1)
near(ns.Update(group, 1), 0.5, "no jump when the direction flips")
near(ns.Update(group, 2), 0.25, "half the swing takes half the fade out time")
alpha, busy = ns.Update(group, 3)
eq(alpha, 0, "faded out")
eq(busy, false, "settled at rest")

-- The curve named by easeIn shapes the fade in.
group = ns.NewGroup({ fadeIn = 2, easeIn = "outCubic", conditions = { hover = {} } })
ns.SetCondition(group, "hover", true, 0)
ns.Update(group, 0)
near(ns.Update(group, 1), 0.875, "outCubic is ahead of linear at the midpoint")

-- A group can start from an alpha other than its resting one, to fade out on login.
group = ns.NewGroup({ fadeOut = 4, easeOut = "linear", conditions = {} }, 1)
eq(ns.Update(group, 0), 1, "starts at the given alpha")
near(ns.Update(group, 2), 0.5, "and fades to rest")

-- Linger: a condition keeps counting for a while after it ends.
group = linearGroup({ hover = {}, combat = { linger = 3 } })
ns.SetCondition(group, "combat", true, 0)
ns.Update(group, 0)
ns.Update(group, 2)
ns.SetCondition(group, "combat", false, 10)
alpha, busy = ns.Update(group, 12)
eq(alpha, 1, "still shown while lingering")
eq(busy, true, "busy while a linger is pending")
eq(ns.Update(group, 13), 1, "the fade out starts when the linger ends")
near(ns.Update(group, 15), 0.5, "then fades out")
eq(ns.Update(group, 17), 0, "and reaches rest")

-- A condition that returns during its linger cancels the pending end.
group = linearGroup({ combat = { linger = 3 } })
ns.SetCondition(group, "combat", true, 0)
ns.Update(group, 2)
ns.SetCondition(group, "combat", false, 10)
ns.SetCondition(group, "combat", true, 11)
alpha, busy = ns.Update(group, 20)
eq(alpha, 1, "still shown after the cancelled linger would have ended")
eq(busy, false, "no linger pending")

-- Ending a condition that is not active does not start a linger.
group = linearGroup({ combat = { linger = 3 } })
ns.SetCondition(group, "combat", false, 0)
eq(select(2, ns.Update(group, 0)), false, "nothing pending")

-- A misspelled easing fails when the group is made, not mid-fade.
eq(pcall(ns.NewGroup, { easeIn = "bouncy", conditions = {} }), false, "unknown easing is an error")

-- View: a group's settings, saved values over the defaults, with every condition listed.
local def = {
    name = "Bars", frames = { "A" }, hoverFrames = { "B" }, fadeOut = 2,
    conditions = { hover = { linger = 0.4 }, health = { soft = 0.05 } },
}
local view = ns.View(def)
eq(view.name, "Bars", "name carries over")
eq(view.frames[1] .. view.hoverFrames[1], "AB", "frames carry over")
eq(view.fadeOut, 2, "the group's own value")
eq(view.rest, 0, "a built-in default where the group has none")
eq(view.conditions.hover.enabled, true, "a listed condition is on")
eq(view.conditions.hover.linger, 0.4, "with its values")
eq(view.conditions.hover.alpha, 1, "and defaults for the rest")
eq(view.conditions.health.soft, 0.05, "soft carries over")
eq(view.conditions.combat.enabled, false, "an unlisted condition is off")
eq(view.conditions.combat.alpha, 1, "but still has values to show")
eq(def.rest, nil, "the definition is not changed")

local saved = { rest = 0.2, fadeOut = 3, conditions = { hover = { enabled = false }, combat = { enabled = true, alpha = 0.6 } } }
view = ns.View(def, saved)
eq(view.rest, 0.2, "a saved value wins over the default")
eq(view.fadeOut, 3, "and over the group's own value")
eq(view.conditions.hover.enabled, false, "a listed condition can be turned off")
eq(view.conditions.hover.linger, 0.4, "and keeps its values")
eq(view.conditions.combat.alpha, 0.6, "an unlisted one can be turned on")
eq(ns.View(def, { rest = 0 }).rest, 0, "a saved zero counts")

-- Effective: the same, with only the conditions that are on. This is what a group runs on.
local effective = ns.Effective(def, saved)
eq(effective.conditions.hover, nil, "a condition turned off is gone")
eq(effective.conditions.combat.alpha, 0.6, "one turned on is there")
eq(effective.conditions.health.soft, 0.05, "an untouched one stays")
group = ns.NewGroup(effective)
ns.SetCondition(group, "hover", true, 0)
eq(ns.Target(group), 0.2, "so the group ignores the condition turned off")
ns.SetCondition(group, "combat", true, 0)
eq(ns.Target(group), 0.6, "and follows the one turned on")

-- Store: records one changed value, for the group or for one of its conditions.
local db = { groups = {} }
ns.Store(db, "Bars", nil, "fadeIn", 0.3)
ns.Store(db, "Bars", "combat", "alpha", 0.5)
ns.Store(db, "Bars", "combat", "enabled", false)
eq(db.groups.Bars.fadeIn, 0.3, "group value stored")
eq(db.groups.Bars.conditions.combat.alpha, 0.5, "condition value stored")
eq(db.groups.Bars.conditions.combat.enabled, false, "beside the earlier one")

-- Hide conditions: one that is active sends the group to rest, whatever else wants it shown.
group = ns.NewGroup({
    rest = 0.1,
    conditions = { combat = {}, mounted = { hide = true, linger = 2 }, dead = { hide = true } },
})
ns.SetCondition(group, "combat", true, 0)
eq(ns.Target(group), 1, "shown by a show condition")
ns.SetCondition(group, "mounted", true, 0)
eq(ns.Target(group), 0.1, "a hide condition wins")
ns.SetCondition(group, "mounted", false, 10)
ns.Update(group, 11)
eq(ns.Target(group), 0.1, "and lingers like any other")
ns.Update(group, 12)
eq(ns.Target(group), 1, "then lets the group show again")
ns.SetCondition(group, "combat", false, 12)
ns.SetCondition(group, "dead", true, 12)
eq(ns.Target(group), 0.1, "with nothing to hide, a hide condition changes nothing")

-- View lists every built-in condition, then the group's custom ones.
view = ns.View({ name = "Bars", frames = {}, conditions = { mounted = { hide = true } } },
    { conditions = { ["[group:raid]"] = { enabled = true, alpha = 0.5 }, ["[combat,group]"] = { enabled = false } } })
eq(view.conditions.mounted.hide, true, "hide carries over")
eq(view.conditions.combat.hide, false, "and defaults to show")
eq(view.conditions.resting.enabled, false, "the newer built-ins are listed too")
eq(view.conditions["[group:raid]"].alpha, 0.5, "a custom condition is listed with its values")
eq(view.conditions["[combat,group]"].enabled, false, "on or off")
eq(view.names[#view.names - 1] .. view.names[#view.names], "[combat,group][group:raid]", "custom ones come last, in order")
eq(view.names[1], "hover", "after the built-ins")

-- Custom conditions are macro conditionals.
eq(ns.IsCustom("[group:raid]"), true, "brackets mark a custom condition")
eq(ns.IsCustom("combat"), false, "a built-in is not one")
eq(ns.CleanCondition("  [mod:shift]  "), "[mod:shift]", "trimmed")
eq(ns.CleanCondition("[mounted][swimming]"), "[mounted][swimming]", "several bracket groups are fine")
eq(ns.CleanCondition("mounted"), nil, "it has to be in brackets")
eq(ns.CleanCondition("[mounted] show"), nil, "with nothing after them")
eq(ns.CleanCondition(""), nil, "and not empty")

db = { groups = {} }
ns.Store(db, "Bars", "[group:raid]", "enabled", true)
ns.RemoveCondition(db, "Bars", "[group:raid]")
eq(db.groups.Bars.conditions["[group:raid]"], nil, "a custom condition can be removed")
ns.RemoveCondition(db, "Meter", "[group:raid]")
eq(db.groups.Meter, nil, "removing from a group with nothing saved is not an error")

-- Active: a group can be switched off without losing its settings. The starter groups begin
-- off, so installing the addon hides nothing until the player picks what to hide.
eq(ns.View({ name = "Mine", frames = {}, conditions = {} }).active, true, "a group is active unless it says otherwise")
local starterGroup = { name = "Bars", frames = {}, active = false, conditions = { hover = {} } }
eq(ns.View(starterGroup).active, false, "a starter group can begin switched off")
eq(ns.View(starterGroup, { active = true }).active, true, "and be switched on")
eq(ns.Effective(starterGroup, { active = true }).active, true, "which the running group sees")

-- ResetGroup: forgets a group's settings, but not whether it is switched on.
db = { groups = { Bars = { active = true, rest = 0.4, conditions = { hover = { alpha = 0.5 } } }, Meter = { rest = 0.2 } } }
ns.ResetGroup(db, "Bars")
eq(db.groups.Bars.rest, nil, "settings forgotten")
eq(db.groups.Bars.conditions, nil, "conditions too")
eq(db.groups.Bars.active, true, "still switched on")
ns.ResetGroup(db, "Meter")
eq(db.groups.Meter, nil, "nothing is kept for a group that was never switched")
ns.ResetGroup(db, "Gone")
eq(db.groups.Gone, nil, "a group with nothing saved is not an error")

print(("core_test: %d checks passed"):format(count))
