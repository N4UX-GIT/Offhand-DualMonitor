-- Bridges/Grid2/Bridge.lua: inert loads; the raid frame container moved from Grid2's fresh-install
-- spot onto the game rectangle (left and right layouts, a shorter game, a frame scale), at once
-- after RestorePosition; a save without a drag (slider, anchor change) never keeps the moved spot;
-- a slider spot, a drag and a detached-header layout are left alone; nothing moves in combat;
-- unspanned goes back; Grid2 loaded after the bridge, and its table absent.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/Grid2/Bridge.lua"
local ID = "Grid2"
local LOADED = { loaded = { Grid2 = true } }

local function Expect(frame, want, message)
    local got = Client.Point(frame)
    assert(got == want, string.format("%s: expected %s, got %s", message, want, got))
end

local function Near(a, b)
    return type(a) == "number" and math.abs(a - b) < 0.01
end

local function Saved(p, x, y, message)
    assert(Near(p.PosX, x) and Near(p.PosY, y), string.format("%s: expected %s,%s, got %s,%s",
        message, tostring(x), tostring(y), tostring(p.PosX), tostring(p.PosY)))
end

local function Listed()
    for _, id in ipairs(Client.addon.Bridges:List()) do
        if id == ID then return true end
    end
    return false
end

local function Inert(options, message)
    Client.Reset(options)
    _G.Grid2Layout = nil
    Client.LoadOffhand()
    Client.Load(PATH)
    local frames, timers, tickers, slashes = Client.Counts()
    assert(frames == 0 and timers == 0 and tickers == 0 and slashes == 0,
        message .. ": the bridge must create no frame, timer, ticker or slash command")
    assert(not Listed(), message .. ": the bridge must not register")
end

local function Diag(token, message)
    local text = Client.Diagnostics() or ""
    assert(string.find(text, token, 1, true), string.format("%s: expected %s in %s", message, token, text))
end

