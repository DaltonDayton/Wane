local _, ns = ...

local ACCENT = { 0.38, 0.72, 0.92 }
local COMMIT_DELAY = 0.25 -- a dragged slider changes many times; the groups are remade once it rests
local PANE_X = 186        -- left edge of the settings, right of the group list
local PANE_WIDTH = 600    -- at the window's narrowest; the controls of a condition row need it all
local MIN_WIDTH, MIN_HEIGHT = PANE_X + PANE_WIDTH + 12, 410
local ROW_HEIGHT = 24
local CONDITION_HEIGHT = 26

local LABELS = {
    hover = "Mouse over",
    combat = "In combat",
    target = "Have a target",
    health = "Health not full",
    mana = "Mana not full",
    mounted = "Mounted",
    instance = "In a dungeon or raid",
    group = "In a group",
    resting = "In a city or inn",
    casting = "Casting",
    dead = "Dead",
    pet = "Have a pet",
    modifier = "Modifier key held",
}
local EASINGS = { "linear", "inCubic", "outCubic", "inOutSine" }
local EASING_LABELS = { linear = "Even", inCubic = "Slow start", outCubic = "Slow finish", inOutSine = "Smooth" }

local window, selected, commitAt
local tab = "fade"
local loading = false -- set while the controls are filled, which is not the player changing them
local controls = { tabs = {}, panes = {} }
local groupButtons, frameRows, conditionRows, highlights = {}, {}, {}, {}
local refresh

local function percent(value) return ("%.0f%%"):format(value * 100) end
local function seconds(value) return ("%.2fs"):format(value) end
-- Why something typed in the window was refused, shown in the window until the next change.
local function say(text) controls.message:SetText((text:gsub("^%l", string.upper))) end

local function fill(frame, layer, r, g, b, a)
    local texture = frame:CreateTexture(nil, layer)
    texture:SetAllPoints()
    texture:SetColorTexture(r, g, b, a)
    return texture
end

local function outline(frame, r, g, b, a)
    for _, edge in ipairs({
        { "TOPLEFT", "TOPRIGHT", nil, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 },
        { "TOPLEFT", "BOTTOMLEFT", 1, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 1, nil },
    }) do
        local line = frame:CreateTexture(nil, "BORDER")
        line:SetColorTexture(r, g, b, a)
        line:SetPoint(edge[1])
        line:SetPoint(edge[2])
        if edge[3] then line:SetWidth(edge[3]) else line:SetHeight(edge[4]) end
    end
end
ns.Accent, ns.Fill, ns.Outline = ACCENT, fill, outline

local function label(parent, font, text)
    local fontString = parent:CreateFontString(nil, "OVERLAY", font)
    fontString:SetJustifyH("LEFT")
    fontString:SetText(text or "")
    return fontString
end

local function button(parent, text, width, onClick)
    local frame = CreateFrame("Button", nil, parent)
    frame:SetSize(width, 22)
    local back = fill(frame, "BACKGROUND", 1, 1, 1, 0.08)
    frame.text = label(frame, "GameFontHighlightSmall", text)
    frame.text:SetPoint("CENTER")
    frame:SetScript("OnEnter", function() back:SetColorTexture(1, 1, 1, 0.16) end)
    frame:SetScript("OnLeave", function() back:SetColorTexture(1, 1, 1, 0.08) end)
    frame:SetScript("OnClick", onClick)
    return frame
end

-- An accent bar along one edge, to mark the chosen one of a set of buttons.
local function marked(frame, edge)
    frame.mark = frame:CreateTexture(nil, "ARTWORK")
    frame.mark:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1)
    if edge == "LEFT" then
        frame.mark:SetPoint("TOPLEFT")
        frame.mark:SetPoint("BOTTOMLEFT")
        frame.mark:SetWidth(3)
    else
        frame.mark:SetPoint("BOTTOMLEFT")
        frame.mark:SetPoint("BOTTOMRIGHT")
        frame.mark:SetHeight(2)
    end
    return frame
end

