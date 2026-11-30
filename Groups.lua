local _, ns = ...

-- The groups are the starter set in Config.lua until one is edited. The first edit saves a
-- copy, and from then on changes to the starter set no longer show up (until a restore).

local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, inner in pairs(value) do
        result[key] = copy(inner)
    end
    return result
end

local function trim(text)
    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function locate(defs, name)
    for index, def in ipairs(defs) do
        if def.name == name then return def, index end
    end
end

local function remove(list, value)
    for index = #list, 1, -1 do
        if list[index] == value then table.remove(list, index) end
    end
end

function ns.Defs(db, starter)
    return db.defs or starter
end

local function own(db, starter)
    db.defs = db.defs or copy(starter)
    return db.defs
end

-- These return the name or path as stored, or nil and the reason.

function ns.AddGroup(db, starter, name)
    name = trim(name)
    if name == "" then return nil, "a group needs a name" end
    if locate(ns.Defs(db, starter), name) then return nil, "there is already a group named " .. name end
    local defs = own(db, starter)
    defs[#defs + 1] = { name = name, frames = {}, conditions = {} }
    return name
end

function ns.FreeName(db, starter, name)
    local free, number = name, 1
    while locate(ns.Defs(db, starter), free) do
        number = number + 1
        free = name .. " " .. number
    end
    return free
end

function ns.RenameGroup(db, starter, old, new)
    new = trim(new)
    if new == old then return new end
    if new == "" then return nil, "a group needs a name" end
    if locate(ns.Defs(db, starter), new) then return nil, "there is already a group named " .. new end
    locate(own(db, starter), old).name = new
    db.groups[new], db.groups[old] = db.groups[old], nil
    return new
end

function ns.DeleteGroup(db, starter, name)
    local defs = own(db, starter)
    table.remove(defs, select(2, locate(defs, name)))
    db.groups[name] = nil
end

function ns.FrameGroup(db, starter, path)
    for _, def in ipairs(ns.Defs(db, starter)) do
        for _, existing in ipairs(def.frames) do
            if existing == path then return def.name end
        end
    end
end

-- Two groups fading one frame would fight over it, so a frame belongs to one group.
function ns.AddFrame(db, starter, group, path)
    path = trim(path)
    if path == "" then return nil, "name a frame first" end
    local holder = ns.FrameGroup(db, starter, path)
    if holder then return nil, ("%s is already in the group %s"):format(path, holder) end
    local def = locate(own(db, starter), group)
    def.frames[#def.frames + 1] = path
    -- A group with its own hover areas would otherwise never notice the mouse over this one.
    if def.hoverFrames then def.hoverFrames[#def.hoverFrames + 1] = path end
    return path
end

function ns.RemoveFrame(db, starter, group, path)
    local def = locate(own(db, starter), group)
    remove(def.frames, path)
    if def.hoverFrames then remove(def.hoverFrames, path) end
end

function ns.RestoreDefaults(db)
    db.defs = nil
    db.groups = {}
end
