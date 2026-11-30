local _, ns = ...

local HOVER_INTERVAL = 0.05

local driver = CreateFrame("Frame")
local groups = {}
local enabled = true

local function find(path)
    local object = _G
    for key in path:gmatch("[^.]+") do
        object = object and object[key]
    end
    return object
end

local function announce(condition, active)
    local now = GetTime()
    for _, group in ipairs(groups) do
        ns.SetCondition(group.state, condition, active, now)
    end
end

-- Groups start fully shown so they fade to rest rather than vanish.
local function build()
    groups = {}
    for _, def in ipairs(ns.groups) do
        local group = { state = ns.NewGroup(def, 1), frames = {}, lifts = {}, hoverFrames = {} }
        for _, path in ipairs(def.frames) do
            local frame = find(path)
            if frame then
                group.frames[#group.frames + 1] = frame
            else
                print(("Wane: no frame named %s (group %s)"):format(path, def.name))
            end
        end
        for name, condition in pairs(def.conditions) do
            if ns.Lifts[name] then
                group.lifts[#group.lifts + 1] = ns.Lifts[name](condition.alpha or 1)
            end
        end
        groups[#groups + 1] = group
    end
    announce("combat", InCombatLockdown())
    announce("target", UnitExists("target"))
end

-- Some frames answer with secret values in combat, which cannot be tested.
local function yes(value)
    return not issecretvalue(value) and value
end

-- Hover is polled, not hooked: OnEnter hooks make a frame catch the mouse, which swallows
-- the tooltips of whatever sits under it.
local function hovered(group)
    local def = group.state.def
    for _, path in ipairs(def.hoverFrames or def.frames) do
        local frame = group.hoverFrames[path] or find(path)
        group.hoverFrames[path] = frame
        if frame and yes(frame:IsVisible()) and yes(frame:IsMouseOver()) then return true end
    end
    return false
end

-- The lifted alpha is secret, so it cannot be compared with the last one applied. A group is
-- redrawn when its own alpha moves, or when health or mana changed (stale).
local function apply(group, base)
    if base == group.applied and not group.stale then return end
    group.applied, group.stale = base, false
    local alpha = base
    for _, lift in ipairs(group.lifts) do
        alpha = ns.Max(alpha, lift())
    end
    for _, frame in ipairs(group.frames) do
        frame:SetAlpha(alpha)
    end
end

local function markStale()
    for _, group in ipairs(groups) do
        group.stale = #group.lifts > 0
    end
end

local sinceHover = 0
driver:SetScript("OnUpdate", function(_, elapsed)
    local now = GetTime()
    sinceHover = sinceHover + elapsed
    local poll = sinceHover >= HOVER_INTERVAL
    if poll then sinceHover = 0 end
    for _, group in ipairs(groups) do
        if poll then ns.SetCondition(group.state, "hover", hovered(group), now) end
        apply(group, (ns.Update(group.state, now)))
    end
end)

local handlers = {
    PLAYER_LOGIN = function()
        build()
        driver:Show()
    end,
    PLAYER_REGEN_DISABLED = function() announce("combat", true) end,
    PLAYER_REGEN_ENABLED = function() announce("combat", false) end,
    PLAYER_TARGET_CHANGED = function() announce("target", UnitExists("target")) end,
}
for event in pairs(handlers) do
    driver:RegisterEvent(event)
end
for _, event in ipairs(ns.LiftEvents) do
    handlers[event] = markStale
    driver:RegisterUnitEvent(event, "player")
end
driver:SetScript("OnEvent", function(_, event) handlers[event]() end)
driver:Hide()

SLASH_WANE1 = "/wane"
SlashCmdList.WANE = function()
    enabled = not enabled
    if enabled then
        build()
    else
        for _, group in ipairs(groups) do
            for _, frame in ipairs(group.frames) do
                frame:SetAlpha(1)
            end
        end
    end
    driver:SetShown(enabled)
    print("Wane: " .. (enabled and "on" or "off"))
end
