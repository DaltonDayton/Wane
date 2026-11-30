-- Run from the addon root: lua tests/frames_test.lua
local ns = {}
assert(loadfile("Frames.lua"))("Wane", ns)

local count = 0
local function eq(got, want, label)
    count = count + 1
    assert(got == want, ("%s: want %s, got %s"):format(label, tostring(want), tostring(got)))
end

local function frame(name, parent, width, height)
    return {
        GetName = function() return name end,
        GetParent = function() return parent end,
        GetWidth = function() return width or 10 end,
        GetHeight = function() return height or 10 end,
    }
end

local globals = {}
globals.UIParent = frame("UIParent")
globals.Bar = frame("Bar", globals.UIParent, 400, 40)
globals.BarButton1 = frame("BarButton1", globals.Bar, 40, 40)
local cooldown = frame(nil, globals.BarButton1, 40, 40)
globals.BarButton1.cooldown = cooldown
globals.BarButton1.Cooldown = cooldown
local glow = frame(nil, cooldown, 20, 20)
cooldown.Glow = glow
local loose = frame(nil, globals.Bar, 5, 5)          -- its parent holds no key for it
local orphan = frame(nil, nil, 5, 5)
local impostor = frame("Bar", globals.UIParent, 5, 5) -- named, but the global is another frame
local onLoose = frame(nil, loose, 2, 2)
loose.Child = onLoose

-- PathOf: how to find a frame again next session.
eq(ns.PathOf(globals.Bar, globals), "Bar", "a global frame is its name")
eq(ns.PathOf(cooldown, globals), "BarButton1.Cooldown", "a keyed child hangs off its parent, by the first key in order")
eq(ns.PathOf(glow, globals), "BarButton1.Cooldown.Glow", "at any depth")
eq(ns.PathOf(loose, globals), nil, "a nameless frame its parent has no key for cannot be found again")
eq(ns.PathOf(onLoose, globals), nil, "nor can anything under it")
eq(ns.PathOf(orphan, globals), nil, "nor a nameless frame with no parent")
eq(ns.PathOf(impostor, globals), nil, "a name that leads to another frame is no use")

-- Chain: the frame and each parent that can be saved, innermost first, stopping short of the screen.
local chain = ns.Chain(glow, globals)
eq(#chain, 4, "four steps")
eq(chain[1].path .. " " .. chain[2].path .. " " .. chain[3].path .. " " .. chain[4].path,
    "BarButton1.Cooldown.Glow BarButton1.Cooldown BarButton1 Bar", "from the frame outward")
eq(chain[1].frame, glow, "each step carries its frame")
chain = ns.Chain(onLoose, globals)
eq(chain[1].path, "Bar", "steps that cannot be saved are skipped")

-- Smallest: of the frames under the cursor, the smallest that can be saved is what is being pointed at.
eq(ns.Smallest({ globals.Bar, globals.BarButton1, glow, loose, globals.UIParent }, globals), glow, "the smallest")
eq(ns.Smallest({ globals.Bar, loose }, globals), globals.Bar, "ignoring what cannot be saved")
eq(ns.Smallest({ globals.Bar, globals.UIParent }, globals), globals.Bar, "and the screen itself")
eq(ns.Smallest({ cooldown, globals.BarButton1 }, globals), globals.BarButton1, "of two the same size, the outer one")
eq(ns.Smallest({ loose }, globals), nil, "nothing if none can be saved")

print(("frames_test: %d checks passed"):format(count))
