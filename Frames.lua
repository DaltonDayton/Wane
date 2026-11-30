local _, ns = ...

-- Working out how a frame the player points at can be found again next session.
-- globals is _G; it is passed in so this runs outside the client.

local secret = issecretvalue or function() return false end

-- A global name, or a parent's path and the key the parent keeps the frame under.
-- nil for a frame that cannot be found again.
function ns.PathOf(frame, globals)
    local name = frame:GetName()
    if name and globals[name] == frame then return name end
    local parent = frame:GetParent()
    local parentPath = parent and ns.PathOf(parent, globals)
    if not parentPath then return nil end
    local found
    for key, value in pairs(parent) do
        if type(key) == "string" and not secret(value) and value == frame and (not found or key < found) then
            found = key
        end
    end
    return found and parentPath .. "." .. found
end

local function isScreen(frame, globals)
    return frame == globals.UIParent or frame == globals.WorldFrame
end

-- The frame and each of its parents that can be saved, innermost first.
function ns.Chain(frame, globals)
    local chain = {}
    while frame and not isScreen(frame, globals) do
        local path = ns.PathOf(frame, globals)
        if path then chain[#chain + 1] = { frame = frame, path = path } end
        frame = frame:GetParent()
    end
    return chain
end

-- Of the frames under the cursor, the smallest that can be saved is the one being pointed at.
-- Between two the same size, the one with the shorter path is the outer one.
function ns.Smallest(frames, globals)
    local best, bestArea, bestPath
    for _, frame in ipairs(frames) do
        local width, height = frame:GetWidth(), frame:GetHeight()
        local path = not isScreen(frame, globals) and not secret(width) and not secret(height)
            and ns.PathOf(frame, globals)
        if path then
            local area = width * height
            if not best or area < bestArea or (area == bestArea and #path < #bestPath) then
                best, bestArea, bestPath = frame, area, path
            end
        end
    end
    return best
end
