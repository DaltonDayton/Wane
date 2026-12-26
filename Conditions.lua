local _, ns = ...

-- The conditions that are asked about on a timer. Combat and target arrive as events (Wane.lua),
-- hover is measured, and health and mana are never known at all (Secret.lua).
ns.Checks = {
    mounted = function() return IsMounted() end,
    -- A dungeon or raid, not a battleground, arena or scenario.
    instance = function()
        local _, kind = IsInInstance()
        return kind == "party" or kind == "raid"
    end,
    group = function() return IsInGroup() end,
    resting = function() return IsResting() end,
    casting = function()
        local spell = UnitCastingInfo("player") or UnitChannelInfo("player")
        return issecretvalue(spell) or spell ~= nil
    end,
    dead = function() return UnitIsDeadOrGhost("player") end,
    pet = function() return UnitExists("pet") end,
    modifier = function() return IsModifierKeyDown() end,
}

-- A custom condition is a macro conditional, which the client's own parser decides: it gives
-- back what follows the brackets when they hold, and nothing when they do not.
function ns.Check(name)
    if ns.Checks[name] then return ns.Checks[name] end
    if ns.IsCustom(name) then
        local text = name .. " 1"
        return function() return SecureCmdOptionParse(text) ~= nil end
    end
end