-- Mock frames have no layout: works out the rectangle (in the frame's own units) from its one anchor
-- on UIParent, as the client would for GetLeft/GetTop, held inside the screen when clamped.
local function Place(f)
    local point, _, relPoint, x, y = f:GetPoint(1)
    local k = UIParent:GetEffectiveScale() / f:GetEffectiveScale()
    local sw, sh = UIParent:GetWidth() * k, UIParent:GetHeight() * k
    local w, h = f:GetWidth(), f:GetHeight()
    local function at(p, horizontal, size, full)
        local low, high = horizontal and "LEFT" or "BOTTOM", horizontal and "RIGHT" or "TOP"
        return (p:find(low) and 0) or (p:find(high) and full) or full / 2,
            (p:find(low) and 0) or (p:find(high) and size) or size / 2
    end
    local rx = at(relPoint, true, w, sw)
    local _, ax = at(point, true, w, sw)
    local ry = at(relPoint, false, h, sh)
    local _, ay = at(point, false, h, sh)
    f.left = rx + x - ax
    f.bottom = ry + y - ay
    if f.clamped then
        f.left = math.max(0, math.min(f.left, sw - w))
        f.bottom = math.max(0, math.min(f.bottom, sh - h))
    end
    f.right = f.left + w
    f.top = f.bottom + h
end

-- The mock Grid2Layout: its profile and RestorePosition / SavePosition / GetFramePosition as in
-- GridLayout.lua. The container is created CENTER (OnModuleInitialize) and holds secure headers.
local function NewGrid2()
    local f = Client.Frame("Grid2LayoutFrame", UIParent, { protected = true })
    f:SetSize(300, 200)
    f.clamped = true                                -- UpdateFrame: SetClampedToScreen(p.clamp), on by default
    f:SetPoint("CENTER", UIParent, "CENTER")
    local p = { anchor = "TOPLEFT", PosX = 500, PosY = -200, ScaleSize = 1, Positions = {} }
    local layout = { db = { profile = p }, frame = f }
    function layout:GetFramePosition(frame)
        local s = frame:GetEffectiveScale()
        if frame.headerPosKey then
            local pos = p.Positions[frame.headerPosKey]
            if pos then return pos[1], pos[2] / s, pos[3] / s end
            p.Positions[frame.headerPosKey] = { p.anchor, p.PosX, p.PosY }
        end
        return p.anchor, p.PosX / s, p.PosY / s
    end
    function layout:RestorePosition()
        if InCombatLockdown() then return end
        f:SetScale(p.ScaleSize)
        local a, x, y = self:GetFramePosition(f)
        f:ClearAllPoints()
        f:SetPoint(a, x, y)
    end
    function layout:SavePosition(header)
        local frame = header or f
        Place(frame)
        local a = frame.headerAnchor or p.anchor
        local s = frame:GetEffectiveScale()
        local t = UIParent:GetEffectiveScale()
        local x = (a:find("LEFT") and frame:GetLeft() * s) or
            (a:find("RIGHT") and frame:GetRight() * s - UIParent:GetWidth() * t) or
            (frame:GetLeft() + frame:GetWidth() / 2) * s - UIParent:GetWidth() / 2 * t
        local y = (a:find("BOTTOM") and frame:GetBottom() * s) or
            (a:find("TOP") and frame:GetTop() * s - UIParent:GetHeight() * t) or
            (frame:GetTop() - frame:GetHeight() / 2) * s - UIParent:GetHeight() / 2 * t
        if frame.headerPosKey then
            p.Positions[frame.headerPosKey] = { a, x, y }
        else
            p.PosX, p.PosY = x, y
        end
    end
    _G.Grid2Layout = layout
    return layout, f, p
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Grid2 is not loaded, and on a non-Forever client
Inert(nil, "without Grid2")
Inert({ loaded = { Grid2 = true }, toc = 120107 }, "on a non-Forever client")

-- 3. The game on the left: the fresh-install TOPLEFT spot is already on it
Client.Reset(LOADED)
Client.LoadOffhand()
local layout, frame, p = NewGrid2()
Client.Load(PATH)
assert(Listed(), "the bridge must register when Grid2 is loaded on Forever")
Client.Tick()
Expect(frame, "CENTER>CENTER 0.0,0.0", "the container before Grid2's first layout must be left alone")
layout:RestorePosition()
Expect(frame, "TOPLEFT>TOPLEFT 500.0,-200.0", "on the left game the fresh-install spot needs no move")
Diag("Grid2Anchors=0/1", "diagnostics must count no moved container")

-- 4. A shorter game on the left moves the container down with the game's top edge
Client.rect = { 0, 0, 2560, 1200 }
Client.Tick()
Expect(frame, "TOPLEFT>TOPLEFT 500.0,-440.0", "the container must follow the game's top edge")
Saved(p, 500, -200, "a fit must not change Grid2's saved spot")

-- 5. The game on the right half: moved by its left edge
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(frame, "TOPLEFT>TOPLEFT 3060.0,-200.0", "the container must move to the game on the right")
Diag("Grid2Anchors=1/1", "diagnostics must count the moved container")

-- 6. A layout reload re-anchors it to the saved spot; the RestorePosition post-hook fits it at once
layout:RestorePosition()
Expect(frame, "TOPLEFT>TOPLEFT 3060.0,-200.0", "the container must be fitted right after RestorePosition")

-- 7. A save without a drag (the slider's SavePosition) would store the moved spot: written back
layout:SavePosition()
Saved(p, 500, -200, "a save of the moved container must leave Grid2's fresh-install spot")
Diag("Grid2Saves=1", "diagnostics must count the kept save")
Expect(frame, "TOPLEFT>TOPLEFT 3060.0,-200.0", "the save must not move the container")

-- 8. A detached header's save is not this spot
local header = Client.Frame("Grid2LayoutHeader1", frame)
header:SetSize(100, 100)
header:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 3100, -500)
header.headerPosKey = "By Group2"
layout:SavePosition(header)
Saved(p, 500, -200, "a detached header's save must not touch PosX, PosY")
Diag("Grid2Saves=1", "a detached header's save must not count")

-- 9. The slider sets another spot: left alone, and saved as the player set it
p.PosY = -300
layout:RestorePosition()
layout:SavePosition()
Expect(frame, "TOPLEFT>TOPLEFT 500.0,-300.0", "a slider spot must be left alone")
Saved(p, 500, -300, "a slider spot must be saved as set")
Client.Tick()
Expect(frame, "TOPLEFT>TOPLEFT 500.0,-300.0", "a slider spot must stay left alone")

-- 10. A Layout Anchor change saves first (GridGeneral.lua): what Grid2 would store for the
-- unmoved container, then RestorePosition puts it there with the new anchor
p.PosY = -200
layout:RestorePosition()
Expect(frame, "TOPLEFT>TOPLEFT 3060.0,-200.0", "back at the fresh-install spot the container must be fitted")
p.anchor = "CENTER"
layout:SavePosition()
Saved(p, 500 + 150 - 2560, 1240 - 100 - 720, "an anchor change must save the unmoved spot in CENTER units")
layout:RestorePosition()
Expect(frame, "CENTER>CENTER -1910.0,420.0", "a re-anchored container must be left alone")
Client.Tick()
Expect(frame, "CENTER>CENTER -1910.0,420.0", "a re-anchored container must stay left alone")
p.anchor, p.PosX, p.PosY = "TOPLEFT", 500, -200
layout:RestorePosition()
Expect(frame, "TOPLEFT>TOPLEFT 3060.0,-200.0", "the fresh-install spot again must be fitted")

-- 11. Nothing moves in combat; a save in combat (sliders work in combat) still keeps the spot
Client.combat = true
Client.rect = { 2560, 0, 5120, 1200 }
Client.Tick()
Expect(frame, "TOPLEFT>TOPLEFT 3060.0,-200.0", "in combat the container must not move")
layout:RestorePosition()
p.PosY = -260
layout:SavePosition()
Saved(p, 500, -200, "a save in combat of the moved container must leave the fresh-install spot")
Expect(frame, "TOPLEFT>TOPLEFT 3060.0,-200.0", "a save in combat must not move the container")
Client.combat = false
Client.Tick()
Expect(frame, "TOPLEFT>TOPLEFT 3060.0,-440.0", "after combat the container must follow the game")

-- 12. A drag is the player's: saved and left alone
frame:ClearAllPoints()
frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 3200, -250)
layout:SavePosition()
layout:RestorePosition()
Saved(p, 3200, -250, "a drag must be saved as dragged")
Client.Tick()
Expect(frame, "TOPLEFT>TOPLEFT 3200.0,-250.0", "a dragged container must be left alone")
p.PosX, p.PosY = 500, -200
layout:RestorePosition()
Expect(frame, "TOPLEFT>TOPLEFT 3060.0,-440.0", "the fresh-install spot must be fitted again")

