local _, ns = ...

-- The dot that shows whether the target is in range (Range.lua), and the panel that sets it up.

local INTERVAL = 0.1
local COLORS = {
    near = { 0.3, 0.9, 0.4 },
    far = { 0.9, 0.25, 0.25 },
    unknown = { 0.6, 0.6, 0.6 },
}
local KINDS = { "hostile", "friendly" }

local holder, dot, panel, settings, class
local controls = {}

local function kind()
    if not settings.combat and InCombatLockdown() then return end
    if not UnitExists("target") or UnitIsDeadOrGhost("target") then return end
    if UnitCanAttack("player", "target") then return "hostile" end
    if UnitCanAssist("player", "target") then return "friendly" end
end

local function inRange(spell)
    return C_Spell.IsSpellInRange(spell, "target")
end

local function arranging()
    return panel ~= nil and panel:IsVisible()
end

local function draw()
    -- While it is being set up the dot is always there, to be seen and dragged.
    local state = ns.RangeState(settings, class, kind(), inRange) or arranging() and "unknown"
    dot:SetShown(state and true or false)
    if state then dot:SetVertexColor(unpack(COLORS[state])) end
end

local function build()
    holder = CreateFrame("Frame", nil, UIParent)
    holder:SetFrameStrata("HIGH")
    holder:SetMovable(true)
    holder:RegisterForDrag("LeftButton")
    holder:SetScript("OnDragStart", holder.StartMoving)
    holder:SetScript("OnDragStop", function()
        holder:StopMovingOrSizing()
        local x, y = holder:GetCenter()
        local centerX, centerY = UIParent:GetCenter()
        settings.x, settings.y = x - centerX, y - centerY
        ns.RefreshRange()
    end)
    dot = holder:CreateTexture(nil, "ARTWORK")
    dot:SetAllPoints()
    dot:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask") -- a plain white disc

    local since = 0
    holder:SetScript("OnUpdate", function(_, elapsed)
        since = since + elapsed
        if since < INTERVAL then return end
        since = 0
        draw()
    end)
end

-- Called at login, and after anything that changes whether or how the dot is shown.
function ns.RefreshRange()
    settings = ns.RangeSettings(ns.DB())
    class = select(2, UnitClass("player"))
    if not holder then build() end
    holder:SetSize(settings.size, settings.size)
    holder:ClearAllPoints()
    holder:SetPoint("CENTER", UIParent, "CENTER", settings.x, settings.y)
    -- The mouse is only caught while the dot is being placed, so it never blocks a click.
    holder:EnableMouse(arranging())
    holder:SetShown(settings.enabled and ns.IsEnabled())
    draw()
end

local function refreshPanel()
    controls.message:SetText("")
    controls.enabled.Set(settings.enabled)
    controls.combat.Set(settings.combat)
    controls.size.Set(settings.size)
    for _, name in ipairs(KINDS) do
        local default = ns.DefaultRangeSpell(class, name)
        controls[name].Set(settings[name])
        controls[name .. "Spell"]:SetText(ns.OwnRangeSpell(settings, class, name) or "")
        controls[name .. "Default"]:SetText(default and "default: " .. default or "no default")
    end
end

local function buildPanel(anchor)
    local widgets = ns.Widgets
    panel = CreateFrame("Frame", nil, anchor)
    panel:SetSize(420, 262)
    panel:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 6, 0)
    panel:EnableMouse(true)
    ns.Fill(panel, "BACKGROUND", 0.05, 0.05, 0.06, 0.96)
    ns.Outline(panel, 1, 1, 1, 0.12)
    panel:Hide()
    panel:SetScript("OnShow", function()
        ns.RefreshRange()
        refreshPanel()
    end)
    panel:SetScript("OnHide", ns.RefreshRange)

    local function set(key)
        return function(value)
            settings[key] = value
            ns.RefreshRange()
        end
    end
    local function row(name, text, y)
        controls[name] = widgets.check(panel, set(name))
        controls[name]:SetPoint("TOPLEFT", 14, y)
        widgets.label(panel, "GameFontHighlightSmall", text):SetPoint("LEFT", controls[name], "RIGHT", 8, 0)
    end

    widgets.label(panel, "GameFontNormalLarge", "Range indicator"):SetPoint("TOPLEFT", 14, -14)
    widgets.button(panel, "Close", 60, function() panel:Hide() end):SetPoint("TOPRIGHT", -12, -10)
    row("enabled", "Show a dot: green when the target is in range, red when not", -46)

    widgets.label(panel, "GameFontDisableSmall", "MEASURED BY THE RANGE OF A SPELL"):SetPoint("TOPLEFT", 14, -78)
    for index, name in ipairs(KINDS) do
        local y = -70 - index * 28
        row(name, name == "hostile" and "Hostile targets" or "Friendly targets", y)
        local box = widgets.input(panel, 140, function(text)
            ns.SetRangeSpell(settings, class, name, text)
            local spell = ns.OwnRangeSpell(settings, class, name)
            refreshPanel()
            if spell and not C_Spell.GetSpellName(spell) then
                controls.message:SetText(("This character knows no spell called %s."):format(spell))
            end
        end)
        box:SetPoint("TOPLEFT", 140, y + 3)
        controls[name .. "Spell"] = box
        controls[name .. "Default"] = widgets.label(panel, "GameFontDisableSmall")
        controls[name .. "Default"]:SetPoint("LEFT", box, "RIGHT", 8, 0)
    end

    controls.size = widgets.slider(panel, "Size", 126, 6, 48, 1, function(value) return ("%d"):format(value) end, set("size"), 140)
    controls.size:SetPoint("TOPLEFT", 14, -158)
    row("combat", "Show in combat", -186)
    widgets.label(panel, "GameFontDisableSmall", "Drag the dot to move it while this is open.")
        :SetPoint("BOTTOMLEFT", 14, 44)
    widgets.button(panel, "Reset position", 110, function()
        settings.x, settings.y = nil, nil
        ns.RefreshRange()
    end):SetPoint("BOTTOMLEFT", 14, 14)
    controls.message = widgets.label(panel, "GameFontHighlightSmall")
    controls.message:SetPoint("BOTTOMLEFT", 134, 19)
    controls.message:SetTextColor(1, 0.5, 0.45)
end

-- anchor is the settings window, which the panel sits beside and closes with.
function ns.ToggleRangePanel(anchor)
    if not panel then buildPanel(anchor) end
    panel:SetShown(not panel:IsShown())
end