local function check(parent, onChange)
    local frame = CreateFrame("Button", nil, parent)
    frame:SetSize(16, 16)
    fill(frame, "BACKGROUND", 0, 0, 0, 0.5)
    outline(frame, 1, 1, 1, 0.3)
    local mark = frame:CreateTexture(nil, "ARTWORK")
    mark:SetPoint("TOPLEFT", 3, -3)
    mark:SetPoint("BOTTOMRIGHT", -3, 3)
    mark:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1)
    local checked = false
    function frame.Set(value)
        checked = value
        mark:SetShown(value)
    end
    frame:SetScript("OnClick", function()
        frame.Set(not checked)
        onChange(checked)
    end)
    return frame
end

local function input(parent, width, onEnter)
    local box = CreateFrame("EditBox", nil, parent)
    box:SetSize(width, 22)
    box:SetAutoFocus(false)
    box:SetFontObject("GameFontHighlightSmall")
    box:SetTextInsets(6, 6, 0, 0)
    fill(box, "BACKGROUND", 0, 0, 0, 0.5)
    outline(box, 1, 1, 1, 0.2)
    box:SetScript("OnEscapePressed", box.ClearFocus)
    box:SetScript("OnEnterPressed", function()
        box:ClearFocus()
        onEnter(box:GetText())
    end)
    return box
end

-- [caption][track][value]. onChange gets the value snapped to the step.
local function slider(parent, caption, captionWidth, low, high, step, format, onChange, trackWidth)
    trackWidth = trackWidth or 100
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(captionWidth + trackWidth + 50, 18)
    local name = label(holder, "GameFontHighlightSmall", caption)
    name:SetPoint("LEFT")
    name:SetWidth(captionWidth)
    local value = label(holder, "GameFontHighlightSmall")
    value:SetPoint("LEFT", captionWidth + trackWidth + 10, 0)

    local bar = CreateFrame("Slider", nil, holder)
    bar:SetOrientation("HORIZONTAL")
    bar:SetSize(trackWidth, 16)
    bar:SetPoint("LEFT", captionWidth, 0)
    bar:SetMinMaxValues(low, high)
    bar:SetValueStep(step)
    bar:SetObeyStepOnDrag(true)
    bar:EnableMouse(true)
    local track = bar:CreateTexture(nil, "BACKGROUND")
    track:SetColorTexture(1, 1, 1, 0.15)
    track:SetPoint("LEFT")
    track:SetPoint("RIGHT")
    track:SetHeight(3)
    local thumb = bar:CreateTexture(nil, "OVERLAY")
    thumb:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1)
    thumb:SetSize(8, 16)
    bar:SetThumbTexture(thumb)

    local function snap(number) return math.floor(number / step + 0.5) * step end
    bar:SetScript("OnValueChanged", function(_, number)
        number = snap(number)
        value:SetText(format(number))
        if not loading then onChange(number) end
    end)
    function holder.Set(number)
        bar:SetValue(number)
        value:SetText(format(snap(number)))
    end
    function holder.SetActive(active)
        holder:SetAlpha(active and 1 or 0.35)
        bar:EnableMouse(active)
    end
    return holder
end

ns.Widgets = { label = label, button = button, check = check, input = input, slider = slider }

