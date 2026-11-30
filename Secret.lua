local _, ns = ...

--[[
    Player health and mana are secret numbers: an addon cannot compare them, only hand them to
    the renderer. So "not full" is never known here. Each lift asks the client to resolve an
    alpha through a step curve (below full gives the condition's alpha, full gives 0), and the
    group is drawn at the larger of that and the alpha its other conditions want.
]]

local MANA = Enum.PowerType.Mana

local function liftCurve(alpha)
    local curve = C_CurveUtil.CreateCurve()
    curve:SetType(Enum.LuaCurveType.Step)
    curve:AddPoint(0, alpha)
    curve:AddPoint(1, 0)
    return curve
end

-- Secret numbers cannot go through math.max, but a status bar clamps its value to its
-- minimum, which gives the larger of the two.
local clampBar = CreateFrame("StatusBar")
function ns.Max(a, b)
    clampBar:SetMinMaxValues(a, 1)
    clampBar:SetValue(b)
    return clampBar:GetValue()
end

-- Condition name -> function(alpha) returning a function that gives the current lift.
ns.Lifts = {
    health = function(alpha)
        local curve = liftCurve(alpha)
        return function() return UnitHealthPercent("player", true, curve) end
    end,
    -- Mana specifically, not the active power type: rage and energy rarely sit at max,
    -- so they would keep a group shown forever.
    mana = function(alpha)
        local curve = liftCurve(alpha)
        return function()
            local maxMana = UnitPowerMax("player", MANA)
            if not issecretvalue(maxMana) and maxMana == 0 then return 0 end
            return UnitPowerPercent("player", MANA, false, curve)
        end
    end,
}

ns.LiftEvents = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER" }
