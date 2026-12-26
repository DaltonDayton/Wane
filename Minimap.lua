local _, ns = ...

local launcher = LibStub("LibDataBroker-1.1"):NewDataObject("Wane", {
    type = "launcher",
    text = "Wane",
    -- The main icon fades almost to nothing, which loses the lower tip at this size. This one fades less.
    icon = "Interface\\AddOns\\Wane\\minimap",
    OnClick = function(_, mouseButton)
        if mouseButton == "RightButton" then
            ns.SetEnabled(not ns.IsEnabled())
            print("Wane: " .. (ns.IsEnabled() and "on" or "off"))
        else
            ns.ToggleWindow()
        end
    end,
    OnTooltipShow = function(tooltip)
        tooltip:AddLine("Wane")
        tooltip:AddLine(ns.IsEnabled() and "On" or "Off", 1, 1, 1)
        tooltip:AddLine("Click: settings", 0.7, 0.7, 0.7)
        tooltip:AddLine("Right-click: switch on or off", 0.7, 0.7, 0.7)
    end,
})

-- Called at login, once the saved settings exist.
function ns.AddMinimapButton()
    LibStub("LibDBIcon-1.0"):Register("Wane", launcher, ns.DB().minimap)
end

function ns.IsMinimapShown()
    return not ns.DB().minimap.hide
end

function ns.SetMinimapShown(shown)
    ns.DB().minimap.hide = not shown
    local icon = LibStub("LibDBIcon-1.0")
    if shown then icon:Show("Wane") else icon:Hide("Wane") end
end
