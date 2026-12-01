-- Bridges/Decursive/Bridge.lua: the first-run spots Decursive saves from the whole spanned screen
-- are rewritten as the same spots of the game rectangle (not in combat, not a dragged spot), and a
-- spot still at the bridge's last write follows the geometry: the whole screen's first-run spot
-- once unspanned (also with a smaller UIParent and across a reload), a moved game rectangle, the
-- game again on respan, with no repeated writes. The list windows, the memorial window and the
-- "/dcrreset" spots follow the game rectangle, the micro-unit frames are not touched in combat,
-- dragged frames are left alone, and the bridge is inert when not active.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/Decursive/Bridge.lua"
local ID = "Decursive"
local LOADED = { loaded = { Decursive = true } }

local function Registered()
    for _, id in ipairs(Client.addon.Bridges:List()) do
        if id == ID then return true end
    end
    return false
end

local function Inert(options, label)
    Client.Reset(options)
    Client.LoadOffhand()
    Client.Load(PATH)
    local frames, timers, tickers, slashes = Client.Counts()
    assert(frames == 0 and timers == 0 and tickers == 0 and slashes == 0,
        label .. ": the bridge must create no frame, timer, ticker or slash command")
    assert(not Registered(), label .. ": the bridge must not register")
end

local function Expect(frame, want, message)
    local got = Client.Point(frame)
    assert(got == want, string.format("%s: expected %s, got %s", message, want, got))
end

local function Diag(want, message)
    local diag = Client.Diagnostics() or ""
    assert(diag:find(want, 1, true), message .. ", got " .. diag)
end

local function Saved(a, b, x, y, message)
    assert(a == x and b == y, string.format("%s: expected %s,%s, got %s,%s",
        message, tostring(x), tostring(y), tostring(a), tostring(b)))
end

-- The mock Decursive: DecursiveRootTable.Dcr with its AceDB profile, D:PlaceLL, MicroUnitF:Place
-- and D:ResetWindow as in Decursive.lua and Dcr_DebuffsFrame.lua (without their on-screen checks).
local function NewDecursive()
    local bar = Client.Frame("DecursiveMainBar", UIParent)
    bar:SetPoint("TOP", UIParent, "TOP", 0, -50)
    local muf = Client.Frame("DcrMUFsContainer", UIParent)
    muf:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 200, 250)
    local priority = Client.Frame("DecursivePriorityListFrame", UIParent, { shown = false })
    priority:SetPoint("CENTER", UIParent, "CENTER", -85, 0)
    local skip = Client.Frame("DecursiveSkipListFrame", UIParent, { shown = false })
    skip:SetPoint("CENTER", UIParent, "CENTER", 85, 0)
    local populate = Client.Frame("DecursivePopulateListFrame", UIParent, { shown = false })
    populate:SetPoint("CENTER", UIParent, "CENTER", 0, 305)

    local D = { profile = { MainBarX = false, MainBarY = false }, places = 0 }
    function D:PlaceLL()
        local s = UIParent:GetEffectiveScale()
        local x, y = self.profile.MainBarX, self.profile.MainBarY
        if not x or not y then
            x = UIParent:GetWidth() * s / 2
            y = -(UIParent:GetHeight() * s) / 8
            self.profile.MainBarX, self.profile.MainBarY = x, y
        end
        local k = bar:GetEffectiveScale()
        bar:ClearAllPoints()
        bar:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x / k, y / k)
    end
    D.MicroUnitF = { Frame = muf, UnitShown = 5 }
    function D.MicroUnitF:Place()
        if InCombatLockdown() then return false end
        local s = UIParent:GetEffectiveScale()
        local x, y = D.profile.DebuffsFrameContainer_x, D.profile.DebuffsFrameContainer_y
        if not x or not y then
            x = UIParent:GetWidth() * s - UIParent:GetWidth() * s / 4
            y = UIParent:GetHeight() * s - UIParent:GetWidth() * s / 5
            D.profile.DebuffsFrameContainer_x, D.profile.DebuffsFrameContainer_y = x, y
        end
        D.places = D.places + 1
        self.Frame:ClearAllPoints()
        self.Frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / self.Frame:GetEffectiveScale(), y / self.Frame:GetEffectiveScale())
        return true
    end
    function D:ResetWindow()
        bar:ClearAllPoints()
        bar:SetPoint("CENTER", UIParent)
        for _, list in ipairs({ priority, skip, populate }) do
            list:ClearAllPoints()
            list:SetPoint("CENTER", UIParent)
        end
        muf:ClearAllPoints()
        muf:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
    DecursiveRootTable = { Dcr = D }
    return D, bar, muf, priority, skip, populate
