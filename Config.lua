local _, ns = ...

--[[
    Each group fades as one.
    active:      false for all of these, so installing the addon hides nothing. The player
                 switches on the groups they want. A group made in game starts active.
    frames:      what to fade. A name, or a dotted path to a child (Frame.Child).
    hoverFrames: where the mouse counts as over the group, if not the frames themselves.
                 These may not exist yet at login.
    conditions:  each takes { alpha = 1, linger = 0, hide = false }. With hide, the group goes
                 to rest while the condition holds, whatever else would show it.
                 The names are in Core.lua (ns.ConditionNames); a macro conditional such as
                 ["[group:raid]"] is a condition too.
                 health, mana (shown while not full) take { alpha = 1, soft = 0 }. They cannot
                 linger or hide; soft fades the group out over that last share of the bar
                 (see Secret.lua).
    Optional:    rest, fadeIn, fadeOut, easeIn, easeOut (see Core.lua).
]]
ns.groups = {
    {
        name = "Bars",
        active = false,
        frames = {
            "MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft",
            "MultiBar5", "MultiBar6", "MultiBar7", "PetActionBar", "StanceBar",
        },
        conditions = {
            hover = { linger = 0.4 },
            combat = { linger = 1.5 },
        },
    },
    {
        name = "Player",
        active = false,
        frames = { "PlayerFrame" },
        conditions = {
            hover = { linger = 0.4 },
            combat = { linger = 1.5 },
            target = {},
            health = { soft = 0.01 },
            mana = { soft = 0.01 },
        },
    },
    {
        name = "Resource",
        active = false,
        frames = { "PersonalResourceDisplayFrame" },
        hoverFrames = { "PersonalResourceDisplayFrame", "PersonalResourceDisplayFrame.AlternatePowerBar" },
        conditions = {
            hover = { alpha = 0.7, linger = 0.4 },
            combat = { alpha = 0.7, linger = 1.5 },
        },
    },
    {
        name = "Meter",
        active = false,
        frames = { "DamageMeter" },
        -- The session windows are made on demand, and DamageMeter itself is only their anchor.
        hoverFrames = { "DamageMeterSessionWindow1", "DamageMeterSessionWindow2", "DamageMeterSessionWindow3" },
        conditions = {
            hover = { linger = 0.4 },
            combat = { linger = 1.5 },
        },
    },
    {
        name = "XP/Rep Bars",
        active = false,
        -- The bars' own containers cannot be faded (see Known.lua), so their parent is.
        frames = { "StatusTrackingBarManager" },
        hoverFrames = { "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer" },
        conditions = {
            hover = { linger = 0.4 },
        },
    },
    {
        name = "Bags/Menu",
        active = false,
        frames = { "BagsBar", "MicroMenuContainer" },
        conditions = {
            hover = { linger = 0.4 },
        },
    },
    {
        name = "Objective Tracker",
        active = false,
        frames = { "ObjectiveTrackerFrame" },
        conditions = {
            hover = { linger = 0.4 },
        },
    },
}
