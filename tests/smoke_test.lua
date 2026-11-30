-- Run from the addon root: lua tests/smoke_test.lua
-- Loads the whole addon against a fake client and walks the bars through login, hover and combat.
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

local driver = { scripts = {}, shown = true }
function driver:SetScript(script, handler) self.scripts[script] = handler end
function driver:RegisterEvent() end
function driver:Hide() self.shown = false end
function driver:Show() self.shown = true end
function driver:SetShown(shown) self.shown = shown end
function CreateFrame() return driver end

local ns = {}
for _, file in ipairs({ "Core.lua", "Config.lua", "Wane.lua" }) do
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
eq(#said, 1, "the missing bar is reported once")
eq(said[1]:find("MultiBar7", 1, true) ~= nil, true, "and named")
wait(0.1)
local low, high = alphas()
eq(low > 0 and high < 1, true, "the bars fade out after login, not snap")
eq(low, high, "and move together")
wait(2)
eq(hidden(), true, "the bars rest hidden")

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

SlashCmdList.WANE("")
eq(shown(), true, "turning the addon off shows everything at once")
MultiBarLeft.over = true
wait(1)
MultiBarLeft.over = false
wait(5)
eq(shown(), true, "and leaves it alone")

inCombat = true
SlashCmdList.WANE("")
wait(3)
eq(shown(), true, "turned on during combat, the bars stay up")
inCombat = false
fire("PLAYER_REGEN_ENABLED")
wait(5)
eq(hidden(), true, "and hide once it ends")

print = nil
io.write(("smoke_test: %d checks passed\n"):format(count))
