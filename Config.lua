local _, ns = ...

--[[
    Each group fades as one.
    frames:      what to fade. A name, or a dotted path to a child (Frame.Child).
    hoverFrames: where the mouse counts as over the group, if not the frames themselves.
                 These may not exist yet at login.
    conditions:  hover, combat, target take { alpha = 1, linger = 0 }.
                 health, mana (shown while not full) take { alpha = 1, soft = 0 }. They cannot
                 linger; soft fades the group out over that last share of the bar (see Secret.lua).
    Optional:    rest, fadeIn, fadeOut, easeIn, easeOut (see Core.lua).
]]
ns.groups = {
    {
        name = "Bars",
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
        frames = { "PersonalResourceDisplayFrame" },
        hoverFrames = { "PersonalResourceDisplayFrame", "PersonalResourceDisplayFrame.AlternatePowerBar" },
        conditions = {
            hover = { alpha = 0.7, linger = 0.4 },
            combat = { alpha = 0.7, linger = 1.5 },
        },
    },
    {
        name = "Meter",
        frames = { "DamageMeter" },
        -- The session windows are made on demand, and DamageMeter itself is only their anchor.
        hoverFrames = { "DamageMeterSessionWindow1", "DamageMeterSessionWindow2", "DamageMeterSessionWindow3" },
        conditions = {
            hover = { linger = 0.4 },
            combat = { linger = 1.5 },
        },
    },
}
