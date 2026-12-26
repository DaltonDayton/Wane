local _, ns = ...

-- Fade times are for a full 0 to 1 swing; a partial swing takes a matching part of it.
local DEFAULTS = {
    rest = 0,
    fadeIn = 0.2,
    fadeOut = 0.5,
    easeIn = "outCubic",
    easeOut = "inOutSine",
}

ns.Easings = {
    linear = function(t) return t end,
    inCubic = function(t) return t ^ 3 end,
    outCubic = function(t) return 1 - (1 - t) ^ 3 end,
    inOutSine = function(t) return (1 - math.cos(math.pi * t)) / 2 end,
}

-- def.conditions maps a condition name to { alpha = 1, linger = 0, hide = false }.
-- alpha is where the group starts; pass 1 to fade out from a fully shown interface.
function ns.NewGroup(def, alpha)
    def = setmetatable(def, { __index = DEFAULTS })
    assert(ns.Easings[def.easeIn], "unknown easing: " .. tostring(def.easeIn))
    assert(ns.Easings[def.easeOut], "unknown easing: " .. tostring(def.easeOut))
    alpha = alpha or def.rest
    return {
        def = def,
        active = {},
        expires = {}, -- ended conditions still counting, by the time they stop
        alpha = alpha,
        from = alpha,
        to = alpha,
        start = 0,
        duration = 0,
        ease = ns.Easings.linear,
    }
end

-- Conditions are announced to every group, so one a group does not list is not an error.
function ns.SetCondition(group, name, active, now)
    local condition = group.def.conditions[name]
    if not condition then return end
    if active then
        group.active[name] = true
        group.expires[name] = nil
    elseif group.active[name] and (condition.linger or 0) > 0 then
        group.expires[name] = group.expires[name] or now + condition.linger
    else
        group.active[name] = nil
    end
end

-- The highest alpha among the active conditions, unless one of them hides the group.
function ns.Target(group)
    local target
    for name in pairs(group.active) do
        local condition = group.def.conditions[name]
        if condition.hide then return group.def.rest end
        local alpha = condition.alpha or 1
        if not target or alpha > target then target = alpha end
    end
    return target or group.def.rest
end

-- Returns the alpha for now, and whether the group needs another update soon.
function ns.Update(group, now)
    for name, at in pairs(group.expires) do
        if now >= at then
            group.expires[name] = nil
            group.active[name] = nil
        end
    end

    local def, target = group.def, ns.Target(group)
    if target ~= group.to then
        local rising = target > group.alpha
        group.from, group.to, group.start = group.alpha, target, now
        group.duration = (rising and def.fadeIn or def.fadeOut) * math.abs(target - group.alpha)
        group.ease = ns.Easings[rising and def.easeIn or def.easeOut]
    end

    local fading = now - group.start < group.duration
    if fading then
        local t = (now - group.start) / group.duration
        group.alpha = group.from + (group.to - group.from) * group.ease(t)
    else
        group.alpha = group.to
    end
    return group.alpha, fading or next(group.expires) ~= nil
end

-- Settings: what the player changed is saved apart from the definitions in Config.lua,
-- and laid over them when a group is made.

-- The built-in conditions, in the order they are shown, each with its label in the window.
-- This is the one list of them. Each also needs something that reports it: an event or the
-- hover poll (Wane.lua), ns.Lifts (Secret.lua) or ns.Checks (Conditions.lua). The smoke test
-- fails for a name with nothing behind it, and for a lift or check that is not listed here.
local CONDITIONS = {
    { "hover", "Mouse over" },
    { "combat", "In combat" },
    { "target", "Have a target" },
    { "health", "Health not full" },
    { "mana", "Mana not full" },
    { "mounted", "Mounted" },
    { "instance", "In a dungeon or raid" },
    { "group", "In a group" },
    { "resting", "In a city or inn" },
    { "casting", "Casting" },
    { "dead", "Dead" },
    { "pet", "Have a pet" },
    { "modifier", "Modifier key held" },
}
ns.ConditionNames, ns.ConditionLabels = {}, {}
for index, condition in ipairs(CONDITIONS) do
    ns.ConditionNames[index] = condition[1]
    ns.ConditionLabels[condition[1]] = condition[2]
end

-- A custom condition is a macro conditional, and is known by its own text.
function ns.IsCustom(name)
    return name:sub(1, 1) == "["
end

-- The text as stored, or nil if it is not one or more bracket groups and nothing else.
function ns.CleanCondition(text)
    text = text:gsub("^%s+", ""):gsub("%s+$", "")
    if text:find("^%[") and text:gsub("%b[]", ""):find("^%s*$") then return text end
end

local function pick(...)
    for i = 1, select("#", ...) do
        local value = select(i, ...)
        if value ~= nil then return value end
    end
end

-- A group's settings in full: every condition is listed, on or off, so all of them can be shown.
-- view.names has them in the order they are shown: the built-in ones, then the group's custom
-- ones. The order never depends on what is on, so a condition is always in the same place.
function ns.View(def, saved)
    saved = saved or {}
    local view = { name = def.name, frames = def.frames, hoverFrames = def.hoverFrames, conditions = {}, names = {} }
    for key, default in pairs(DEFAULTS) do
        view[key] = pick(saved[key], rawget(def, key), default)
    end
    -- A group that is not active is left alone entirely, settings and all.
    view.active = pick(saved.active, def.active, true)

    local custom, seen = {}, {}
    for _, conditions in ipairs({ def.conditions, saved.conditions or {} }) do
        for name in pairs(conditions) do
            if ns.IsCustom(name) and not seen[name] then
                seen[name] = true
                custom[#custom + 1] = name
            end
        end
    end
    table.sort(custom)
    for _, names in ipairs({ ns.ConditionNames, custom }) do
        for _, name in ipairs(names) do view.names[#view.names + 1] = name end
    end

    for _, name in ipairs(view.names) do
        local base = def.conditions[name] or {}
        local over = saved.conditions and saved.conditions[name] or {}
        view.conditions[name] = {
            enabled = pick(over.enabled, def.conditions[name] ~= nil),
            alpha = pick(over.alpha, base.alpha, 1),
            linger = pick(over.linger, base.linger, 0),
            soft = pick(over.soft, base.soft, 0),
            hide = pick(over.hide, base.hide, false),
        }
    end
    return view
end

-- The view a group runs on: only the conditions that are on.
function ns.Effective(def, saved)
    local view = ns.View(def, saved)
    for name, condition in pairs(view.conditions) do
        if not condition.enabled then view.conditions[name] = nil end
    end
    return view
end

-- condition is nil for a value of the group itself.
function ns.Store(db, group, condition, key, value)
    local target = db.groups[group] or {}
    db.groups[group] = target
    if condition then
        target.conditions = target.conditions or {}
        target.conditions[condition] = target.conditions[condition] or {}
        target = target.conditions[condition]
    end
    target[key] = value
end

function ns.RemoveCondition(db, group, condition)
    local conditions = db.groups[group] and db.groups[group].conditions
    if conditions then conditions[condition] = nil end
end

-- Forgets what was changed about a group, but not whether it is switched on: resetting the
-- fade settings of a group in use should not make it stop working.
function ns.ResetGroup(db, group)
    local active = db.groups[group] and db.groups[group].active
    db.groups[group] = active ~= nil and { active = active } or nil
end
