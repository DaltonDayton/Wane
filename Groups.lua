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
    -- The popup that asks can outlive the group's name, and table.remove with no index takes the last.
    if not locate(ns.Defs(db, starter), name) then return end
    local defs = own(db, starter)
    table.remove(defs, select(2, locate(defs, name)))
    db.groups[name] = nil
end

-- ns.StandIns (Known.lua) maps a frame that must not be faded itself to the one faded in its place.
local function standInFor(path)
    return ns.StandIns and ns.StandIns[path]
end

local function has(list, value)
    for _, existing in ipairs(list) do
        if existing == value then return true end
    end
    return false
end

-- Swaps any frame that has a stand-in for it, and makes the frames it stood in for the hover
-- areas. Returns whether the group changed. A second pass changes nothing.
function ns.Normalize(def)
    local found = {}
    for _, path in ipairs(def.frames) do
        if standInFor(path) then found[#found + 1] = standInFor(path) end
    end
    if #found == 0 then return false end

    -- Until now the mouse counted over the frames themselves; that has to be kept.
    def.hoverFrames = def.hoverFrames or copy(def.frames)
    local frames = {}
    for _, path in ipairs(def.frames) do
        local standIn = standInFor(path)
        local frame = standIn and standIn.frame or path
        if not has(frames, frame) then frames[#frames + 1] = frame end
    end
    def.frames = frames
    for _, standIn in ipairs(found) do
        remove(def.hoverFrames, standIn.frame)
        for _, path in ipairs(standIn.hover) do
            if not has(def.hoverFrames, path) then def.hoverFrames[#def.hoverFrames + 1] = path end
        end
    end
    return true
end

-- The group holding a frame, or holding its stand-in.
function ns.FrameGroup(db, starter, path)
    local standIn = standInFor(path)
    local frame = standIn and standIn.frame or path
    for _, def in ipairs(ns.Defs(db, starter)) do
        if has(def.frames, frame) or has(def.frames, path) then return def.name end
    end
end

-- Two groups fading one frame would fight over it, so a frame belongs to one group.
-- Returns what was added, which for a frame with a stand-in is the stand-in, and then that
-- stand-in's entry as well.
function ns.AddFrame(db, starter, group, path)
    path = trim(path)
    if path == "" then return nil, "name a frame first" end
    local standIn = standInFor(path)
    local frame = standIn and standIn.frame or path
    local holder = ns.FrameGroup(db, starter, path)
    if holder then return nil, ("%s is already in the group %s"):format(frame, holder) end
    local def = locate(own(db, starter), group)
    def.frames[#def.frames + 1] = path
    -- A group with its own hover areas would otherwise never notice the mouse over this one.
    if def.hoverFrames then def.hoverFrames[#def.hoverFrames + 1] = path end
    ns.Normalize(def)
    return frame, standIn
end

function ns.RemoveFrame(db, starter, group, path)
    local def = locate(own(db, starter), group)
    remove(def.frames, path)
    if not def.hoverFrames then return end
    remove(def.hoverFrames, path)
    for _, standIn in pairs(ns.StandIns or {}) do
        if standIn.frame == path then
            for _, hover in ipairs(standIn.hover) do remove(def.hoverFrames, hover) end
        end
    end
end

function ns.RestoreDefaults(db)
    db.defs = nil
    db.groups = {}
end
