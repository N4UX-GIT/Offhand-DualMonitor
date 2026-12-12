-- Bridges/FojjiCore/Bridge.lua: FojjiCore's windows, notices and bars follow the game rectangle
-- while they are at FojjiCore's defaults, dragged or saved spots are left alone, and the bridge is
-- inert when not active.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/FojjiCore/Bridge.lua"
local ID = "FojjiCore"
local FOLDER = "FojjiCore"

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

-- A frame with FojjiCore's own default anchor, written the way FojjiCore writes it.
local function Make(name, ...)
    local frame = Client.Frame(name, UIParent, { shown = false })
    frame:SetSize(300, 200)
    frame:SetPoint(...)
    return frame
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when FojjiCore is not loaded
Inert({}, "FojjiCore not loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { [FOLDER] = true }, toc = 120107 }, "retail client")

-- 4. Active, game on the left half (0..2560 of 5120): CENTER and TOP delta -1280,0,
-- RIGHT delta 2560 - 5120 = -2560, TOPLEFT delta 0,0.
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
local options = Make("FojjiCoreOptionsFrame", "CENTER")                       -- Options.lua
options:SetScale(0.8)                                                         -- windowScale()
local look = Make("FojjiCoreLookPicker", "CENTER", 0, 40)                     -- Options.lua
local notice = Make("FojjiCoreLootNotice", "TOP", UIParent, "TOP", 0, -150)   -- QoL.lua
local fishLog = Make("FojjiCoreFishingLog", "RIGHT", -260, 60)                -- QoL.lua
local party = Make("FojjiCorePartyHelper", "CENTER", 0, -180)                 -- Vendor.lua
local version = Make("FojjiCoreVersionCheck", "CENTER", UIParent, "CENTER", 0, 40)
local copy = Make("FojjiCoreCopyBox", "CENTER", UIParent, "CENTER", 0, 60)
local news = Make("FojjiCoreNewsBox", "CENTER", UIParent, "CENTER", 0, 120)
local movers = Make("FojjiCoreMoversBar", "TOP", 0, -90)
local layoutBar = Make("FojjiCoreLayoutBar", "TOPLEFT", 24, -24)
Client.Load(PATH)
assert(Registered(), "the bridge must register when FojjiCore is loaded on Forever")
local addons = Client.addon.Bridges:Get(ID).addons
assert(type(addons) == "table" and #addons == 4 and addons[1] == "FojjiCore_Battlegrounds" and addons[2] == "FojjiCore_RaidTools"
    and addons[3] == "FojjiCore_Games" and addons[4] == "FojjiCore_Professions", "the bridge must cover the four module folders")
Client.Tick()
Expect(options, "CENTER>CENTER -1600.0,0.0", "the options window must move, scaled (k = 1.25)")
Expect(look, "CENTER>CENTER -1280.0,40.0", "the look picker must move")
Expect(notice, "TOP>TOP -1280.0,-150.0", "the loot notice must move to the top of the game rectangle")
Expect(fishLog, "RIGHT>RIGHT -2820.0,60.0", "the fishing log must move off the far monitor")
Expect(party, "CENTER>CENTER -1280.0,-180.0", "the party helper must move")
Expect(version, "CENTER>CENTER -1280.0,40.0", "the version check must move")
Expect(copy, "CENTER>CENTER -1280.0,60.0", "the copy box must move")
Expect(news, "CENTER>CENTER -1280.0,120.0", "the news box must move")
Expect(movers, "TOP>TOP -1280.0,-90.0", "the mover bar must move")
Expect(layoutBar, "TOPLEFT>TOPLEFT 24.0,-24.0", "the layout bar is already on the left game monitor")

-- The copy box is re-anchored on every open (UIKit.lua): the OnShow hook moves it at once.
copy:ClearAllPoints()
copy:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
copy:Show()
Expect(copy, "CENTER>CENTER -1280.0,60.0", "a re-anchored copy box must move as it shows")

-- 5. Frames of a module loaded later are picked up by the next tick
local toast = Make("FojjiCoreAssignToast", "TOP", 0, -120)                    -- Assignments.lua
local chess = Make("FojjiCoreChessChallenge", "TOP", UIParent, "TOP", 0, -150)
local prof = Make("FojjiCoreProfessionsWindow", "CENTER")
local bgLog = Make("FojjiCoreBattlegroundLog", "CENTER", 0, 40)
local assign = Make("FojjiCoreAssignments", "CENTER")
local import = Make("FojjiCoreAssignImport", "CENTER", 0, 80)
local rename = Make("FojjiCoreGroupRename", "CENTER", UIParent, "CENTER", 0, 120)
local tracker = Make("FojjiCoreProfTracker", "RIGHT", UIParent, "RIGHT", -260, 80)   -- Tracker.lua
Client.Tick()
Expect(tracker, "RIGHT>RIGHT -2820.0,80.0", "the tracked items list must move off the far monitor")
Expect(toast, "TOP>TOP -1280.0,-120.0", "the assignment toast must move")
Expect(chess, "TOP>TOP -1280.0,-150.0", "the chess challenge must move")
Expect(prof, "CENTER>CENTER -1280.0,0.0", "the professions window must move")
Expect(bgLog, "CENTER>CENTER -1280.0,40.0", "the battleground log must move")
Expect(assign, "CENTER>CENTER -1280.0,0.0", "the assignment window must move")
Expect(import, "CENTER>CENTER -1280.0,80.0", "the assignment import box must move")
Expect(rename, "CENTER>CENTER -1280.0,120.0", "the group rename box must move")

-- 6. Dragged or saved spots are left alone; unspanned puts moved frames back
party:ClearAllPoints()
party:SetPoint("CENTER", UIParent, "CENTER", 300, -100)                       -- saved partyHelperPos
prof:ClearAllPoints()
prof:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 500, 900)                     -- saved profWindow
Client.Tick()
Expect(party, "CENTER>CENTER 300.0,-100.0", "a saved party helper spot must be left alone")
Expect(prof, "TOPLEFT>BOTTOMLEFT 500.0,900.0", "a saved professions window spot must be left alone")
Client.spanned = false
Client.Tick()
Expect(options, "CENTER>CENTER 0.0,0.0", "unspanned must put the options window back")
Expect(fishLog, "RIGHT>RIGHT -260.0,60.0", "unspanned must put the fishing log back")
Expect(notice, "TOP>TOP 0.0,-150.0", "unspanned must put the loot notice back")
Expect(party, "CENTER>CENTER 300.0,-100.0", "unspanned must leave the saved party helper alone")

-- 7. The game on the right half: CENTER and TOP delta 1280,0, RIGHT delta 0, TOPLEFT delta 2560,0
Client.spanned = true
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(options, "CENTER>CENTER 1600.0,0.0", "the options window must follow the game to the right half")
Expect(notice, "TOP>TOP 1280.0,-150.0", "the loot notice must follow the game to the right half")
Expect(fishLog, "RIGHT>RIGHT -260.0,60.0", "the fishing log is already on the right game monitor")
Expect(tracker, "RIGHT>RIGHT -260.0,80.0", "the tracked items list is already on the right game monitor")
Expect(layoutBar, "TOPLEFT>TOPLEFT 2584.0,-24.0", "the layout bar must follow the game to the right half")

-- 9. Diagnostics and errors (moved: options, look, notice, version, copy, news, movers, layout bar,
-- toast, chess, battleground log, assignments, import, rename = 14 of 18)
local diag = Client.Diagnostics()
assert(type(diag) == "string" and diag:find("FojjiCoreAnchors=14/18", 1, true),
    "diagnostics must show FojjiCoreAnchors, got " .. tostring(diag))
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: FojjiCore bridge (inert load, window/notice/bar fit, late modules, saved spots, right half)")
