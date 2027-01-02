-- Bridges/Polestar/Bridge.lua: inert loads, Polestar's windows, arrow, trackers
-- and dialogs moved from their default spots onto the game rectangle, the
-- modal box through its get spot, re-anchored windows fitted again at once,
-- the guide window inset past wide right-hand action bars, dragged and saved
-- spots left alone.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/Polestar/Bridge.lua"
local ID = "Polestar"

local function Expect(frame, want, message)
    local got = Client.Point(frame)
    assert(got == want, string.format("%s: expected %s, got %s", message, want, got))
end

local function Listed()
    for _, id in ipairs(Client.addon.Bridges:List()) do
        if id == ID then return true end
    end
    return false
end

local function Inert(options, message)
    Client.Reset(options)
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

-- Each frame with Polestar's own default anchor, and where it must end on the
-- left half (game 0..2560 of 5120) and on the right half (2560..5120).
local FRAMES = {
    { "PolestarGuideFrame", "TOPRIGHT", "TOPRIGHT", -64, -240, "TOPRIGHT>TOPRIGHT -2624.0,-240.0", "TOPRIGHT>TOPRIGHT -64.0,-240.0" },
    { "PolestarNavArrow", "TOP", "TOP", 0, -140, "TOP>TOP -1280.0,-140.0", "TOP>TOP 1280.0,-140.0" },
    { "PolestarLauncher", "CENTER", "TOPRIGHT", -440, -256, "CENTER>TOPRIGHT -3000.0,-256.0", "CENTER>TOPRIGHT -440.0,-256.0" },
    { "PolestarFlightTimer", "TOP", "TOP", 0, -140, "TOP>TOP -1280.0,-140.0", "TOP>TOP 1280.0,-140.0" },
    { "PolestarInstanceTracker", "TOPRIGHT", "TOPRIGHT", -220, -220, "TOPRIGHT>TOPRIGHT -2780.0,-220.0", "TOPRIGHT>TOPRIGHT -220.0,-220.0" },
    { "PolestarDungeonTracker", "TOPRIGHT", "TOPRIGHT", -220, -290, "TOPRIGHT>TOPRIGHT -2780.0,-290.0", "TOPRIGHT>TOPRIGHT -220.0,-290.0" },
    { "PolestarPartyPanel", "TOPLEFT", "TOPLEFT", 280, -220, "TOPLEFT>TOPLEFT 280.0,-220.0", "TOPLEFT>TOPLEFT 2840.0,-220.0" },
    { "PolestarOptions", "CENTER", "CENTER", 0, 20, "CENTER>CENTER -1280.0,20.0", "CENTER>CENTER 1280.0,20.0" },
    { "PolestarPicker", "CENTER", "CENTER", 0, 20, "CENTER>CENTER -1280.0,20.0", "CENTER>CENTER 1280.0,20.0" },
    { "PolestarToastLine", "TOP", "TOP", 0, -72, "TOP>TOP -1280.0,-72.0", "TOP>TOP 1280.0,-72.0" },
    { "PolestarAuctionBuys", "CENTER", "CENTER", 0, 120, "CENTER>CENTER -1280.0,120.0", "CENTER>CENTER 1280.0,120.0" },
    { "PolestarCommandBox", "CENTER", "CENTER", 0, 120, "CENTER>CENTER -1280.0,120.0", "CENTER>CENTER 1280.0,120.0" },
    { "PolestarCopy", "CENTER", "CENTER", 0, 120, "CENTER>CENTER -1280.0,120.0", "CENTER>CENTER 1280.0,120.0" },
    { "PolestarQuestRoom", "CENTER", "CENTER", 0, 120, "CENTER>CENTER -1280.0,120.0", "CENTER>CENTER 1280.0,120.0" },
    { "PolestarQuickSettings", "CENTER", "CENTER", 0, 0, "CENTER>CENTER -1280.0,0.0", "CENTER>CENTER 1280.0,0.0" },
    { "PolestarRouteChoice", "CENTER", "CENTER", 0, 40, "CENTER>CENTER -1280.0,40.0", "CENTER>CENTER 1280.0,40.0" },
    { "PolestarWelcome", "CENTER", "CENTER", 0, 0, "CENTER>CENTER -1280.0,0.0", "CENTER>CENTER 1280.0,0.0" },
    { "PolestarWhatsNew", "CENTER", "CENTER", 0, 0, "CENTER>CENTER -1280.0,0.0", "CENTER>CENTER 1280.0,0.0" },
    { "PolestarMark", "TOP", "TOP", 0, -120, "TOP>TOP -1280.0,-120.0", "TOP>TOP 1280.0,-120.0" },
    { "PolestarLootNeeds", "TOP", "TOP", 0, -160, "TOP>TOP -1280.0,-160.0", "TOP>TOP 1280.0,-160.0" },
    { "PolestarRecorderPanel", "CENTER", "CENTER", 300, 80, "CENTER>CENTER -980.0,80.0", "CENTER>CENTER 1580.0,80.0" },
    { "PolestarGoTo", "CENTER", "CENTER", 0, 120, "CENTER>CENTER -1280.0,120.0", "CENTER>CENTER 1280.0,120.0" },
    { "PolestarMarks", "CENTER", "CENTER", 0, 120, "CENTER>CENTER -1280.0,120.0", "CENTER>CENTER 1280.0,120.0" },
    { "PolestarUpgrades", "CENTER", "CENTER", 0, 20, "CENTER>CENTER -1280.0,20.0", "CENTER>CENTER 1280.0,20.0" },
    { "PolestarQuickPanel_atlas", "CENTER", "CENTER", 0, 40, "CENTER>CENTER -1280.0,40.0", "CENTER>CENTER 1280.0,40.0" },
    { "PolestarTrailIntro", "CENTER", "CENTER", 0, 0, "CENTER>CENTER -1280.0,0.0", "CENTER>CENTER 1280.0,0.0" },
    { "PSGroupFinderPanel", "CENTER", "CENTER", 260, 60, "CENTER>CENTER -1020.0,60.0", "CENTER>CENTER 1540.0,60.0" },
    { "PSGroupFinderPartyBox", "TOP", "TOP", 0, -140, "TOP>TOP -1280.0,-140.0", "TOP>TOP 1280.0,-140.0" },
}

