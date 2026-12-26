local _, ns = ...

--[[
    Whether the target is in range. The client gives no distance, only whether a spell would
    reach, so the range that is shown is that of one spell: the class's below, or one the
    player names. The frame that shows it is in Indicator.lua.
]]

local secret = issecretvalue or function() return false end

local DEFAULTS = { enabled = false, hostile = true, friendly = false, combat = true, size = 14, x = 0, y = -140 }

-- Each class's usual 30 yard spell where it has one, and a melee strike where it does not.
local SPELLS = {
    DRUID = { hostile = "Wrath", friendly = "Healing Touch" },
    HUNTER = { hostile = "Auto Shot" },
    MAGE = { hostile = "Frostbolt" },
    PALADIN = { hostile = "Judgement", friendly = "Holy Light" },
    PRIEST = { hostile = "Smite", friendly = "Lesser Heal" },
    ROGUE = { hostile = "Sinister Strike" },
    SHAMAN = { hostile = "Lightning Bolt", friendly = "Healing Wave" },
    WARLOCK = { hostile = "Shadow Bolt" },
    WARRIOR = { hostile = "Heroic Strike" },
}

function ns.RangeSettings(db)
    db.range = setmetatable(db.range or {}, { __index = DEFAULTS })
    return db.range
end

-- The spell the player named for a class and kind of target ("hostile" or "friendly").
function ns.OwnRangeSpell(settings, class, kind)
    local own = settings.spells and settings.spells[class]
    return own and own[kind]
end

-- An empty name goes back to the class's own spell.
function ns.SetRangeSpell(settings, class, kind, text)
    text = text:gsub("^%s+", ""):gsub("%s+$", "")
    settings.spells = settings.spells or {}
    settings.spells[class] = settings.spells[class] or {}
    settings.spells[class][kind] = text ~= "" and text or nil
end

function ns.DefaultRangeSpell(class, kind)
    return SPELLS[class] and SPELLS[class][kind]
end

-- nil when that kind of target is not watched, or there is no spell to measure with.
function ns.RangeSpell(settings, class, kind)
    if not kind or not settings[kind] then return end
    return ns.OwnRangeSpell(settings, class, kind) or ns.DefaultRangeSpell(class, kind)
end

-- "near", "far", "unknown" when the client keeps the answer secret, or nil for nothing to show.
-- inRange(spell) is the client's answer: true, false, or nil when the spell does not apply.
function ns.RangeState(settings, class, kind, inRange)
    local spell = ns.RangeSpell(settings, class, kind)
    if not spell then return end
    local answer = inRange(spell)
    if secret(answer) then return "unknown" end
    if answer == nil then return end
    return answer and "near" or "far"
end
