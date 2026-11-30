local _, ns = ...

local HOVER_INTERVAL = 0.05
local PREVIEW_HOLD = 0.8

local driver = CreateFrame("Frame")
local groups = {} -- in Config.lua order, and by name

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

local function makeGroup(def, alpha, reportMissing)
    local view = ns.Effective(def, WaneDB.groups[def.name])
    -- A preview shows the group as far as it ever shows.
    local peak
    for _, condition in pairs(view.conditions) do
        peak = math.max(peak or 0, condition.alpha)
    end
    view.conditions.preview = { alpha = peak or 1 }

    local group = { def = def, state = ns.NewGroup(view, alpha), frames = {}, lifts = {}, hoverFrames = {}, steps = {} }
    for _, path in ipairs(def.frames) do
        local frame = find(path)
        if frame then
            group.frames[#group.frames + 1] = frame
        elseif reportMissing then
            print(("Wane: no frame named %s (group %s)"):format(path, def.name))
        end
    end
    for name, condition in pairs(view.conditions) do
        if ns.Lifts[name] then
            group.lifts[#group.lifts + 1] = ns.Lifts[name](condition)
        end
    end
    local now = GetTime()
    ns.SetCondition(group.state, "combat", InCombatLockdown(), now)
    ns.SetCondition(group.state, "target", UnitExists("target"), now)
    return group
end

-- Groups start fully shown so they fade to rest rather than vanish.
local function build(reportMissing)
    groups = {}
    for index, def in ipairs(ns.groups) do
        local group = makeGroup(def, 1, reportMissing)
        groups[index], groups[def.name] = group, group
    end
end

-- Some frames answer with secret values in combat, which cannot be tested.
local function yes(value)
    return not issecretvalue(value) and value
end

-- Hover is polled, not hooked: OnEnter hooks make a frame catch the mouse, which swallows
-- the tooltips of whatever sits under it.
local function hovered(group)
    for _, path in ipairs(group.def.hoverFrames or group.def.frames) do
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
        while group.steps[1] and now >= group.steps[1].at do
            ns.SetCondition(group.state, "preview", table.remove(group.steps, 1).active, now)
        end
        if poll then ns.SetCondition(group.state, "hover", hovered(group), now) end
        apply(group, (ns.Update(group.state, now)))
    end
end)

function ns.DB()
    return WaneDB
end

function ns.IsEnabled()
    return WaneDB.enabled ~= false
end

function ns.SetEnabled(enabled)
    WaneDB.enabled = enabled
    build()
    if not enabled then
        for _, group in ipairs(groups) do
            for _, frame in ipairs(group.frames) do
                frame:SetAlpha(1)
            end
        end
    end
    driver:SetShown(enabled)
end

function ns.GroupView(name)
    return ns.View(groups[name].def, WaneDB.groups[name])
end

function ns.GroupFrames(name)
    return groups[name].frames
end

-- Shows the group, holds, and lets it go, so a changed setting can be seen.
function ns.Preview(name)
    local group, now = groups[name], GetTime()
    group.steps = {
        { at = now, active = true },
        { at = now + group.state.def.fadeIn + PREVIEW_HOLD, active = false },
    }
end

-- Remakes a group from its saved settings, carrying on from the alpha it is at.
function ns.Commit(name)
    local old = groups[name]
    local group = makeGroup(old.def, old.state.alpha)
    group.stale = true
    groups[name] = group
    for index, other in ipairs(groups) do
        if other == old then groups[index] = group end
    end
    ns.Preview(name)
end

function ns.Reset(name)
    WaneDB.groups[name] = nil
    ns.Commit(name)
end

local handlers = {
    PLAYER_LOGIN = function()
        WaneDB = WaneDB or {}
        WaneDB.groups = WaneDB.groups or {}
        build(true)
        driver:SetShown(ns.IsEnabled())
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
SlashCmdList.WANE = function(text)
    local word = text:lower():match("%S+")
    if not word then
        ns.ToggleWindow()
    elseif word == "on" or word == "off" then
        ns.SetEnabled(word == "on")
        print("Wane: " .. word)
    else
        print("Wane: /wane opens the settings. /wane on and /wane off switch it.")
    end
end
