local _, ns = ...

local HOVER_INTERVAL = 0.05
local CHECK_INTERVAL = 0.1
local MISSING_INTERVAL = 1
local PREVIEW_HOLD = 0.8

local driver = CreateFrame("Frame")
local groups = {} -- the active ones in order, and all of them by name

-- The frame a path names, or nil. A typed path can name any global: a string, a font, a function.
local function find(path)
    local object = _G
    for key in path:gmatch("[^.]+") do
        if type(object) ~= "table" then return nil end
        object = object[key]
    end
    if type(object) == "table" and type(object.SetAlpha) == "function" and type(object.IsMouseOver) == "function" then
        return object
    end
end

-- The conditions this file reports itself: hover by polling, the others from events.
ns.Announced = { hover = true, combat = true, target = true }

local function announce(condition, active)
    assert(ns.Announced[condition], condition)
    local now = GetTime()
    for _, group in ipairs(groups) do
        ns.SetCondition(group.state, condition, active, now)
    end
end

local function makeGroup(def, alpha)
    local view = ns.Effective(def, WaneDB.groups[def.name])
    -- A preview shows the group as far as it ever shows.
    local peak
    for _, condition in pairs(view.conditions) do
        if not condition.hide then peak = math.max(peak or 0, condition.alpha) end
    end
    view.conditions.preview = { alpha = peak or 1 }

    local group = {
        def = def, state = ns.NewGroup(view, alpha), stale = true,
        frames = {}, missing = {}, lifts = {}, checks = {}, hoverFrames = {}, steps = {},
    }
    for _, path in ipairs(def.frames) do
        local frame = find(path)
        if frame then
            group.frames[#group.frames + 1] = frame
        else
            group.missing[#group.missing + 1] = path
        end
    end
    for name, condition in pairs(view.conditions) do
        if ns.Lifts[name] then
            group.lifts[#group.lifts + 1] = ns.Lifts[name](condition)
            group.live = group.live or condition.soft > 0
        end
        group.checks[name] = ns.Check(name)
    end
    local now = GetTime()
    ns.SetCondition(group.state, "combat", InCombatLockdown(), now)
    ns.SetCondition(group.state, "target", UnitExists("target"), now)
    return group
end

-- Remakes every group from the saved settings. A group carries on from the alpha it was at
-- (renamed maps a new name to the old one), a new or newly active one starts fully shown so it
-- fades to rest rather than vanish, and a frame no active group holds any more is shown again.
function ns.Rebuild(renamed)
    local old, held = groups, {}
    groups = {}
    for _, def in ipairs(ns.Defs(WaneDB, ns.groups)) do
        local before = old[renamed and renamed[def.name] or def.name]
        local wasRunning = before and before.state.def.active
        local group = makeGroup(def, wasRunning and before.state.alpha or 1)
        -- Every group can be looked up by name; only the active ones are in the list and run.
        groups[def.name] = group
        if group.state.def.active then
            groups[#groups + 1] = group
            for _, frame in ipairs(group.frames) do held[frame] = true end
        end
    end
    for _, group in ipairs(old) do
        for _, frame in ipairs(group.frames) do
            if not held[frame] then frame:SetAlpha(1) end
        end
    end
end

-- A frame from an addon that loads on demand does not exist at login.
local function findMissing(group)
    for index = #group.missing, 1, -1 do
        local frame = find(group.missing[index])
        if frame then
            table.remove(group.missing, index)
            group.frames[#group.frames + 1] = frame
            group.stale = true
        end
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
-- redrawn when its own alpha moves, or when health or mana changed (stale). A softened group is
-- redrawn every frame (live): the events come in steps, further apart than the bar itself
-- moves, and a fade that follows them is visibly choppy.
local function apply(group, base)
    if base == group.applied and not group.stale and not group.live then return end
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

local sinceHover, sinceMissing, sinceCheck = 0, 0, 0
driver:SetScript("OnUpdate", function(_, elapsed)
    local now = GetTime()
    sinceHover, sinceMissing, sinceCheck = sinceHover + elapsed, sinceMissing + elapsed, sinceCheck + elapsed
    local poll, look, ask = sinceHover >= HOVER_INTERVAL, sinceMissing >= MISSING_INTERVAL, sinceCheck >= CHECK_INTERVAL
    if poll then sinceHover = 0 end
    if look then sinceMissing = 0 end
    if ask then sinceCheck = 0 end
    for _, group in ipairs(groups) do
        if look then findMissing(group) end
        if ask then
            for name, check in pairs(group.checks) do
                ns.SetCondition(group.state, name, check(), now)
            end
        end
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
    for _, group in ipairs(groups) do
        for _, frame in ipairs(group.frames) do
            frame:SetAlpha(1)
        end
    end
    groups = {}
    ns.Rebuild()
    driver:SetShown(enabled)
    ns.RefreshRange()
end

function ns.GroupView(name)
    return ns.View(groups[name].def, WaneDB.groups[name])
end

function ns.GroupFrames(name)
    return groups[name].frames
end

ns.Find = find

-- Shows the group, holds, and lets it go, so a changed setting can be seen.
function ns.Preview(name)
    local group, now = groups[name], GetTime()
    group.steps = {
        { at = now, active = true },
        { at = now + group.state.def.fadeIn + PREVIEW_HOLD, active = false },
    }
end

-- After a changed setting: remakes the groups and shows the changed one.
function ns.Commit(name)
    ns.Rebuild()
    ns.Preview(name)
end

function ns.Reset(name)
    ns.ResetGroup(WaneDB, name)
    ns.Commit(name)
end

local handlers = {
    PLAYER_LOGIN = function()
        -- Nothing is hidden on a new install, so the player has to be told where to begin.
        if not WaneDB then
            print("Wane is installed. Type /wane or click its minimap button to choose what to hide.")
        end
        WaneDB = WaneDB or {}
        WaneDB.groups = WaneDB.groups or {}
        WaneDB.minimap = WaneDB.minimap or {}
        -- Groups saved before a frame was known to need a stand-in (Known.lua) are put right.
        for _, def in ipairs(WaneDB.defs or {}) do ns.Normalize(def) end
        ns.AddMinimapButton()
        ns.Rebuild()
        driver:SetShown(ns.IsEnabled())
        ns.RefreshRange()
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
