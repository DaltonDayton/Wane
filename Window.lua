local _, ns = ...

local ACCENT = { 0.38, 0.72, 0.92 }
local COMMIT_DELAY = 0.25 -- a dragged slider changes many times; the groups are remade once it rests
local PANE_X = 186        -- left edge of the settings, right of the group list
local PANE_WIDTH = 548
local ROW_HEIGHT = 24

local LABELS = {
    hover = "Mouse over",
    combat = "In combat",
    target = "Have a target",
    health = "Health not full",
    mana = "Mana not full",
}
local EASINGS = { "linear", "inCubic", "outCubic", "inOutSine" }
local EASING_LABELS = { linear = "Even", inCubic = "Slow start", outCubic = "Slow finish", inOutSine = "Smooth" }

local window, selected, commitAt
local tab = "fade"
local loading = false -- set while the controls are filled, which is not the player changing them
local controls = { conditions = {}, tabs = {}, panes = {} }
local groupButtons, frameRows, highlights = {}, {}, {}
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
local function slider(parent, caption, captionWidth, low, high, step, format, onChange)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(captionWidth + 150, 18)
    local name = label(holder, "GameFontHighlightSmall", caption)
    name:SetPoint("LEFT")
    name:SetWidth(captionWidth)
    local value = label(holder, "GameFontHighlightSmall")
    value:SetPoint("LEFT", captionWidth + 110, 0)

    local bar = CreateFrame("Slider", nil, holder)
    bar:SetOrientation("HORIZONTAL")
    bar:SetSize(100, 16)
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
    local added, why = ns.AddFrame(ns.DB(), ns.groups, selected, path)
    if not added then return say(why) end
    controls.path:SetText("")
    restructure()
end

local function refreshGroups()
    local list = defs()
    for index, def in ipairs(list) do
        local groupButton = groupButtons[index]
        if not groupButton then
            groupButton = marked(button(window, "", 150), "LEFT")
            groupButton:SetPoint("TOPLEFT", 16, -24 - index * 26)
            groupButtons[index] = groupButton
        end
        groupButton.text:SetText(def.name)
        groupButton.mark:SetShown(def.name == selected)
        groupButton:SetScript("OnClick", function() choose(def.name) end)
        groupButton:Show()
    end
    for index = #list + 1, #groupButtons do groupButtons[index]:Hide() end
    controls.newGroup:SetPoint("TOPLEFT", 16, -24 - (#list + 1) * 26)
end

local function refreshFade(view)
    controls.rest.Set(view.rest)
    controls.fadeIn.Set(view.fadeIn)
    controls.fadeOut.Set(view.fadeOut)
    controls.easeIn.Set(view.easeIn)
    controls.easeOut.Set(view.easeOut)
    for name, row in pairs(controls.conditions) do
        local condition = view.conditions[name]
        row.enabled.Set(condition.enabled)
        row.alpha.Set(condition.alpha)
        row.alpha.SetActive(condition.enabled)
        row.extra.Set(condition[row.extraKey])
        row.extra.SetActive(condition.enabled)
    end
end

local function refreshFrames(view)
    controls.name:SetText(selected)
    for index, path in ipairs(view.frames) do
        local row = frameRows[index]
        if not row then
            row = CreateFrame("Frame", nil, controls.list)
            row:SetSize(PANE_WIDTH - 20, ROW_HEIGHT - 2)
            row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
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
    controls.list:SetHeight(math.max(1, #view.frames * ROW_HEIGHT))
    controls.scroll:SetVerticalScroll(0)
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

    label(pane, "GameFontDisableSmall", "SHOW WHEN"):SetPoint("TOPLEFT", PANE_X, -190)
    for index, name in ipairs(ns.ConditionNames) do
        local y = -182 - index * 26
        local row = {}
        row.enabled = check(pane, function(checked)
            row.alpha.SetActive(checked)
            row.extra.SetActive(checked)
            store(name, "enabled")(checked)
        end)
        row.enabled:SetPoint("TOPLEFT", PANE_X, y - 1)
        label(pane, "GameFontHighlightSmall", LABELS[name]):SetPoint("LEFT", row.enabled, "RIGHT", 8, 0)
        row.alpha = slider(pane, "Alpha", 44, 0, 1, 0.05, percent, store(name, "alpha"))
        row.alpha:SetPoint("TOPLEFT", PANE_X + 150, y)
        -- Health and mana cannot linger (see Secret.lua); they fade over the last of the bar instead.
        if ns.Lifts[name] then
            row.extraKey = "soft"
            row.extra = slider(pane, "Soften", 50, 0, 0.25, 0.01, percent, store(name, "soft"))
        else
            row.extraKey = "linger"
            row.extra = slider(pane, "Linger", 50, 0, 5, 0.1, seconds, store(name, "linger"))
        end
        row.extra:SetPoint("TOPLEFT", PANE_X + 350, y)
        controls.conditions[name] = row
    end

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
    controls.scroll = CreateFrame("ScrollFrame", nil, pane)
    controls.scroll:SetPoint("TOPLEFT", PANE_X, -152)
    controls.scroll:SetSize(PANE_WIDTH - 20, 8 * ROW_HEIGHT)
    controls.list = CreateFrame("Frame", nil, controls.scroll)
    controls.list:SetSize(PANE_WIDTH - 20, 1)
    controls.scroll:SetScrollChild(controls.list)
    controls.scroll:EnableMouseWheel(true)
    controls.scroll:SetScript("OnMouseWheel", function(self, delta)
        local furthest = math.max(0, controls.list:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(furthest, self:GetVerticalScroll() - delta * ROW_HEIGHT)))
    end)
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
    controls.message = label(pane, "GameFontHighlightSmall")
    controls.message:SetPoint("BOTTOMLEFT", PANE_X + 122, 21)
    controls.message:SetTextColor(1, 0.5, 0.45)
end

local function build()
    window = CreateFrame("Frame", "WaneWindow", UIParent)
    window:SetSize(PANE_X + PANE_WIDTH + 12, 420)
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
    button(window, "Restore defaults", 150, function() StaticPopup_Show("WANE_RESTORE") end)
        :SetPoint("BOTTOMLEFT", 16, 44)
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
    text = "Restore Wane's starter groups? Every group and setting you changed is lost.",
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
