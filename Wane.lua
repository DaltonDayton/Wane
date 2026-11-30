local _, ns = ...

local HOVER_INTERVAL = 0.05

local driver = CreateFrame("Frame")
local groups = {}
local enabled = true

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
        local frames = {}
        for _, name in ipairs(def.frames) do
            if _G[name] then
                frames[#frames + 1] = _G[name]
            else
                print(("Wane: no frame named %s (group %s)"):format(name, def.name))
            end
        end
        groups[#groups + 1] = { state = ns.NewGroup(def, 1), frames = frames }
    end
    announce("combat", InCombatLockdown())
end

-- Hover is polled, not hooked: OnEnter hooks make a frame catch the mouse, which swallows
-- the tooltips of whatever sits under it.
local function hovered(frames)
    for _, frame in ipairs(frames) do
        if frame:IsVisible() and frame:IsMouseOver() then return true end
    end
    return false
end

local function apply(group, alpha)
    if alpha == group.applied then return end
    group.applied = alpha
    for _, frame in ipairs(group.frames) do
        frame:SetAlpha(alpha)
    end
end

local sinceHover = 0
driver:SetScript("OnUpdate", function(_, elapsed)
    local now = GetTime()
    sinceHover = sinceHover + elapsed
    local poll = sinceHover >= HOVER_INTERVAL
    if poll then sinceHover = 0 end
    for _, group in ipairs(groups) do
        if poll then ns.SetCondition(group.state, "hover", hovered(group.frames), now) end
        apply(group, (ns.Update(group.state, now)))
    end
end)

driver:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        build()
        driver:Show()
    else
        announce("combat", event == "PLAYER_REGEN_DISABLED")
    end
end)
driver:RegisterEvent("PLAYER_LOGIN")
driver:RegisterEvent("PLAYER_REGEN_DISABLED")
driver:RegisterEvent("PLAYER_REGEN_ENABLED")
driver:Hide()

SLASH_WANE1 = "/wane"
SlashCmdList.WANE = function()
    enabled = not enabled
    if enabled then
        build()
    else
        for _, group in ipairs(groups) do apply(group, 1) end
    end
    driver:SetShown(enabled)
    print("Wane: " .. (enabled and "on" or "off"))
end
