-- Bridges/FojjiCore/Bridge.lua: FojjiCore's windows, notices and bars follow the game rectangle
-- while they are at FojjiCore's defaults (the stacked buff bar included), the news box is fitted as
-- its anchor is written, dragged or saved spots are left alone, and the bridge is inert when not
-- active.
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
-- Forever/Timers.lua layout: scale 1.2, CENTER 384,84 on UIParent (460.8,100.8 divided by the scale).
local onyxia = Make("FojjiCoreOnyxiaBar", "CENTER", UIParent, "CENTER", 384, 84)
onyxia:SetScale(1.2)
onyxia:SetSize(220, 20)
local might = Make("FojjiCoreMightBar", "CENTER", UIParent, "CENTER", 384, 84)
might:SetScale(1.2)
might:SetSize(220, 20)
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
Expect(onyxia, "CENTER>CENTER -682.7,84.0", "the Onyxia bar must move, scaled (k = 1 / 1.2)")
Expect(might, "CENTER>CENTER -682.7,84.0", "the Might of Stormwind bar must move, scaled")

-- The bar shown second while both run: layout writes the default, then shifts it up by the bar's
-- height (Forever/Timers.lua layout, f.stacked) before it shows.
might:ClearAllPoints()
might:SetPoint("CENTER", UIParent, "CENTER", 384, 84)
local point, parent, relative, x, y = might:GetPoint()
might:ClearAllPoints()
might:SetPoint(point, parent, relative, x, y + might:GetHeight())
might:Show()
Expect(might, "CENTER>CENTER -682.7,104.0", "the stacked bar must move as it shows, one bar height up")

-- The news box: W.NewsBox (UIKit.lua) writes CENTER 0,120 on every open, then snaps it. The
-- SetPoint post-hook fits it at once, before the snap reads its position.
news:Show()
news:ClearAllPoints()
news:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
Expect(news, "CENTER>CENTER -1280.0,120.0", "the news box must be fitted as its anchor is written")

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
-- FojjiCore_RaidTools: ReadyCheckUI.lua build (own window scale), RaidLead.lua show,
-- RaidLoot.lua show (no loot window shown), RaidNoteWindow.lua place (WINDOWS defaults).
local ready = Make("FojjiCoreReadyCheck", "TOP", 0, -140)
ready:SetScale(0.8)
local neck = Make("FojjiCoreNeckAsk", "TOP", 0, -150)
local lootPost = Make("FojjiCoreLootPost", "TOP", 0, -210)
local raidNote = Make("FojjiCoreRaidNote", "LEFT", UIParent, "LEFT", 24, 90)
local personalNote = Make("FojjiCoreRaidNotePersonal", "LEFT", UIParent, "LEFT", 24, -80)
Client.Tick()
Expect(tracker, "RIGHT>RIGHT -2820.0,80.0", "the tracked items list must move off the far monitor")
Expect(toast, "TOP>TOP -1280.0,-120.0", "the assignment toast must move")
Expect(chess, "TOP>TOP -1280.0,-150.0", "the chess challenge must move")
Expect(prof, "CENTER>CENTER -1280.0,0.0", "the professions window must move")
Expect(bgLog, "CENTER>CENTER -1280.0,40.0", "the battleground log must move")
Expect(assign, "CENTER>CENTER -1280.0,0.0", "the assignment window must move")
Expect(import, "CENTER>CENTER -1280.0,80.0", "the assignment import box must move")
Expect(rename, "CENTER>CENTER -1280.0,120.0", "the group rename box must move")
Expect(ready, "TOP>TOP -1600.0,-140.0", "the ready check window must move, scaled (k = 1.25)")
Expect(neck, "TOP>TOP -1280.0,-150.0", "the Drakefire Amulet prompt must move")
Expect(lootPost, "TOP>TOP -1280.0,-210.0", "the loot post box must move")
Expect(raidNote, "LEFT>LEFT 24.0,90.0", "the raid note is already on the left game monitor")
Expect(personalNote, "LEFT>LEFT 24.0,-80.0", "the personal note is already on the left game monitor")

-- RaidLoot.lua show: with the loot window shown the box sits above it, absolute; left alone.
lootPost:Show()
lootPost:Hide()
lootPost:ClearAllPoints()
lootPost:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 400, 900)
lootPost:Show()
Expect(lootPost, "BOTTOMLEFT>BOTTOMLEFT 400.0,900.0", "a loot post box above the loot window must be left alone")
-- The next show without a loot window is back at TOP 0,-210 and moves as it shows.
lootPost:Hide()
lootPost:ClearAllPoints()
lootPost:SetPoint("TOP", 0, -210)
lootPost:Show()
Expect(lootPost, "TOP>TOP -1280.0,-210.0", "a re-anchored loot post box must move as it shows")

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
Expect(onyxia, "CENTER>CENTER 1450.7,84.0", "the Onyxia bar must follow the game to the right half")
Expect(might, "CENTER>CENTER 1450.7,104.0", "the stacked bar must follow the game to the right half")
Expect(ready, "TOP>TOP 1600.0,-140.0", "the ready check window must follow the game to the right half")
Expect(raidNote, "LEFT>LEFT 2584.0,90.0", "the raid note must follow the game to the right half")
Expect(personalNote, "LEFT>LEFT 2584.0,-80.0", "the personal note must follow the game to the right half")

-- 9. Diagnostics and errors (moved: options, look, notice, version, copy, news, movers, layout bar,
-- both buff bars, toast, chess, battleground log, assignments, import, rename, ready check, amulet
-- prompt, loot post, both notes = 21 of 25)
local diag = Client.Diagnostics()
assert(type(diag) == "string" and diag:find("FojjiCoreAnchors=21/25", 1, true),
    "diagnostics must show FojjiCoreAnchors, got " .. tostring(diag))
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: FojjiCore bridge (inert load, window/notice/bar fit, stacked bar, news box refit, late modules, saved spots, right half)")
