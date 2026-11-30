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

-- def.conditions maps a condition name to { alpha = 1, linger = 0 }.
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

function ns.Target(group)
    local target
    for name in pairs(group.active) do
        local alpha = group.def.conditions[name].alpha or 1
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
