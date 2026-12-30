-- Run from the addon root: lua tests/smoke_test.lua
-- Loads the whole addon against a fake client and walks it through login, hover, combat, a target,
-- health and mana that are not full, and changed settings.
local count = 0
local function eq(got, want, label)
    count = count + 1
    assert(got == want, ("%s: want %s, got %s"):format(label, tostring(want), tostring(got)))
end

local said = {}
print = function(text) said[#said + 1] = text end
SlashCmdList = {}

local clock, inCombat = 100, false
function GetTime() return clock end
function InCombatLockdown() return inCombat end
local hasTarget, health, mana, maxMana = false, 1, 1, 100
local world = {} -- mounted, instance, grouped, resting, casting, dead, pet, modifier, raid
function UnitExists(unit)
    if unit == "pet" then return world.pet or false end
    return hasTarget
end
function IsMounted() return world.mounted or false end
function IsInInstance() return world.instance ~= nil, world.instance or "none" end
function IsInGroup() return world.grouped or false end
function IsResting() return world.resting or false end
function UnitCastingInfo() return world.casting end
function UnitChannelInfo() end
function UnitIsDeadOrGhost() return world.dead or false end
function IsModifierKeyDown() return world.modifier or false end
-- Stands in for the client's macro conditional parser: it knows one conditional.
function SecureCmdOptionParse(text)
    if text:find("[group:raid]", 1, true) and world.raid then return "1" end
end
function UnitPowerMax() return maxMana end
-- The range indicator draws on frames that accept anything, so it is only checked for running.
function UnitClass() return "Druid", "DRUID" end
function UnitCanAttack() return true end
function UnitCanAssist() return false end
C_Spell = { IsSpellInRange = function() return true end, GetSpellName = function(name) return name end }
-- Health and mana reach the addon as secret values, as in the game: it may pass them on to
-- the client but an attempt to do arithmetic on one, order it or join it to text is an error.
-- Lua cannot catch one being tested for truth or compared with == against a plain value.
local function refuse() error("the addon used a secret value", 2) end
local SECRET = { __add = refuse, __sub = refuse, __mul = refuse, __div = refuse, __unm = refuse,
    __lt = refuse, __le = refuse, __eq = refuse, __concat = refuse, __index = refuse, __call = refuse }
local function secret(value) return setmetatable({ [SECRET] = value }, SECRET) end
function issecretvalue(value) return getmetatable(value) == SECRET end
-- What the client does with a value it is handed.
local function reveal(value)
    if issecretvalue(value) then return rawget(value, SECRET) end
    return value
end

-- A step curve holds each point's value until the next point; a linear one runs between them.
Enum = { PowerType = { Mana = 0 }, LuaCurveType = { Step = 1, Linear = 2 } }
C_CurveUtil = { CreateCurve = function()
    return {
        SetType = function(self, kind) self.kind = kind end,
        AddPoint = function(self, x, y) self[#self + 1] = { x = x, y = y } end,
    }
end }
local function step(curve, fraction)
    assert(curve.kind, "curve type was never set")
    for i = #curve, 1, -1 do
        local point, after = curve[i], curve[i + 1]
        if fraction >= point.x then
            if curve.kind == Enum.LuaCurveType.Step or not after then return point.y end
            return point.y + (after.y - point.y) * (fraction - point.x) / (after.x - point.x)
        end
    end
end
function UnitHealthPercent(_, _, curve) return secret(step(curve, health)) end
function UnitPowerPercent(_, _, _, curve) return secret(step(curve, mana)) end

local function fakeFrame()
    return {
        alpha = 1, visible = true, over = false,
        SetAlpha = function(self, alpha) self.alpha = reveal(alpha) end,
        IsVisible = function(self) return self.visible end,
        IsMouseOver = function(self) return self.over end,
    }
end
local BARS = { "MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft",
    "MultiBar5", "MultiBar6", "PetActionBar", "StanceBar" } -- MultiBar7 is left out: a frame this client lacks
for _, name in ipairs(BARS) do _G[name] = fakeFrame() end
PlayerFrame, PersonalResourceDisplayFrame, DamageMeter = fakeFrame(), fakeFrame(), fakeFrame()
PersonalResourceDisplayFrame.AlternatePowerBar = fakeFrame()

local driver = { scripts = {}, shown = true }
function driver:SetScript(script, handler) self.scripts[script] = handler end
function driver:RegisterEvent() end
function driver:RegisterUnitEvent() end
function driver:Hide() self.shown = false end
function driver:Show() self.shown = true end
function driver:SetShown(shown) self.shown = shown end
-- The real status bar clamps its value into its range, which is all the addon uses it for.
local clampBar = {
    SetMinMaxValues = function(self, low, high) self.low, self.high = reveal(low), reveal(high) end,
    SetValue = function(self, value) self.value = math.max(self.low, math.min(self.high, reveal(value))) end,
    GetValue = function(self) return secret(self.value) end,
}
-- The settings window is only checked for running without an error: its frames accept any
-- call and hand back more of the same.
local function anything()
    return setmetatable({}, { __index = function(_, key)
        -- sizes and positions are used in sums, so those come back as numbers
        if key:find("^Get%a*Width$") or key:find("^Get%a*Height$") or key == "GetVerticalScroll" or key == "GetValue" then
            return function() return 100 end
        end
        return function() return anything() end
    end })
end
UIParent, UISpecialFrames, StaticPopupDialogs = anything(), {}, {}
function EnumerateFrames() end

-- The two minimap libraries, as far as the addon uses them.
local launcher, minimapDb
local iconShown = true
local libraries = {
    ["LibDataBroker-1.1"] = { NewDataObject = function(_, _, object) launcher = object return object end },
    ["LibDBIcon-1.0"] = {
        Register = function(_, _, _, db) minimapDb, iconShown = db, not db.hide end,
        Show = function() iconShown = true end,
        Hide = function() iconShown = false end,
    },
}
function LibStub(name) return libraries[name] end
local driverTaken = false
function CreateFrame(kind)
    if kind == "StatusBar" then return clampBar end
    if driverTaken then return anything() end
    driverTaken = true
    return driver
end

local ns = {}
-- The files and their order come from Wane.toc, as they do in the game. The libraries are
-- stood in for above.
local loaded = 0
for line in io.lines("Wane.toc") do
    local file = line:gsub("\r", ""):gsub("\\", "/")
    if file:find("%.lua$") and not file:find("^#") and not file:find("^Libs/") then
        assert(loadfile(file))("Wane", ns)
        loaded = loaded + 1
    end
end
eq(loaded > 0, true, "Wane.toc lists the addon's files")

-- A condition is named in one list (Core.lua) and reported from one of three places.
local listed = {}
for _, name in ipairs(ns.ConditionNames) do
    listed[name] = true
    local sources = (ns.Announced[name] and 1 or 0) + (ns.Lifts[name] and 1 or 0) + (ns.Checks[name] and 1 or 0)
    eq(sources, 1, name .. " is reported from exactly one place")
end
for _, sources in ipairs({ ns.Announced, ns.Lifts, ns.Checks }) do
    for name in pairs(sources) do
        eq(listed[name], true, name .. " is in the list of conditions in Core.lua")
    end
end

local function fire(event) driver.scripts.OnEvent(driver, event) end
local function wait(seconds)
    for _ = 1, seconds * 50 do
        clock = clock + 0.02
        if driver.shown then driver.scripts.OnUpdate(driver, 0.02) end
    end
end
local function alphas()
    local low, high = 1, 0
    for _, name in ipairs(BARS) do
        low, high = math.min(low, _G[name].alpha), math.max(high, _G[name].alpha)
    end
    return low, high
end
local function shown() local low = alphas() return low == 1 end
local function hidden() local _, high = alphas() return high == 0 end

wait(1)
eq(shown(), true, "nothing is touched before login")

fire("PLAYER_LOGIN")
eq(#said, 1, "a new install says how to begin, and a frame this client lacks is not an error")
eq(said[1]:find("/wane", 1, true) ~= nil, true, "naming the command")
eq(minimapDb, WaneDB.minimap, "the minimap button keeps its place in the saved settings")
eq(iconShown, true, "and is shown")
wait(2)
eq(shown(), true, "and hides nothing until a group is switched on")
eq(PlayerFrame.alpha, 1, "whichever group it is")
for _, name in ipairs({ "Bars", "Player", "Resource", "Meter" }) do
    ns.Store(WaneDB, name, nil, "active", true)
end
ns.Rebuild()
wait(0.1)
local low, high = alphas()
eq(low > 0 and high < 1, true, "the bars fade out once their group is on, not snap")
eq(low, high, "and move together")
wait(2)
eq(hidden(), true, "the bars rest hidden")
ns.Store(WaneDB, "Bars", nil, "active", false)
ns.Rebuild()
eq(shown(), true, "switching a group off shows its frames at once")
wait(2)
eq(shown(), true, "and leaves them alone")
eq(PlayerFrame.alpha, 0, "while the other groups carry on")
ns.Store(WaneDB, "Bars", nil, "active", true)
ns.Rebuild()
wait(0.1)
low, high = alphas()
eq(low > 0 and high < 1, true, "switched back on, it fades out again")
wait(2)

-- A frame that only appears later, as one from an addon loaded on demand does, joins its group.
MultiBar7 = fakeFrame()
BARS[#BARS + 1] = "MultiBar7"
wait(1.5)
eq(hidden(), true, "a frame made after login is picked up")

MultiBarLeft.over = true
wait(1)
eq(shown(), true, "hovering one bar shows the whole group")
MultiBarLeft.over = false
wait(5)
eq(hidden(), true, "and they hide again after the mouse leaves")

StanceBar.visible, StanceBar.over = false, true
wait(1)
eq(hidden(), true, "a bar that is not on screen cannot be hovered")
StanceBar.visible, StanceBar.over = true, false

fire("PLAYER_REGEN_DISABLED")
wait(1)
eq(shown(), true, "combat shows the bars")
fire("PLAYER_REGEN_ENABLED")
wait(0.5)
eq(shown(), true, "they linger after combat")
wait(5)
eq(hidden(), true, "then hide")

-- The other groups
eq(PlayerFrame.alpha, 0, "the player frame rests hidden")
hasTarget = true
fire("PLAYER_TARGET_CHANGED")
wait(1)
eq(PlayerFrame.alpha, 1, "a target shows the player frame")
eq(hidden(), true, "and leaves the bars alone")
hasTarget = false
fire("PLAYER_TARGET_CHANGED")
wait(2)
eq(PlayerFrame.alpha, 0, "losing the target hides it")

health = 0.6
fire("UNIT_HEALTH")
wait(0.02)
eq(PlayerFrame.alpha, 1, "missing health shows the player frame at once")
health = 0.975
fire("UNIT_HEALTH")
wait(0.02)
eq(PlayerFrame.alpha, 1, "and keeps it fully shown until the last of the bar")
ns.Store(WaneDB, "Player", "health", "soft", 0.05)
ns.Commit("Player")
wait(3)
eq(math.abs(PlayerFrame.alpha - 0.5) < 1e-9, true, "softened, it fades out over the last of the health")
health = 0.99
wait(0.02)
eq(math.abs(PlayerFrame.alpha - 0.2) < 1e-9, true, "a softened group follows the bar every frame, not only on its events")
health = 1
fire("UNIT_HEALTH")
wait(0.02)
eq(PlayerFrame.alpha, 0, "full health hides it")
mana = 0.2
fire("UNIT_POWER_UPDATE")
wait(0.02)
eq(PlayerFrame.alpha, 1, "missing mana shows it too")
maxMana = 0
fire("UNIT_MAXPOWER")
wait(0.02)
eq(PlayerFrame.alpha, 0, "but not for a class without mana")
mana, maxMana = 1, 100

fire("PLAYER_REGEN_DISABLED")
wait(1)
eq(PersonalResourceDisplayFrame.alpha, 0.7, "a condition's alpha caps how far its group shows")
eq(DamageMeter.alpha, 1, "combat shows the damage meter")
eq(PlayerFrame.alpha, 1, "and the player frame")
fire("PLAYER_REGEN_ENABLED")
wait(5)
eq(PersonalResourceDisplayFrame.alpha + DamageMeter.alpha + PlayerFrame.alpha, 0, "all hide after combat")

PersonalResourceDisplayFrame.AlternatePowerBar.over = true
wait(1)
eq(PersonalResourceDisplayFrame.alpha, 0.7, "a child frame can be a hover area")
PersonalResourceDisplayFrame.AlternatePowerBar.over = false

DamageMeter.over = true
wait(1)
eq(DamageMeter.alpha, 0, "the meter's own frame is not its hover area")
DamageMeter.over = false
DamageMeterSessionWindow1 = fakeFrame()
DamageMeterSessionWindow1.over = true
wait(1)
eq(DamageMeter.alpha, 1, "a hover area made after login still counts")
DamageMeterSessionWindow1.over = false
wait(5)

SlashCmdList.WANE("off")
eq(PlayerFrame.alpha, 1, "turning the addon off shows the other groups too")
eq(shown(), true, "turning the addon off shows everything at once")
eq(WaneDB.enabled, false, "and is remembered")
MultiBarLeft.over = true
wait(1)
MultiBarLeft.over = false
wait(5)
eq(shown(), true, "and leaves it alone")

inCombat = true
SlashCmdList.WANE("ON")
wait(3)
eq(shown(), true, "turned on during combat, the bars stay up")
inCombat = false
fire("PLAYER_REGEN_ENABLED")
wait(5)
eq(hidden(), true, "and hide once it ends")

-- Settings
eq(ns.GroupView("Player").conditions.health.soft, 0.05, "a group's settings can be read")
local reports = #said
ns.Preview("Bars")
wait(0.5)
eq(shown(), true, "a preview shows the group")
wait(5)
eq(hidden(), true, "then lets it go")

ns.Store(WaneDB, "Bars", "combat", "enabled", false)
ns.Store(WaneDB, "Bars", "hover", "alpha", 0.5)
ns.Commit("Bars")
wait(0.5)
local low, high = alphas()
eq(low == 0.5 and high == 0.5, true, "a committed change previews at the group's new peak")
wait(5)
inCombat = true
fire("PLAYER_REGEN_DISABLED")
wait(1)
eq(hidden(), true, "a condition turned off no longer shows the group")
eq(DamageMeter.alpha, 1, "while other groups still follow it")

ns.Reset("Bars")
wait(1)
eq(shown(), true, "resetting a group brings its defaults back, mid-combat included")
eq(WaneDB.groups.Bars.conditions, nil, "and forgets what was saved")
eq(WaneDB.groups.Bars.active, true, "except that the group is switched on")
wait(3)
eq(shown(), true, "combat holds it after the preview ends")
inCombat = false
fire("PLAYER_REGEN_ENABLED")
wait(5)

-- The polled conditions
for _, case in ipairs({
    { "mounted", "mounted", true }, { "instance", "instance", "party" }, { "group", "grouped", true },
    { "resting", "resting", true }, { "casting", "casting", "Fireball" }, { "dead", "dead", true },
    { "pet", "pet", true }, { "modifier", "modifier", true }, { "[group:raid]", "raid", true },
}) do
    local name, key, value = case[1], case[2], case[3]
    ns.Store(WaneDB, "Bars", name, "enabled", true)
    ns.Commit("Bars")
    wait(3)
    eq(hidden(), true, name .. ": hidden while it is not so")
    world[key] = value
    wait(1)
    eq(shown(), true, name .. ": shown while it is")
    world[key] = nil
    wait(1)
    eq(hidden(), true, name .. ": and hidden after")
    ns.Store(WaneDB, "Bars", name, "enabled", false)
end
world.instance = "pvp"
ns.Store(WaneDB, "Bars", "instance", "enabled", true)
ns.Commit("Bars")
wait(3)
eq(hidden(), true, "a battleground is not a dungeon or raid")
world.instance = nil

-- A hide condition overrides what would show the group.
ns.Reset("Bars")
ns.Store(WaneDB, "Bars", "mounted", "enabled", true)
ns.Store(WaneDB, "Bars", "mounted", "hide", true)
ns.Commit("Bars")
wait(3)
inCombat = true
fire("PLAYER_REGEN_DISABLED")
wait(1)
eq(shown(), true, "combat shows the bars")
world.mounted = true
wait(1)
eq(hidden(), true, "but not while a hide condition holds")
world.mounted = nil
wait(1)
eq(shown(), true, "and again once it lets go")
inCombat = false
fire("PLAYER_REGEN_ENABLED")
ns.Reset("Bars")
wait(5)

-- Editing the groups
ns.AddGroup(WaneDB, ns.groups, "Map")
Minimap = fakeFrame()
ns.AddFrame(WaneDB, ns.groups, "Map", "Minimap")
ns.Store(WaneDB, "Map", "hover", "enabled", true)
ns.Rebuild()
eq(hidden(), true, "editing one group does not disturb the others")
wait(2)
eq(Minimap.alpha, 0, "a new group hides its frame")
Minimap.over = true
wait(1)
eq(Minimap.alpha, 1, "and shows it on its conditions")
Minimap.over = false
wait(3)

-- A typed name can match a global that is not a frame. It is treated like a frame not found yet.
local notFrames = { "OKAY", "FrameCount.x", "GameFontNormal", "." }
OKAY, FrameCount, GameFontNormal = "Okay", 3, { SetAlpha = function() error("a font was faded") end }
for _, path in ipairs(notFrames) do ns.AddFrame(WaneDB, ns.groups, "Map", path) end
ns.Rebuild()
Minimap.over = true
wait(1)
eq(Minimap.alpha, 1, "a name that is not a frame does not stop the fading")
for _, path in ipairs(notFrames) do eq(ns.Find(path), nil, path .. " is not found as a frame") end
Minimap.over = false
for _, path in ipairs(notFrames) do ns.RemoveFrame(WaneDB, ns.groups, "Map", path) end
ns.Rebuild()
wait(3)

ns.RenameGroup(WaneDB, ns.groups, "Bars", "Action")
ns.Rebuild({ Action = "Bars" })
wait(0.02)
eq(hidden(), true, "a renamed group carries on where it was")
eq(ns.GroupView("Action").conditions.combat.enabled, true, "under its new name")

ns.RemoveFrame(WaneDB, ns.groups, "Map", "Minimap")
ns.Rebuild()
eq(Minimap.alpha, 1, "a frame taken out of its group is shown again")
ns.DeleteGroup(WaneDB, ns.groups, "Action")
ns.Rebuild()
eq(shown(), true, "as are the frames of a deleted group")
wait(2)
eq(shown(), true, "which stay that way")

ns.RestoreDefaults(WaneDB)
ns.Rebuild()
wait(3)
eq(shown(), true, "restoring the defaults brings the starter groups back, switched off")
eq(ns.GroupView("Bars").active, false, "as they are on a new install")

-- The minimap button
launcher.OnClick(nil, "RightButton")
eq(WaneDB.enabled, false, "right-clicking the minimap button switches the addon off")
eq(shown(), true, "which shows everything")
launcher.OnClick(nil, "RightButton")
eq(WaneDB.enabled, true, "and on again")
wait(3)
launcher.OnClick(nil, "LeftButton")
launcher.OnClick(nil, "LeftButton")
local lines = {}
launcher.OnTooltipShow({ AddLine = function(_, text) lines[#lines + 1] = text end })
eq(lines[1], "Wane", "the tooltip names the addon")
ns.SetMinimapShown(false)
eq(iconShown, false, "the button can be hidden")
eq(WaneDB.minimap.hide, true, "which is remembered")
eq(ns.IsMinimapShown(), false, "and can be asked")
ns.SetMinimapShown(true)
eq(iconShown, true, "and brought back")

ns.PickFrame(function() end)
SlashCmdList.WANE("")
SlashCmdList.WANE("")
reports = #said
SlashCmdList.WANE("sideways")
eq(#said, reports + 1, "an unknown command explains itself")

print = nil
io.write(("smoke_test: %d checks passed\n"):format(count))