-- 13. Unspanned: back to Grid2's spot
Client.spanned = false
Client.Tick()
Expect(frame, "TOPLEFT>TOPLEFT 500.0,-200.0", "unspanned, the container must go back to Grid2's spot")
Diag("Grid2Anchors=0/1", "unspanned, diagnostics must count no moved container")
Client.spanned = true
Client.Tick()
Expect(frame, "TOPLEFT>TOPLEFT 3060.0,-440.0", "respanned, the container must move again")

-- 14. A layout with detached headers keeps its spot in profile.Positions: left alone
frame.headerPosKey = "By Group"
layout:RestorePosition()
Expect(frame, "TOPLEFT>TOPLEFT 500.0,-200.0", "a detached-header layout must not be fitted after RestorePosition")
Client.Tick()
Expect(frame, "TOPLEFT>TOPLEFT 500.0,-200.0", "a detached-header layout must stay left alone")
layout:SavePosition()
assert(p.Positions["By Group"][2] == 500 and p.Positions["By Group"][3] == -200,
    "a detached-header layout must save its unmoved spot")
frame.headerPosKey = nil
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 15. A frame scale: Grid2 divides by the effective scale, the fitter shifts in frame units
Client.Reset(LOADED)
Client.LoadOffhand()
layout, frame, p = NewGrid2()
p.ScaleSize = 1.25
Client.Load(PATH)
Client.rect = { 2560, 0, 5120, 1440 }
layout:RestorePosition()
Expect(frame, "TOPLEFT>TOPLEFT 2448.0,-160.0", "a scaled container must move by the game's left edge in its own units")
layout:SavePosition()
Saved(p, 500, -200, "a scaled container's save must leave the fresh-install spot")

-- 16. A container wider than the room right of the moved spot is clamped by the screen edge; an
-- anchor change then measures the clamped frame, and the unmoved spot is still what is saved
Client.Reset(LOADED)
Client.LoadOffhand()
layout, frame, p = NewGrid2()
frame:SetSize(2200, 200)
Client.Load(PATH)
Client.rect = { 2560, 0, 5120, 1440 }
layout:RestorePosition()
Expect(frame, "TOPLEFT>TOPLEFT 3060.0,-200.0", "a wide container must be fitted")
p.anchor = "CENTER"
layout:SavePosition()
assert(frame.left == 2920, "the mock must clamp the wide container")
Saved(p, 500 + 1100 - 2560, 1240 - 100 - 720, "a clamped container's save must leave the unmoved spot")
layout:RestorePosition()
Expect(frame, "CENTER>CENTER -960.0,420.0", "the re-anchored wide container must be left alone")

-- 17. Grid2 loaded after the bridge: picked up by the next tick, hooks included
Client.Reset(LOADED)
_G.Grid2Layout = nil
Client.LoadOffhand()
Client.rect = { 2560, 0, 5120, 1440 }
Client.Load(PATH)
Client.Tick()
layout, frame, p = NewGrid2()
Client.Tick()
layout:RestorePosition()
Expect(frame, "TOPLEFT>TOPLEFT 3060.0,-200.0", "a container made after load must be fitted after RestorePosition")
layout:SavePosition()
Saved(p, 500, -200, "the late SavePosition hook must keep the fresh-install spot")

-- 18. Grid2Layout without its db (or absent): no error, no save
Client.Reset(LOADED)
Client.LoadOffhand()
layout, frame, p = NewGrid2()
layout.db = nil
Client.Load(PATH)
Client.rect = { 2560, 0, 5120, 1440 }
layout:RestorePosition()
Client.Tick()
Diag("Grid2Saves=0", "without a profile nothing must be written")
_G.Grid2Layout = nil
Client.Tick()
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: Grid2 bridge (inert loads, fresh-install spot fit, saves kept, slider, anchor change, drag, combat, unspanned, detached, scale, late load)")
