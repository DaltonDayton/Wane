local _, ns = ...

-- Each group fades as one. Optional per group: rest, fadeIn, fadeOut, easeIn, easeOut (see Core.lua).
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
}
