local _, ns = ...

--[[
    Frames that must not be faded themselves, and what to fade in their place.

    The experience and reputation bars each sit in a container, and the client reads a
    container's own alpha as state: at 0 it takes the container for hidden and swaps the bar
    inside without its fade, which leaves the other container waiting for a fade that never
    ends. Turning on a second bar then shows an empty frame. Their shared parent has no such
    meaning, so that is faded, and the containers only say where the mouse counts.
]]
local trackingBars = {
    frame = "StatusTrackingBarManager",
    hover = { "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer" },
    label = "the experience and reputation bars",
}

ns.StandIns = {
    MainStatusTrackingBarContainer = trackingBars,
    SecondaryStatusTrackingBarContainer = trackingBars,
}
