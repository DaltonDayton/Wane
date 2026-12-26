local _, ns = ...

-- Choosing a frame by pointing at it. A full-screen overlay takes the clicks, and what is
-- under the cursor is found by asking every frame, since the overlay is all the client itself
-- would report there.

local SCAN_INTERVAL = 0.1
local HINT = "Scroll up for the frame around it.    Right-click or Escape to cancel."

local overlay, marker, taken, done
local banner = {} -- title, status and hint lines
local base, chain, index = nil, {}, 1

local function yes(value)
    return not issecretvalue(value) and value
end

-- A frame some group already holds is outlined in red and cannot be added.
local function holderOf(step)
    return step and ns.FrameGroup(ns.DB(), ns.groups, step.path)
end

local function show()
    local step = chain[index]
    local holder = holderOf(step)
    marker:SetShown(step ~= nil and not holder)
    taken:SetShown(holder ~= nil)
    if not step then
        banner.title:SetText("Point at part of the interface")
        banner.status:SetText("")
    else
        local outline = holder and taken or marker
        outline:ClearAllPoints()
        outline:SetAllPoints(step.frame)
        banner.title:SetText(step.path)
        if holder then
            banner.status:SetText("Already in the group " .. holder)
            banner.status:SetTextColor(1, 0.5, 0.45)
        else
            local standIn = ns.StandIns[step.path]
            banner.status:SetText("Click to add " .. (standIn and standIn.label or "it"))
            banner.status:SetTextColor(1, 1, 1)
        end
    end
end

-- Nameplates and what hangs off them are restricted: the client refuses to measure them, and
-- they could not be faded from here anyway. The pcall covers any the check does not know of.
local function measure(frame)
    return yes(frame:IsVisible()) and yes(frame:IsMouseOver())
end

local function isUnderCursor(frame)
    if frame:IsForbidden() or frame:IsAnchoringRestricted() then return false end
    local measured, over = pcall(measure, frame)
    return measured and over
end

-- The overlay and marker have no saveable path, so ns.Smallest passes over them unasked.
local function scan()
    local under = {}
    local frame = EnumerateFrames()
    while frame do
        if isUnderCursor(frame) then under[#under + 1] = frame end
        frame = EnumerateFrames(frame)
    end
    local found = ns.Smallest(under, _G)
    if found ~= base then
        base, index = found, 1
        chain = found and ns.Chain(found, _G) or {}
    end
    show()
end

-- Ends the pick, with the chosen path or nil. Hiding the overlay comes back through here
-- (OnHide), so done is cleared first.
local function finish(path)
    local callback = done
    done = nil
    overlay:Hide()
    callback(path)
end

local function build()
    local accent = ns.Accent
    overlay = CreateFrame("Frame", "WanePicker", UIParent)
    -- Escape hides the frames listed here, which works in combat, where key handling of our own
    -- could not be switched on and off.
    table.insert(UISpecialFrames, "WanePicker")
    overlay:SetAllPoints(UIParent)
    overlay:SetFrameStrata("TOOLTIP")
    overlay:EnableMouse(true)
    overlay:EnableMouseWheel(true)

    marker = CreateFrame("Frame", nil, overlay)
    ns.Fill(marker, "BACKGROUND", accent[1], accent[2], accent[3], 0.2)
    ns.Outline(marker, accent[1], accent[2], accent[3], 1)
    taken = CreateFrame("Frame", nil, overlay)
    ns.Fill(taken, "BACKGROUND", 0.9, 0.3, 0.25, 0.2)
    ns.Outline(taken, 0.9, 0.3, 0.25, 1)

    local plate = CreateFrame("Frame", nil, overlay)
    plate:SetSize(560, 92)
    plate:SetPoint("TOP", 0, -120)
    ns.Fill(plate, "BACKGROUND", 0.05, 0.05, 0.06, 0.96)
    ns.Outline(plate, 1, 1, 1, 0.12)
    banner.title = plate:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    banner.title:SetPoint("TOP", 0, -14)
    banner.status = plate:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    banner.status:SetPoint("TOP", banner.title, "BOTTOM", 0, -8)
    banner.hint = plate:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    banner.hint:SetPoint("BOTTOM", 0, 12)
    banner.hint:SetText(HINT)

    local since = 0
    overlay:SetScript("OnUpdate", function(_, elapsed)
        since = since + elapsed
        if since >= SCAN_INTERVAL then
            since = 0
            scan()
        end
    end)
    overlay:SetScript("OnMouseWheel", function(_, delta)
        index = math.max(1, math.min(#chain, index + delta))
        show()
    end)
    overlay:SetScript("OnMouseDown", function(_, mouseButton)
        local step = mouseButton == "LeftButton" and chain[index]
        if mouseButton == "LeftButton" and (not step or holderOf(step)) then return end
        finish(step and step.path)
    end)
    overlay:SetScript("OnHide", function()
        if done then finish(nil) end
    end)
end

-- callback gets the chosen frame's path, or nil if the player backed out.
function ns.PickFrame(callback)
    if not overlay then build() end
    done, base, chain, index = callback, nil, {}, 1
    overlay:Show()
end