-- Polestar's layer (Core/Init.lua) and a frame on it anchored to UIParent as Polestar does.
local function Layer()
    local layer = Client.Frame("PolestarUIParent", UIParent)
    layer:SetAllPoints(UIParent)
    return layer
end

local function Build(layer)
    local frames = {}
    for _, f in ipairs(FRAMES) do
        local frame = Client.Frame(f[1], layer)
        frame:SetPoint(f[2], UIParent, f[3], f[4], f[5])
        frames[f[1]] = frame
    end
    return frames
end

-- Theme/Widgets.lua buildModal: the scrim fills UIParent, its box sits CENTER 0,40.
local function Modal(layer)
    local scrim = Client.Frame("PolestarModal", layer, { shown = false })
    scrim:SetAllPoints(UIParent)
    local box = Client.Frame(nil, scrim)
    box:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    scrim.Box = box
    return scrim, box
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Polestar is not loaded
Inert(nil, "without Polestar")

-- 3. Inert on a non-Forever client
Inert({ loaded = { Polestar = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active (left half): every frame moves to the same spot of the game rectangle
Client.Reset({ loaded = { Polestar = true } })
Client.LoadOffhand()
local layer = Layer()
local frames = Build(layer)
local scrim, box = Modal(layer)
Client.Load(PATH)
assert(Listed(), "the bridge must register when Polestar is loaded on Forever")
Client.Tick()
for _, f in ipairs(FRAMES) do Expect(frames[f[1]], f[6], f[1] .. " must move to the game monitor") end
Diag("PolestarAnchors=28/29", "diagnostics must count 28 moved frames (the top-left party panel needs no shift)")

-- 5b. Re-anchored windows (GuideFrameWindow.lua ApplyPosition, QuickSettings.lua openPanel,
-- GroupFinder placeFrame) are fitted again as soon as Polestar puts them back, with no tick in between.
for _, name in ipairs({ "PolestarGuideFrame", "PolestarQuickPanel_atlas", "PSGroupFinderPanel" }) do
    for _, f in ipairs(FRAMES) do
        if f[1] == name then
            frames[name]:ClearAllPoints()
            frames[name]:SetPoint(f[2], UIParent, f[3], f[4], f[5])
            Expect(frames[name], f[6], name .. " must be fitted again at once when re-anchored")
        end
    end
end

-- 8. The modal box moves through its get spot; the scrim and the layer stay full-screen
Expect(box, "CENTER>CENTER -1280.0,40.0", "the modal box must move to the game monitor")
Expect(scrim, "TOPLEFT>TOPLEFT 0.0,0.0 | BOTTOMRIGHT>BOTTOMRIGHT 0.0,0.0", "the modal scrim must be left alone")
Expect(layer, "TOPLEFT>TOPLEFT 0.0,0.0 | BOTTOMRIGHT>BOTTOMRIGHT 0.0,0.0", "Polestar's layer must be left alone")

local arrow = frames.PolestarNavArrow
arrow:ClearAllPoints()
arrow:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 900, 1200)
-- 6. A dragged frame is left alone
Client.Tick()
Expect(arrow, "TOPLEFT>BOTTOMLEFT 900.0,1200.0", "a dragged arrow must be left alone")

-- 7. The game on the right half: moved frames follow
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
for _, f in ipairs(FRAMES) do
    if f[1] ~= "PolestarNavArrow" and f[1] ~= "PolestarPartyPanel" then
        Expect(frames[f[1]], f[7], f[1] .. " must follow the game to the right half")
    end
end
Expect(box, "CENTER>CENTER 1280.0,40.0", "the modal box must follow the game to the right half")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 6. Unspanned puts moved frames back; the dragged arrow stays
Client.spanned = false
Client.Tick()
Expect(frames.PolestarGuideFrame, "TOPRIGHT>TOPRIGHT -64.0,-240.0", "unspanned, the guide window must go back to its default")
Expect(frames.PolestarLauncher, "CENTER>TOPRIGHT -440.0,-256.0", "unspanned, the launcher must go back to its default")
Expect(box, "CENTER>CENTER 0.0,40.0", "unspanned, the modal box must go back to its default")
Expect(arrow, "TOPLEFT>BOTTOMLEFT 900.0,1200.0", "unspanned, a dragged arrow must stay where the player put it")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 5. Frames created after the bridge loaded are picked up by the next tick
Client.Reset({ loaded = { Polestar = true } })
Client.LoadOffhand()
Client.Load(PATH)
Client.Tick()
local lateLayer = Layer()
local welcome = Client.Frame("PolestarWelcome", lateLayer)
welcome:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
local _, lateBox = Modal(lateLayer)
-- Polestar_GroundTrail is load-on-demand: its intro is made long after the bridge loaded.
local intro = Client.Frame("PolestarTrailIntro", lateLayer)
intro:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
Client.Tick()
Expect(welcome, "CENTER>CENTER -1280.0,0.0", "a window created later must be moved by the next tick")
Expect(intro, "CENTER>CENTER -1280.0,0.0", "the ground trail intro made later must be moved by the next tick")
Expect(lateBox, "CENTER>CENTER -1280.0,40.0", "a modal built later must be moved by the next tick")

-- 7. The game on the right half from the start, with a scaled party panel
Client.Reset({ loaded = { Polestar = true }, rect = { 2560, 0, 5120, 1440 } })
Client.LoadOffhand()
local rightLayer = Layer()
local guide = Client.Frame("PolestarGuideFrame", rightLayer)
guide:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -64, -240)
local party = Client.Frame("PolestarPartyPanel", rightLayer, { scale = 1.25 })
party:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 280, -220)
local timer = Client.Frame("PolestarFlightTimer", rightLayer)
timer:SetPoint("TOP", UIParent, "TOP", 0, -140)
Client.Load(PATH)
Client.Tick()
Expect(guide, "TOPRIGHT>TOPRIGHT -64.0,-240.0", "right half: the guide window's corner is already the game monitor's")
Expect(party, "TOPLEFT>TOPLEFT 2328.0,-220.0", "right half: the scaled party panel must move to the game monitor's top left in its own units")
Expect(timer, "TOP>TOP 1280.0,-140.0", "right half: the flight timer must move to the game monitor")

