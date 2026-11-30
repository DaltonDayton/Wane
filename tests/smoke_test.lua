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
function UnitExists() return hasTarget end
function UnitPowerMax() return maxMana end
function issecretvalue() return false end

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
function UnitHealthPercent(_, _, curve) return step(curve, health) end
function UnitPowerPercent(_, _, _, curve) return step(curve, mana) end

local function fakeFrame()
    return {
        alpha = 1, visible = true, over = false,
        SetAlpha = function(self, alpha) self.alpha = alpha end,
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
    SetMinMaxValues = function(self, low, high) self.low, self.high = low, high end,
    SetValue = function(self, value) self.value = math.max(self.low, math.min(self.high, value)) end,
    GetValue = function(self) return self.value end,
}
-- The settings window is only checked for running without an error: its frames accept any
-- call and hand back more of the same.
local function anything()
    return setmetatable({}, { __index = function() return function() return anything() end end })
end
UIParent, UISpecialFrames, StaticPopupDialogs = anything(), {}, {}
function EnumerateFrames() end
local driverTaken = false
function CreateFrame(kind)
    if kind == "StatusBar" then return clampBar end
    if driverTaken then return anything() end
    driverTaken = true
    return driver
end

local ns = {}
for _, file in ipairs({ "Core.lua", "Config.lua", "Secret.lua", "Groups.lua", "Frames.lua", "Wane.lua", "Window.lua", "Picker.lua" }) do
    assert(loadfile(file))("Wane", ns)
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
eq(#said, 0, "a frame this client lacks is not an error")
wait(0.1)
local low, high = alphas()
eq(low > 0 and high < 1, true, "the bars fade out after login, not snap")
eq(low, high, "and move together")
wait(2)
eq(hidden(), true, "the bars rest hidden")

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
eq(WaneDB.groups.Bars, nil, "and forgets what was saved")
wait(3)
eq(shown(), true, "combat holds it after the preview ends")
inCombat = false
fire("PLAYER_REGEN_ENABLED")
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
eq(hidden(), true, "restoring the defaults brings the starter groups back")

ns.PickFrame(function() end)
SlashCmdList.WANE("")
SlashCmdList.WANE("")
reports = #said
SlashCmdList.WANE("sideways")
eq(#said, reports + 1, "an unknown command explains itself")

print = nil
io.write(("smoke_test: %d checks passed\n"):format(count))