end

-- Offhand's profile (where the bridge records its writes) outlives a reload: pass the same table.
local function World(options, offhandProfile)
    Client.Reset(options)
    Client.LoadOffhand()
    Client.addon.db = offhandProfile or {}
    return NewDecursive()
end

-- The frame's one anchor lies inside UIParent (TOPLEFT offsets count down from the top).
local function OnScreen(frame, message)
    local point, _, _, x, y = frame:GetPoint(1)
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    if point == "TOPLEFT" then y = h + y end
    assert(x >= 0 and x < w and y >= 0 and y < h,
        string.format("%s: %s is outside the %sx%s screen", message, Client.Point(frame), tostring(w), tostring(h)))
end

local function Unspan(width)
    Client.spanned = false
    UIParent:SetSize(width, 1440)
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Decursive is not loaded
Inert({}, "Decursive not loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { Decursive = true }, toc = 120107 }, "retail client")

-- 4. Active, game on the left half (5120x1440, scale 1). First run under the span saves the bar at
-- 2560,-180 and the micro-unit frames at 3840,416; on the game rectangle they are 1280,-180 and
-- 2560 * 3 / 4 = 1920, 1440 - 2560 / 5 = 928. List windows: CENTER delta -1280,0.
local D, bar, muf, priority, skip, populate = World(LOADED)
D:PlaceLL()
D.MicroUnitF:Place()
Saved(D.profile.MainBarX, D.profile.MainBarY, 2560, -180, "Decursive's own first run saves the seam spot")
Client.Load(PATH)
assert(Registered(), "the bridge must register when Decursive is loaded on Forever")
Saved(D.profile.MainBarX, D.profile.MainBarY, 1280, -180, "the bar's first-run spot must be repaired")
Saved(D.profile.DebuffsFrameContainer_x, D.profile.DebuffsFrameContainer_y, 1920, 928,
    "the micro-unit frames' first-run spot must be repaired")
Expect(bar, "TOPLEFT>TOPLEFT 1280.0,-180.0", "the bar must be placed again from the repaired spot")
Expect(muf, "BOTTOMLEFT>BOTTOMLEFT 1920.0,928.0", "the micro-unit frames must be placed again")
Client.Tick()
Expect(priority, "CENTER>CENTER -1365.0,0.0", "the priority list must move to the game rectangle")
Expect(skip, "CENTER>CENTER -1195.0,0.0", "the skip list must move to the game rectangle")
Expect(populate, "CENTER>CENTER -1280.0,305.0", "the populate list must move to the game rectangle")
Diag("DecursiveAnchors=3/6 DecursiveResets=0/3 DecursiveRepairs=2", "diagnostics must count moves and repairs")
local places = D.places
Client.Tick()
Diag("DecursiveRepairs=2", "a repaired spot must not be repaired again")
assert(D.places == places, "a repaired spot must not be placed again on a tick")

-- 5. The memorial window, made after the bridge loaded, is picked up by the next tick.
D.MemoriumFrame = Client.Frame(nil, UIParent)
D.MemoriumFrame:SetPoint("CENTER", 0, 0)
Client.Tick()
Expect(D.MemoriumFrame, "CENTER>CENTER -1280.0,0.0", "the memorial window made later must be moved")

-- 8a. "/dcrreset" centres everything; each frame moves to the game centre, the micro-unit frames
-- only out of combat.
Client.combat = true
D:ResetWindow()
Client.Tick()
Expect(bar, "CENTER>CENTER -1280.0,0.0", "the reset bar must move")
Expect(priority, "CENTER>CENTER -1280.0,0.0", "the reset priority list must move")
Expect(skip, "CENTER>CENTER -1280.0,0.0", "the reset skip list must move")
Expect(populate, "CENTER>CENTER -1280.0,0.0", "the reset populate list must move")
Expect(muf, "CENTER>CENTER 0.0,0.0", "the micro-unit frames must not move in combat")
Client.combat = false
Client.Tick()
Expect(muf, "CENTER>CENTER -1280.0,0.0", "the reset micro-unit frames must move after combat")
Client.Tick()
Expect(priority, "CENTER>CENTER -1280.0,0.0", "the two fitters must not fight over a reset list")
Diag("DecursiveResets=3/3", "the reset lists must be counted")

-- 6. A dragged list window is left alone; unspanned puts moved frames back.
skip:ClearAllPoints()
skip:SetPoint("CENTER", UIParent, "CENTER", 600, 100)
Client.Tick()
Expect(skip, "CENTER>CENTER 600.0,100.0", "a list window the player dragged must be left alone")
Client.spanned = false
Client.Tick()
Expect(bar, "CENTER>CENTER 0.0,0.0", "unspanned must put the bar back at the reset spot")
Expect(priority, "CENTER>CENTER 0.0,0.0", "unspanned must put the reset list back")
Expect(muf, "CENTER>CENTER 0.0,0.0", "unspanned must put the micro-unit frames back")
Expect(D.MemoriumFrame, "CENTER>CENTER 0.0,0.0", "unspanned must put the memorial window back")
Expect(skip, "CENTER>CENTER 600.0,100.0", "unspanned must leave the dragged list alone")
Saved(D.profile.MainBarX, D.profile.MainBarY, 2560, -180, "unspanned must give the bar Decursive's own first-run spot back")
Saved(D.profile.DebuffsFrameContainer_x, D.profile.DebuffsFrameContainer_y, 3840, 416,
    "unspanned must give the micro-unit frames Decursive's own first-run spot back")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 7. The game on the right half: first-run spots become 2560 + 1280 = 3840,-180 and
-- 2560 + 1920 = 4480,928; list windows: CENTER delta 1280,0.
D, bar, muf, priority, skip, populate = World(LOADED)
Client.rect = { 2560, 0, 5120, 1440 }
Client.Load(PATH)
D:PlaceLL()
D.MicroUnitF:Place()
Client.Tick()
Saved(D.profile.MainBarX, D.profile.MainBarY, 3840, -180, "the bar's spot must be repaired on the right half")
Expect(bar, "TOPLEFT>TOPLEFT 3840.0,-180.0", "the bar must be placed on the right half")
Expect(muf, "BOTTOMLEFT>BOTTOMLEFT 4480.0,928.0", "the micro-unit frames must be placed on the right half")
Expect(priority, "CENTER>CENTER 1195.0,0.0", "the priority list must follow the game to the right half")
Expect(populate, "CENTER>CENTER 1280.0,305.0", "the populate list must follow the game to the right half")

-- 8b. No repair in combat or while not spanned; a dragged spot is never repaired.
D, bar, muf = World(LOADED)
Client.Load(PATH)
Client.combat = true
D:PlaceLL()
Client.Tick()
Saved(D.profile.MainBarX, D.profile.MainBarY, 2560, -180, "no repair in combat")
Client.combat = false
Client.spanned = false
Client.Tick()
Saved(D.profile.MainBarX, D.profile.MainBarY, 2560, -180, "no repair while not spanned")
Client.spanned = true
Client.Tick()
Saved(D.profile.MainBarX, D.profile.MainBarY, 1280, -180, "the repair must follow once spanned and out of combat")
Expect(bar, "TOPLEFT>TOPLEFT 1280.0,-180.0", "the repaired bar must be placed")
D.profile.MainBarX, D.profile.MainBarY = 900, -300
D.profile.DebuffsFrameContainer_x, D.profile.DebuffsFrameContainer_y = 3000, 500
D:PlaceLL()
D.MicroUnitF:Place()
Client.Tick()
Saved(D.profile.MainBarX, D.profile.MainBarY, 900, -300, "a dragged bar spot must not be repaired")
Saved(D.profile.DebuffsFrameContainer_x, D.profile.DebuffsFrameContainer_y, 3000, 500,
    "a dragged micro-unit spot must not be repaired")
Expect(bar, "TOPLEFT>TOPLEFT 900.0,-300.0", "a dragged bar must not be touched")
Expect(muf, "BOTTOMLEFT>BOTTOMLEFT 3000.0,500.0", "dragged micro-unit frames must not be touched")

-- 8c. A Decursive without its root table yet is harmless.
DecursiveRootTable = nil
Client.Tick()

-- 9. Diagnostics and errors
Diag("DecursiveAnchors=3/6 DecursiveResets=0/3 DecursiveRepairs=1", "diagnostics must show all three tokens")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- Right half at 5120x1440, fitted: the saved spots are the game's, 3840,-180 and 4480,928.
local function RightHalfFitted(offhandProfile)
    local d, b, m = World(LOADED, offhandProfile)
    Client.rect = { 2560, 0, 5120, 1440 }
    Client.Load(PATH)
    d:PlaceLL()
    d.MicroUnitF:Place()
    Client.Tick()
    Saved(d.profile.MainBarX, d.profile.MainBarY, 3840, -180, "the bar's spot must be fitted to the right half")
    Saved(d.profile.DebuffsFrameContainer_x, d.profile.DebuffsFrameContainer_y, 4480, 928,
        "the micro-unit frames' spot must be fitted to the right half")
    return d, b, m
end

-- Ends the span with UIParent one monitor (2560) wide, refreshes, runs Decursive's placement: both
-- spots are the 2560 screen's first-run spots and both frames are on screen.
local function ExpectUnspannedOnScreen(d, b, m, label)
    Unspan(2560)
    Client.Tick()
    d:PlaceLL()
    d.MicroUnitF:Place()
    Saved(d.profile.MainBarX, d.profile.MainBarY, 1280, -180, label .. ": the bar's saved spot must follow the end of the span")
    Saved(d.profile.DebuffsFrameContainer_x, d.profile.DebuffsFrameContainer_y, 1920, 928,
        label .. ": the micro-unit frames' saved spot must follow the end of the span")
    Expect(b, "TOPLEFT>TOPLEFT 1280.0,-180.0", label .. ": the bar must be placed on the single screen")
    Expect(m, "BOTTOMLEFT>BOTTOMLEFT 1920.0,928.0", label .. ": the micro-unit frames must be placed on the single screen")
    OnScreen(b, label .. ": the bar")
    OnScreen(m, label .. ": the micro-unit frames")
end

-- 10. The maintainer's case: right half fitted, then unspanned at 2560 wide. Repeated refreshes
-- write nothing; respanning fits the spots again, and a moved game rectangle is followed.
D, bar, muf = RightHalfFitted()
ExpectUnspannedOnScreen(D, bar, muf, "unspanned")
Diag("DecursiveRepairs=4", "the end of the span must rewrite each spot once")
places = D.places
Client.Tick()
Client.Tick()
Diag("DecursiveRepairs=4", "repeated refreshes must not write again")
assert(D.places == places, "repeated refreshes must not place again")
UIParent:SetSize(5120, 1440)
Client.spanned = true
Client.Tick()
Saved(D.profile.MainBarX, D.profile.MainBarY, 3840, -180, "respanned, the bar's spot must be fitted again")
Saved(D.profile.DebuffsFrameContainer_x, D.profile.DebuffsFrameContainer_y, 4480, 928,
    "respanned, the micro-unit frames' spot must be fitted again")
Expect(muf, "BOTTOMLEFT>BOTTOMLEFT 4480.0,928.0", "respanned, the micro-unit frames must be placed again")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()
Saved(D.profile.MainBarX, D.profile.MainBarY, 1280, -180, "the bar's spot must follow the game to the left half")
Saved(D.profile.DebuffsFrameContainer_x, D.profile.DebuffsFrameContainer_y, 1920, 928,
    "the micro-unit frames' spot must follow the game to the left half")
Expect(bar, "TOPLEFT>TOPLEFT 1280.0,-180.0", "the bar must follow the game to the left half")
Diag("DecursiveRepairs=8", "each geometry change must write each spot once")
Client.Tick()
Diag("DecursiveRepairs=8", "a refresh after the move must not write again")

-- 11. The same across a reload between the span and its end: Decursive's profile keeps the fitted
-- spots, Offhand's profile keeps the record of the bridge's writes.
local offhandProfile = {}
D = RightHalfFitted(offhandProfile)
local barX, barY = D.profile.MainBarX, D.profile.MainBarY
local mufX, mufY = D.profile.DebuffsFrameContainer_x, D.profile.DebuffsFrameContainer_y
D, bar, muf = World(LOADED, offhandProfile)
D.profile.MainBarX, D.profile.MainBarY = barX, barY
D.profile.DebuffsFrameContainer_x, D.profile.DebuffsFrameContainer_y = mufX, mufY
Client.rect = { 2560, 0, 5120, 1440 }
Client.Load(PATH)
D:PlaceLL()
D.MicroUnitF:Place()
Client.Tick()
Saved(D.profile.MainBarX, D.profile.MainBarY, 3840, -180, "after a reload the fitted bar spot must stay")
Diag("DecursiveRepairs=0", "after a reload a fitted spot must not be written again")
ExpectUnspannedOnScreen(D, bar, muf, "unspanned after a reload")

-- 12. A player drag made after spanning is kept through the end of the span and a respan.
D, bar, muf = RightHalfFitted()
D.profile.MainBarX, D.profile.MainBarY = 4000, -300                       -- D:SaveLLPos after a drag
D.profile.DebuffsFrameContainer_x, D.profile.DebuffsFrameContainer_y = 4200, 600   -- MicroUnitF:SavePos
D:PlaceLL()
D.MicroUnitF:Place()
Client.spanned = false
Client.Tick()
Client.spanned = true
Client.Tick()
Saved(D.profile.MainBarX, D.profile.MainBarY, 4000, -300, "a bar spot dragged after spanning must be kept")
Saved(D.profile.DebuffsFrameContainer_x, D.profile.DebuffsFrameContainer_y, 4200, 600,
    "a micro-unit spot dragged after spanning must be kept")
Expect(bar, "TOPLEFT>TOPLEFT 4000.0,-300.0", "a bar dragged after spanning must be left alone")
Expect(muf, "BOTTOMLEFT>BOTTOMLEFT 4200.0,600.0", "micro-unit frames dragged after spanning must be left alone")
Diag("DecursiveRepairs=2", "a dragged spot must not be written")

-- 13. The left half: the fitted spots are already the 2560 screen's first-run spots, so the end of
-- the span and the respan write nothing.
D, bar, muf = World(LOADED)
Client.Load(PATH)
D:PlaceLL()
D.MicroUnitF:Place()
Client.Tick()
ExpectUnspannedOnScreen(D, bar, muf, "left half unspanned")
Diag("DecursiveRepairs=2", "the left half's end of span must write nothing")
UIParent:SetSize(5120, 1440)
Client.spanned = true
Client.Tick()
Client.Tick()
Saved(D.profile.MainBarX, D.profile.MainBarY, 1280, -180, "the left half's respan must keep the bar spot")
Diag("DecursiveRepairs=2", "the left half's respan must write nothing")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: Decursive bridge (inert load, first-run repairs, list/memorial/reset fits, combat, dragged frames, unspanned, right half, end of span, reload, moved game, drag after spanning, left half, stable refreshes)")