-- 9. Diagnostics and errors
Diag("PolestarAnchors=2/29", "diagnostics must count two moved frames")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 10. Wide right-hand action bars: the guide window's default inset is computed
-- (GuideFrameWindow.lua ApplyPosition: max(64, (width + 5) / scale), 95 for width 90)
Client.Reset({ loaded = { Polestar = true } })
Client.LoadOffhand()
EditModeUtil = { GetRightActionBarWidth = function() return 90 end }
local wideLayer = Layer()
local wide = Client.Frame("PolestarGuideFrame", wideLayer)
wide:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -95, -240)
Client.Load(PATH)
Client.Tick()
Expect(wide, "TOPRIGHT>TOPRIGHT -2655.0,-240.0", "the guide window inset past wide action bars must move to the game monitor")
wide:ClearAllPoints()
wide:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -95, -240)
Expect(wide, "TOPRIGHT>TOPRIGHT -2655.0,-240.0", "the guide window put back by ApplyPosition must be fitted again at once")
-- narrower bars: the default inset is 64 again and the held window follows it
EditModeUtil.GetRightActionBarWidth = function() return 40 end
Client.Tick()
Expect(wide, "TOPRIGHT>TOPRIGHT -2624.0,-240.0", "the held guide window must follow the new default inset")
-- a scaled window: the inset is in its own units ((190 + 5) / 1.5 = 130)
EditModeUtil.GetRightActionBarWidth = function() return 190 end
local scaled = Client.Frame("PolestarGuideFrame", wideLayer, { scale = 1.5 })
scaled:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -130, -240)
Client.Tick()
Expect(scaled, "TOPRIGHT>TOPRIGHT -1836.7,-240.0", "a scaled guide window must be matched with its scaled inset")
Client.spanned = false
Client.Tick()
Expect(scaled, "TOPRIGHT>TOPRIGHT -130.0,-240.0", "unspanned, the guide window must go back to its computed default")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")
EditModeUtil = nil

print("PASS: Polestar bridge")
