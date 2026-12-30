-- Run from the addon root: lua tests/groups_test.lua
local ns = {}
assert(loadfile("Groups.lua"))("Wane", ns)

local count = 0
local function eq(got, want, label)
    count = count + 1
    assert(got == want, ("%s: want %s, got %s"):format(label, tostring(want), tostring(got)))
end
local function names(defs)
    local list = {}
    for _, def in ipairs(defs) do list[#list + 1] = def.name end
    return table.concat(list, ",")
end

local starter = {
    { name = "Bars", frames = { "MainBar", "PetBar" }, conditions = { hover = {} } },
    { name = "Meter", frames = { "Meter" }, hoverFrames = { "MeterWindow" }, conditions = {} },
}
local db = { groups = { Bars = { rest = 0.3 } } }

-- Until something is edited, the groups are the starter set itself.
eq(ns.Defs(db, starter), starter, "the starter set is used as it is")

-- AddGroup: the first edit takes a copy, and the starter set stays as written.
eq(ns.AddGroup(db, starter, "  Map  "), "Map", "the name is trimmed")
eq(names(ns.Defs(db, starter)), "Bars,Meter,Map", "the new group comes last")
eq(#starter, 2, "the starter set is not changed")
eq(ns.Defs(db, starter)[1] ~= starter[1], true, "its groups are copies")
local ok, why = ns.AddGroup(db, starter, "Map")
eq(ok, nil, "a name can only be used once")
eq(why, "there is already a group named Map", "and says why")
eq(ns.AddGroup(db, starter, "   "), nil, "a group needs a name")
eq(ns.FreeName(db, starter, "Map"), "Map 2", "a taken name gets a number")
eq(ns.FreeName(db, starter, "Chat"), "Chat", "a free name is used as it is")

-- FrameGroup: which group a frame is in.
eq(ns.FrameGroup(db, starter, "PetBar"), "Bars", "the group holding a frame")
eq(ns.FrameGroup(db, starter, "Minimap"), nil, "none for a frame no group holds")

-- AddFrame
eq(ns.AddFrame(db, starter, "Map", " Minimap "), "Minimap", "the path is trimmed")
eq(ns.Defs(db, starter)[3].frames[1], "Minimap", "and added")
ok, why = ns.AddFrame(db, starter, "Map", "PetBar")
eq(ok, nil, "a frame belongs to one group")
eq(why, "PetBar is already in the group Bars", "and says which")
eq(ns.AddFrame(db, starter, "Map", ""), nil, "a frame needs a name")
-- A group with its own hover areas would never notice the mouse over a frame added later.
ns.AddFrame(db, starter, "Meter", "Extra")
eq(table.concat(ns.Defs(db, starter)[2].hoverFrames, ","), "MeterWindow,Extra", "an added frame is a hover area too")

-- RemoveFrame
ns.RemoveFrame(db, starter, "Meter", "Extra")
eq(table.concat(ns.Defs(db, starter)[2].frames, ","), "Meter", "removed from the frames")
eq(table.concat(ns.Defs(db, starter)[2].hoverFrames, ","), "MeterWindow", "and from the hover areas")
ns.RemoveFrame(db, starter, "Bars", "MainBar")
eq(table.concat(ns.Defs(db, starter)[1].frames, ","), "PetBar", "the others keep their order")

-- RenameGroup: the saved settings follow the group.
eq(ns.RenameGroup(db, starter, "Bars", "Action"), "Action", "renamed")
eq(names(ns.Defs(db, starter)), "Action,Meter,Map", "in place")
eq(db.groups.Action.rest, 0.3, "its settings moved")
eq(db.groups.Bars, nil, "from the old name")
eq(ns.RenameGroup(db, starter, "Action", "Meter"), nil, "not onto a name in use")
eq(ns.RenameGroup(db, starter, "Action", "Action"), "Action", "its own name is fine")

-- DeleteGroup
ns.DeleteGroup(db, starter, "Action")
eq(names(ns.Defs(db, starter)), "Meter,Map", "deleted")
eq(db.groups.Action, nil, "with its settings")
ns.DeleteGroup(db, starter, "Action")
eq(names(ns.Defs(db, starter)), "Meter,Map", "deleting a name that is not there deletes nothing")

-- RestoreDefaults
ns.RestoreDefaults(db)
eq(ns.Defs(db, starter), starter, "back to the starter set")
eq(next(db.groups), nil, "with no saved settings")

-- Stand-ins: some frames cannot be faded themselves, and another is faded in their place.
ns.StandIns = {
    BarOne = { frame = "BarManager", hover = { "BarOne", "BarTwo" }, label = "the bars" },
    BarTwo = { frame = "BarManager", hover = { "BarOne", "BarTwo" }, label = "the bars" },
}
db = { groups = {} }
local added, standIn = ns.AddFrame(db, starter, "Bars", "BarOne")
eq(added, "BarManager", "the stand-in is what gets added")
eq(standIn, ns.StandIns.BarOne, "and the caller is told")
local bars = ns.Defs(db, starter)[1]
eq(table.concat(bars.frames, ","), "MainBar,PetBar,BarManager", "it is faded with the group's other frames")
eq(table.concat(bars.hoverFrames, ","), "MainBar,PetBar,BarOne,BarTwo",
    "the mouse counts over what was there before and over the frames it stands in for")
ok, why = ns.AddFrame(db, starter, "Meter", "BarTwo")
eq(ok, nil, "the frames it stands in for cannot go to another group")
eq(why, "BarManager is already in the group Bars", "which names what holds them")
eq(ns.FrameGroup(db, starter, "BarTwo"), "Bars", "a frame is held by the group holding its stand-in")
ns.RemoveFrame(db, starter, "Bars", "BarManager")
eq(table.concat(bars.frames, ","), "MainBar,PetBar", "removing the stand-in")
eq(table.concat(bars.hoverFrames, ","), "MainBar,PetBar", "takes its hover areas with it")

-- Normalize: a group saved before a stand-in was known is put right.
local old = { name = "XP", frames = { "BarOne", "BarManager", "Other" }, conditions = {} }
eq(ns.Normalize(old), true, "a group that needed it says so")
eq(table.concat(old.frames, ","), "BarManager,Other", "the stand-in replaces the frame, once")
eq(table.concat(old.hoverFrames, ","), "BarOne,Other,BarTwo", "and is not itself a hover area")
eq(ns.Normalize(old), false, "a second pass changes nothing")
eq(table.concat(old.frames, ","), "BarManager,Other", "frames as they were")
eq(ns.Normalize({ name = "Plain", frames = { "Other" }, conditions = {} }), false, "a group without one is left alone")

print(("groups_test: %d checks passed"):format(count))
