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

print(("core_test: %d checks passed"):format(count))
