-- Bridges/Decursive/Bridge.lua: the first-run spots Decursive saves from the whole spanned screen
-- are rewritten as the same spots of the game rectangle (not in combat, not unspanned, not a
-- dragged spot), the list windows, the memorial window and the "/dcrreset" spots follow the game
-- rectangle, the micro-unit frames are not touched in combat, dragged frames are left alone, and
-- the bridge is inert when not active.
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

local function World(options)
    Client.Reset(options)
    Client.LoadOffhand()
    return NewDecursive()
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
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 7. The game on the right half: first-run spots become 2560 + 1280 = 3840,-180 and
-- 2560 + 1920 = 4480,928; list windows: CENTER delta 1280,0.
D, bar, muf, priority, skip, populate = World(LOADED)
Client.rect = { 2560, 0, 5120, 1440 }
Client.Load(PATH)
D:PlaceLL()
D.MicroUnitF:Place()
Client.Tick()
Saved(D.profile.MainBarX, D.profile.MainBarY, 1280, -180, "the saved bar default must remain valid on a single display")
Expect(bar, "TOPLEFT>TOPLEFT 3840.0,-180.0", "the bar must be placed on the right half")
Expect(muf, "BOTTOMLEFT>BOTTOMLEFT 4480.0,928.0", "the micro-unit frames must be placed on the right half")
Expect(priority, "CENTER>CENTER 1195.0,0.0", "the priority list must follow the game to the right half")
Expect(populate, "CENTER>CENTER 1280.0,305.0", "the populate list must follow the game to the right half")

Saved(D.profile.DebuffsFrameContainer_x, D.profile.DebuffsFrameContainer_y, 1920, 928,
    "only the live micro-unit anchor should include the right Mainhand offset")
Client.spanned = false
UIParent:SetWidth(2560)
Client.Tick("layout")
Expect(bar, "TOPLEFT>TOPLEFT 1280.0,-180.0", "Restore must return the live bar to its single-display position")
Expect(muf, "BOTTOMLEFT>BOTTOMLEFT 1920.0,928.0", "Restore must return the live micro-unit frame")
D:PlaceLL()
D.MicroUnitF:Place()
Expect(muf, "BOTTOMLEFT>BOTTOMLEFT 1920.0,928.0", "vendor placement after Restore must remain on-screen")
UIParent:SetWidth(5120)
Client.spanned = true
Client.Tick("layout")
Expect(bar, "TOPLEFT>TOPLEFT 3840.0,-180.0", "re-spanning must fit the bar without saving the monitor offset")
D.profile.MainBarX, D.profile.MainBarY = 800, -200
D:PlaceLL()
Client.spanned = false
UIParent:SetWidth(2560)
Client.Tick("layout")
Expect(bar, "TOPLEFT>TOPLEFT 800.0,-200.0", "Restore must keep a player drag made while spanned")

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

print("PASS: Decursive bridge (inert load, first-run repairs, list/memorial/reset fits, combat, dragged frames, unspanned, right half)")