-- A list taller than its window, moved with the mouse wheel or the bar on its right, which is
-- only there when there is more to see. The caller places the scroll frame; the list takes its
-- width from it, so rows anchored to both sides of the list stretch with the window.
local function scroller(parent, rowHeight)
    local scroll = CreateFrame("ScrollFrame", nil, parent)
    local list = CreateFrame("Frame", nil, scroll)
    list:SetSize(1, 1)
    scroll:SetScrollChild(list)

    local bar = CreateFrame("Slider", nil, scroll)
    bar:SetOrientation("VERTICAL")
    bar:SetPoint("TOPRIGHT")
    bar:SetPoint("BOTTOMRIGHT")
    bar:SetWidth(6)
    bar:SetMinMaxValues(0, 0)
    bar:SetValue(0)
    fill(bar, "BACKGROUND", 1, 1, 1, 0.08)
    local thumb = bar:CreateTexture(nil, "OVERLAY")
    thumb:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.9)
    thumb:SetSize(6, 30)
    bar:SetThumbTexture(thumb)
    bar:SetScript("OnValueChanged", function(_, value) scroll:SetVerticalScroll(value) end)

    local rows = 0
    local function fit()
        local visible, total = scroll:GetHeight(), rows * rowHeight
        local furthest = math.max(0, total - visible)
        list:SetSize(math.max(1, scroll:GetWidth() - 14), math.max(1, total))
        bar:SetMinMaxValues(0, furthest)
        bar:SetValue(math.min(bar:GetValue(), furthest))
        bar:SetShown(furthest > 0)
        if furthest > 0 then thumb:SetHeight(math.max(16, visible * visible / total)) end
    end
    scroll:SetScript("OnSizeChanged", fit)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(_, delta)
        local _, furthest = bar:GetMinMaxValues()
        bar:SetValue(math.max(0, math.min(furthest, bar:GetValue() - delta * rowHeight)))
    end)
    function list.SetRows(count)
        rows = count
        bar:SetValue(0)
        fit()
    end
    return list, scroll
end

