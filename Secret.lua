local _, ns = ...

--[[
    Player health and mana are secret numbers: an addon cannot compare them, only hand them to
    the renderer. So "not full" is never known here. Each lift asks the client to resolve an
    alpha through a curve (below full gives the condition's alpha, full gives 0), and the
    group is drawn at the larger of that and the alpha its other conditions want.

    Not knowing the state also means a timed fade cannot be started. condition.soft is the
    way around it: the alpha runs down over that last share of the bar, so the group fades out
    as the bar fills.
]]

local MANA = Enum.PowerType.Mana

local function liftCurve(condition)
    local alpha, soft = condition.alpha or 1, condition.soft or 0
    local curve = C_CurveUtil.CreateCurve()
    curve:SetType(soft > 0 and Enum.LuaCurveType.Linear or Enum.LuaCurveType.Step)
    curve:AddPoint(0, alpha)
    if soft > 0 then curve:AddPoint(1 - soft, alpha) end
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

-- Condition name -> function(condition) returning a function that gives the current lift.
ns.Lifts = {
    health = function(condition)
        local curve = liftCurve(condition)
        return function() return UnitHealthPercent("player", true, curve) end
    end,
    -- Mana specifically, not the active power type: rage and energy rarely sit at max,
    -- so they would keep a group shown forever.
    mana = function(condition)
        local curve = liftCurve(condition)
        return function()
            local maxMana = UnitPowerMax("player", MANA)
            if not issecretvalue(maxMana) and maxMana == 0 then return 0 end
            return UnitPowerPercent("player", MANA, false, curve)
        end
    end,
}

ns.LiftEvents = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER" }