-- A button that steps through the easing curves.
local function easing(parent, key)
    local frame, current
    frame = button(parent, "", 130, function()
        for index, name in ipairs(EASINGS) do
            if name == current then
                frame.Set(EASINGS[index % #EASINGS + 1])
                break
            end
        end
        ns.Store(ns.DB(), selected, nil, key, current)
        commitAt = GetTime()
    end)
    function frame.Set(name)
        current = name
        frame.text:SetText("Curve: " .. EASING_LABELS[name])
    end
    return frame
end

local function store(condition, key)
    return function(value)
        ns.Store(ns.DB(), selected, condition, key, value)
        commitAt = GetTime() + COMMIT_DELAY
    end
end

local function commit()
    commitAt = nil
    ns.Commit(selected)
end

-- For a change to the groups themselves. It remakes them all, so a waiting commit is covered.
local function restructure(renamed)
    commitAt = nil
    ns.Rebuild(renamed)
    refresh()
end

local function defs()
    return ns.Defs(ns.DB(), ns.groups)
end

-- Marks the selected group's frames, which are usually invisible while it is being tuned.
local function highlight()
    for _, frame in ipairs(highlights) do frame:Hide() end
    if not selected or not window:IsShown() then return end
    -- The pool is filled without gaps: a frame that is skipped must not leave a hole, or
    -- ipairs above would stop short of the highlights after it.
    local used = 0
    for _, target in ipairs(ns.GroupFrames(selected)) do
        if target:IsVisible() then
            used = used + 1
            local frame = highlights[used]
            if not frame then
                frame = CreateFrame("Frame", nil, UIParent)
                fill(frame, "BACKGROUND", ACCENT[1], ACCENT[2], ACCENT[3], 0.12)
                outline(frame, ACCENT[1], ACCENT[2], ACCENT[3], 0.8)
                highlights[used] = frame
            end
            frame:ClearAllPoints()
            frame:SetAllPoints(target)
            frame:Show()
        end
    end
end

local function choose(name)
    if commitAt then commit() end
    selected = name
    refresh()
end

local function addFrame(path)
    local added, standIn = ns.AddFrame(ns.DB(), ns.groups, selected, path)
    if not added then return say(standIn) end
    controls.path:SetText("")
    restructure()
    if standIn then say(("added %s as a whole, as %s"):format(standIn.label, added)) end
end

local function refreshGroups()
    local list = defs()
    for index, def in ipairs(list) do
        local groupButton = groupButtons[index]
        if not groupButton then
            groupButton = marked(button(window, "", 126), "LEFT")
            groupButton:SetPoint("TOPLEFT", 40, -24 - index * 26)
            -- The tick switches the group on and off; the rows are reused, so it asks which it holds.
            groupButton.active = check(window, function(checked)
                ns.Store(ns.DB(), groupButton.name, nil, "active", checked)
                restructure()
            end)
            groupButton.active:SetPoint("RIGHT", groupButton, "LEFT", -6, 0)
            groupButtons[index] = groupButton
        end
        local active = ns.GroupView(def.name).active
        groupButton.name = def.name
        groupButton.text:SetText(def.name)
        groupButton.text:SetAlpha(active and 1 or 0.5)
        groupButton.mark:SetShown(def.name == selected)
        groupButton.active.Set(active)
        groupButton:SetScript("OnClick", function() choose(def.name) end)
        groupButton:Show()
        groupButton.active:Show()
    end
    for index = #list + 1, #groupButtons do
        groupButtons[index]:Hide()
        groupButtons[index].active:Hide()
    end
    controls.newGroup:SetPoint("TOPLEFT", 16, -24 - (#list + 1) * 26)
end

-- A condition that is off has its controls dimmed, and one that hides has no alpha to set.
local function dimRow(row)
    row.mode:SetAlpha(row.on and 1 or 0.35)
    row.mode.text:SetText(row.hide and "Hide" or "Show")
    row.alpha.SetActive(row.on and not row.hide)
    row.linger.SetActive(row.on)
    row.soft.SetActive(row.on)
end

-- The rows are reused for whichever condition lands on them, so each asks what it holds now.
local function conditionRow(index)
    -- Laid out from the right, so a wider window gives the room to the label.
    local row = CreateFrame("Frame", nil, controls.conditionList)
    row:SetHeight(CONDITION_HEIGHT - 2)
    row:SetPoint("TOPLEFT", 0, -(index - 1) * CONDITION_HEIGHT)
    row:SetPoint("TOPRIGHT", 0, -(index - 1) * CONDITION_HEIGHT)
    local function change(key)
        return function(value) store(row.name, key)(value) end
    end
    row.enabled = check(row, function(checked)
        row.on = checked
        dimRow(row)
        change("enabled")(checked)
    end)
    row.enabled:SetPoint("LEFT")
    row.mode = button(row, "", 46, function()
        row.hide = not row.hide
        dimRow(row)
        change("hide")(row.hide)
    end)
    row.mode:SetPoint("RIGHT", -384, 0)
    row.label = label(row, "GameFontHighlightSmall")
    row.label:SetPoint("LEFT", row.enabled, "RIGHT", 8, 0)
    row.label:SetPoint("RIGHT", row.mode, "LEFT", -8, 0)
    row.label:SetWordWrap(false)
    row.alpha = slider(row, "Alpha", 38, 0, 1, 0.05, percent, change("alpha"), 84)
    row.alpha:SetPoint("RIGHT", -206, 0)
    -- Health and mana cannot linger (see Secret.lua); they fade over the last of the bar instead.
    row.linger = slider(row, "Linger", 44, 0, 5, 0.1, seconds, change("linger"), 84)
    row.linger:SetPoint("RIGHT", -24, 0)
    row.soft = slider(row, "Soften", 44, 0, 0.25, 0.01, percent, change("soft"), 84)
    row.soft:SetPoint("RIGHT", -24, 0)
    row.remove = button(row, "x", 20, function()
        ns.RemoveCondition(ns.DB(), selected, row.name)
        commitAt = nil
        ns.Commit(selected)
        refresh()
    end)
    row.remove:SetPoint("RIGHT")
    return row
end

local function refreshFade(view)
    controls.rest.Set(view.rest)
    controls.fadeIn.Set(view.fadeIn)
    controls.fadeOut.Set(view.fadeOut)
    controls.easeIn.Set(view.easeIn)
    controls.easeOut.Set(view.easeOut)
    for index, name in ipairs(view.names) do
        local row = conditionRows[index] or conditionRow(index)
        conditionRows[index] = row
        local condition, lift = view.conditions[name], ns.Lifts[name] ~= nil
        row.name, row.on, row.hide = name, condition.enabled, condition.hide
        row.label:SetText(LABELS[name] or name)
        row.enabled.Set(condition.enabled)
        row.alpha.Set(condition.alpha)
        row.linger.Set(condition.linger)
        row.soft.Set(condition.soft)
        row.mode:SetShown(not lift)
        row.linger:SetShown(not lift)
        row.soft:SetShown(lift)
        row.remove:SetShown(ns.IsCustom(name))
        dimRow(row)
        row:Show()
    end
    for index = #view.names + 1, #conditionRows do conditionRows[index]:Hide() end
    controls.conditionList.SetRows(#view.names)
end

local function refreshFrames(view)
    controls.name:SetText(selected)
    for index, path in ipairs(view.frames) do
        local row = frameRows[index]
        if not row then
            row = CreateFrame("Frame", nil, controls.list)
            row:SetHeight(ROW_HEIGHT - 2)
            row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
            row:SetPoint("TOPRIGHT", 0, -(index - 1) * ROW_HEIGHT)
            row.path = label(row, "GameFontHighlightSmall")
            row.path:SetPoint("LEFT", 4, 0)
            row.remove = button(row, "Remove", 64)
            row.remove:SetPoint("RIGHT")
            row.note = label(row, "GameFontDisableSmall", "not found yet")
            row.note:SetPoint("RIGHT", row.remove, "LEFT", -12, 0)
            frameRows[index] = row
        end
        row.path:SetText(path)
        row.note:SetShown(not ns.Find(path))
        row.remove:SetScript("OnClick", function()
            ns.RemoveFrame(ns.DB(), ns.groups, selected, path)
            restructure()
        end)
        row:Show()
    end
    for index = #view.frames + 1, #frameRows do frameRows[index]:Hide() end
    controls.list.SetRows(#view.frames)
    controls.empty:SetShown(#view.frames == 0)
end

function refresh()
    local list = defs()
    local known = false
    for _, def in ipairs(list) do known = known or def.name == selected end
    if not known then selected = list[1] and list[1].name end

    loading = true
    controls.message:SetText("")
    refreshGroups()
    controls.enabled.Set(ns.IsEnabled())
    controls.minimap.Set(ns.IsMinimapShown())
    controls.heading:SetText(selected or "No groups. Make one on the left.")
    for name, pane in pairs(controls.panes) do
        pane:SetShown(selected ~= nil and name == tab)
        controls.tabs[name]:SetShown(selected ~= nil)
        controls.tabs[name].mark:SetShown(name == tab)
    end
    if selected then
        local view = ns.GroupView(selected)
        refreshFade(view)
        refreshFrames(view)
    end
    loading = false
    highlight()
end

local function buildFade(pane)
    label(pane, "GameFontDisableSmall", "FADE"):SetPoint("TOPLEFT", PANE_X, -82)
    controls.rest = slider(pane, "Resting alpha", 100, 0, 1, 0.05, percent, store(nil, "rest"))
    controls.rest:SetPoint("TOPLEFT", PANE_X, -100)
    controls.fadeIn = slider(pane, "Fade in", 100, 0, 2, 0.05, seconds, store(nil, "fadeIn"))
    controls.fadeIn:SetPoint("TOPLEFT", PANE_X, -126)
    controls.easeIn = easing(pane, "easeIn")
    controls.easeIn:SetPoint("LEFT", controls.fadeIn, "RIGHT", 16, 0)
    controls.fadeOut = slider(pane, "Fade out", 100, 0, 3, 0.05, seconds, store(nil, "fadeOut"))
    controls.fadeOut:SetPoint("TOPLEFT", PANE_X, -152)
    controls.easeOut = easing(pane, "easeOut")
    controls.easeOut:SetPoint("LEFT", controls.fadeOut, "RIGHT", 16, 0)

    label(pane, "GameFontDisableSmall", "CONDITIONS"):SetPoint("TOPLEFT", PANE_X, -190)
    local scroll
    controls.conditionList, scroll = scroller(pane, CONDITION_HEIGHT)
    scroll:SetPoint("TOPLEFT", PANE_X, -208)
    scroll:SetPoint("BOTTOMRIGHT", -12, 78)

    local function addCondition(text)
        local name = ns.CleanCondition(text)
        if not name then return say("a custom condition is a macro conditional in brackets, like [group:raid]") end
        if ns.GroupView(selected).conditions[name] then return say("that condition is already listed") end
        ns.Store(ns.DB(), selected, name, "enabled", true)
        controls.custom:SetText("")
        commitAt = nil
        ns.Commit(selected)
        refresh()
    end
    controls.custom = input(pane, 240, addCondition)
    controls.custom:SetPoint("BOTTOMLEFT", PANE_X, 46)
    local add = button(pane, "Add condition", 110, function() addCondition(controls.custom:GetText()) end)
    add:SetPoint("LEFT", controls.custom, "RIGHT", 8, 0)
    label(pane, "GameFontDisableSmall", "A macro conditional, like [group:raid]")
        :SetPoint("LEFT", add, "RIGHT", 10, 0)

    button(pane, "Preview", 90, function() ns.Preview(selected) end):SetPoint("BOTTOMLEFT", PANE_X, 16)
    button(pane, "Reset settings", 110, function()
        commitAt = nil
        ns.Reset(selected)
        refresh()
    end):SetPoint("BOTTOMLEFT", PANE_X + 100, 16)
end

local function buildFrames(pane)
    local function rename(text)
        local name, why = ns.RenameGroup(ns.DB(), ns.groups, selected, text)
        if not name then return say(why) end
        local old = selected
        selected = name
        restructure({ [name] = old })
    end
    label(pane, "GameFontDisableSmall", "NAME"):SetPoint("TOPLEFT", PANE_X, -82)
    controls.name = input(pane, 220, rename)
    controls.name:SetPoint("TOPLEFT", PANE_X, -98)
    button(pane, "Rename", 70, function() rename(controls.name:GetText()) end)
        :SetPoint("LEFT", controls.name, "RIGHT", 8, 0)

    label(pane, "GameFontDisableSmall", "FRAMES"):SetPoint("TOPLEFT", PANE_X, -134)
    local scroll
    controls.list, scroll = scroller(pane, ROW_HEIGHT)
    scroll:SetPoint("TOPLEFT", PANE_X, -152)
    scroll:SetPoint("BOTTOMRIGHT", -12, 78)
    controls.empty = label(pane, "GameFontDisable", "No frames yet. Pick one, or type its name below.")
    controls.empty:SetPoint("TOPLEFT", PANE_X + 4, -158)

    button(pane, "Pick a frame", 110, function()
        window:Hide()
        ns.PickFrame(function(path)
            window:Show()
            if path then addFrame(path) else refresh() end
        end)
    end):SetPoint("BOTTOMLEFT", PANE_X, 46)
    controls.path = input(pane, 220, addFrame)
    controls.path:SetPoint("BOTTOMLEFT", PANE_X + 122, 46)
    button(pane, "Add by name", 100, function() addFrame(controls.path:GetText()) end)
        :SetPoint("LEFT", controls.path, "RIGHT", 8, 0)

    button(pane, "Delete group", 110, function()
        StaticPopup_Show("WANE_DELETE_GROUP", selected, nil, selected)
    end):SetPoint("BOTTOMLEFT", PANE_X, 16)
end

local function build()
    local saved = ns.DB().window or {}
    window = CreateFrame("Frame", "WaneWindow", UIParent)
    window:SetSize(saved.width or MIN_WIDTH, saved.height or 480)
    window:SetResizable(true)
    window:SetResizeBounds(MIN_WIDTH, MIN_HEIGHT, 1600, 1200)
    window:SetPoint("CENTER")
    window:SetFrameStrata("DIALOG")
    window:EnableMouse(true)
    window:SetMovable(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    fill(window, "BACKGROUND", 0.05, 0.05, 0.06, 0.96)
    outline(window, 1, 1, 1, 0.12)
    table.insert(UISpecialFrames, "WaneWindow") -- closes on Escape

    label(window, "GameFontNormalLarge", "Wane"):SetPoint("TOPLEFT", 16, -14)
    button(window, "Close", 60, function() window:Hide() end):SetPoint("TOPRIGHT", -12, -10)

    -- Left: the groups, and what applies to all of them.
    controls.newGroup = button(window, "+ New group", 150, function()
        local name = ns.AddGroup(ns.DB(), ns.groups, ns.FreeName(ns.DB(), ns.groups, "New group"))
        if commitAt then commit() end
        selected, tab = name, "frames"
        restructure()
    end)
    button(window, "Range indicator", 150, function() ns.ToggleRangePanel(window) end)
        :SetPoint("BOTTOMLEFT", 16, 120)
    button(window, "Switch all on", 150, function()
        for _, def in ipairs(defs()) do
            ns.Store(ns.DB(), def.name, nil, "active", true)
        end
        restructure()
    end):SetPoint("BOTTOMLEFT", 16, 94)
    button(window, "Restore defaults", 150, function() StaticPopup_Show("WANE_RESTORE") end)
        :SetPoint("BOTTOMLEFT", 16, 68)
    controls.minimap = check(window, function(checked) ns.SetMinimapShown(checked) end)
    controls.minimap:SetPoint("BOTTOMLEFT", 16, 42)
    label(window, "GameFontHighlightSmall", "Minimap button"):SetPoint("LEFT", controls.minimap, "RIGHT", 8, 0)
    controls.enabled = check(window, function(checked) ns.SetEnabled(checked) end)
    controls.enabled:SetPoint("BOTTOMLEFT", 16, 18)
    label(window, "GameFontHighlightSmall", "Enabled"):SetPoint("LEFT", controls.enabled, "RIGHT", 8, 0)

    local divider = window:CreateTexture(nil, "ARTWORK")
    divider:SetColorTexture(1, 1, 1, 0.1)
    divider:SetPoint("TOPLEFT", PANE_X - 10, -46)
    divider:SetPoint("BOTTOMLEFT", PANE_X - 10, 14)
    divider:SetWidth(1)

    -- Right: the selected group, on two tabs.
    controls.heading = label(window, "GameFontNormalLarge")
    controls.heading:SetPoint("TOPLEFT", PANE_X, -50)
    controls.message = label(window, "GameFontHighlightSmall")
    controls.message:SetPoint("BOTTOMLEFT", PANE_X + 222, 21)
    controls.message:SetTextColor(1, 0.5, 0.45)
    for index, name in ipairs({ "frames", "fade" }) do
        local tabButton = marked(button(window, name == "fade" and "Fade" or "Frames", 80, function()
            tab = name
            refresh()
        end), "BOTTOM")
        tabButton:SetPoint("TOPRIGHT", -12 - (index - 1) * 86, -46)
        controls.tabs[name] = tabButton
        local pane = CreateFrame("Frame", nil, window)
        pane:SetAllPoints()
        controls.panes[name] = pane
    end
    buildFade(controls.panes.fade)
    buildFrames(controls.panes.frames)

    window:SetScript("OnUpdate", function()
        if commitAt and GetTime() >= commitAt then commit() end
    end)
    window:SetScript("OnHide", function()
        if commitAt then commit() end
        highlight()
    end)

    -- Bottom right: three dots stepping up to the corner, to drag the window larger or smaller.
    local grip = CreateFrame("Button", nil, window)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    for _, at in ipairs({ { -1, 1 }, { -6, 1 }, { -1, 6 } }) do
        local dot = grip:CreateTexture(nil, "ARTWORK")
        dot:SetColorTexture(1, 1, 1, 0.35)
        dot:SetSize(3, 3)
        dot:SetPoint("BOTTOMRIGHT", at[1], at[2])
    end
    grip:SetScript("OnMouseDown", function() window:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp", function()
        window:StopMovingOrSizing()
        ns.DB().window = { width = window:GetWidth(), height = window:GetHeight() }
    end)
    window:Hide()
end

function ns.ToggleWindow()
    if not window then build() end
    window:SetShown(not window:IsShown())
    if window:IsShown() then refresh() end
end

StaticPopupDialogs.WANE_DELETE_GROUP = {
    text = "Delete the group %s? Its frames will be shown again.",
    button1 = YES,
    button2 = NO,
    OnAccept = function(_, name)
        ns.DeleteGroup(ns.DB(), ns.groups, name)
        restructure()
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

StaticPopupDialogs.WANE_RESTORE = {
    text = "Restore Wane's starter groups? Every group and setting you changed is lost, and all groups are switched off.",
    button1 = YES,
    button2 = NO,
    OnAccept = function()
        ns.RestoreDefaults(ns.DB())
        restructure()
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}
