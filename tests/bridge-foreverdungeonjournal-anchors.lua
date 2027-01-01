-- Bridges/ForeverDungeonJournal/Anchors.lua: Dungeon Journal's windows, boxes, toasts, arrow and
-- trackers and route windows follow the game rectangle while they are at the addon's defaults;
-- dragged, saved, journal-centred, arrow-centred and Addon windows placed frames are left alone; the file registers beside
-- Bridges/ForeverDungeonJournal/Bridge.lua in either load order; it is inert when not active.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/ForeverDungeonJournal/Anchors.lua"
local MAIN = "Bridges/ForeverDungeonJournal/Bridge.lua"
local ID = "ForeverDungeonJournalAnchors"
local FOLDER = "ForeverDungeonJournal"

local function Registered(id)
    for _, listed in ipairs(Client.addon.Bridges:List()) do
        if listed == id then return true end
    end
    return false
end

local function Inert(options, label)
    Client.Reset(options)
    Client.LoadOffhand()
    Client.Load(PATH)
    local frames, timers, tickers, slashes = Client.Counts()
    assert(frames == 0 and timers == 0 and tickers == 0 and slashes == 0,
        label .. ": the file must create no frame, timer, ticker or slash command")
    assert(not Registered(ID), label .. ": the file must not register")
end

local function Expect(frame, want, message)
    local got = Client.Point(frame)
    assert(got == want, string.format("%s: expected %s, got %s", message, want, got))
end

-- Every spot, created the way the addon creates it (the same SetPoint form), with the expected
-- anchor on the left half of 5120x1440 (CENTER and TOP shift by -1280, TOPRIGHT by -2560) and on
-- the right half (CENTER and TOP shift by 1280, TOPRIGHT does not shift).
local SPOTS = {
    { "ForeverDungeonJournalFrame", function(f) f:SetPoint("CENTER", 0, 10) end,
        "CENTER>CENTER -1280.0,10.0", "CENTER>CENTER 1280.0,10.0" },
    { "ForeverDungeonJournalNotice", function(f) f:SetPoint("CENTER", UIParent, "CENTER", 0, 120) end,
        "CENTER>CENTER -1280.0,120.0", "CENTER>CENTER 1280.0,120.0" },
    { "FDJExportFrame", function(f) f:SetPoint("CENTER") end,
        "CENTER>CENTER -1280.0,0.0", "CENTER>CENTER 1280.0,0.0" },
    { "ForeverDungeonJournalFavourites", function(f) f:SetPoint("CENTER", UIParent, "CENTER", -260, 20) end,
        "CENTER>CENTER -1540.0,20.0", "CENTER>CENTER 1020.0,20.0" },
    { "ForeverDungeonJournalResetUIAsk", function(f) f:SetPoint("TOP", UIParent, "TOP", 0, -135) end,
        "TOP>TOP -1280.0,-135.0", "TOP>TOP 1280.0,-135.0" },
    { "ForeverDungeonJournalCopyBox", function(f) f:SetPoint("CENTER") end,
        "CENTER>CENTER -1280.0,0.0", "CENTER>CENTER 1280.0,0.0" },
    { "ForeverDungeonJournalArrow", function(f) f:SetPoint("TOP", UIParent, "TOP", 0, -150) end,
        "TOP>TOP -1280.0,-150.0", "TOP>TOP 1280.0,-150.0" },
    { "ForeverDungeonJournalOnyxiaPopup", function(f) f:SetPoint("TOP", UIParent, "TOP", 0, -100) end,
        "TOP>TOP -1280.0,-100.0", "TOP>TOP 1280.0,-100.0" },
    { "FDJProgressExportFrame", function(f) f:SetPoint("CENTER") end,
        "CENTER>CENTER -1280.0,0.0", "CENTER>CENTER 1280.0,0.0" },
    { "FDJProgressImportFrame", function(f) f:SetPoint("CENTER") end,
        "CENTER>CENTER -1280.0,0.0", "CENTER>CENTER 1280.0,0.0" },
    { "ForeverDungeonJournalQuestTracker", function(f) f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -330, -230) end,
        "TOPRIGHT>TOPRIGHT -2890.0,-230.0", "TOPRIGHT>TOPRIGHT -330.0,-230.0" },
    { "ForeverDungeonJournalUnlockToast", function(f) f:SetPoint("CENTER", 0, 170) end,
        "CENTER>CENTER -1280.0,170.0", "CENTER>CENTER 1280.0,170.0" },
    { "ForeverDungeonJournalModeChooser", function(f) f:SetPoint("CENTER", 0, 60) end,
        "CENTER>CENTER -1280.0,60.0", "CENTER>CENTER 1280.0,60.0" },
    { "ForeverDungeonJournalRPGConfirm", function(f) f:SetPoint("CENTER", UIParent, "CENTER", 0, 0) end,
        "CENTER>CENTER -1280.0,0.0", "CENTER>CENTER 1280.0,0.0" },
    { "ForeverDungeonJournalRPGDone", function(f) f:SetPoint("CENTER", UIParent, "CENTER", 0, 0) end,
        "CENTER>CENTER -1280.0,0.0", "CENTER>CENTER 1280.0,0.0" },
    { "ForeverDungeonJournalRunLog", function(f) f:SetPoint("CENTER", UIParent, "CENTER", 0, 20) end,
        "CENTER>CENTER -1280.0,20.0", "CENTER>CENTER 1280.0,20.0" },
    { "ForeverDungeonJournalResetAsk", function(f) f:SetPoint("TOP", UIParent, "TOP", 0, -135) end,
        "TOP>TOP -1280.0,-135.0", "TOP>TOP 1280.0,-135.0" },
    { "ForeverDungeonJournalTrackerClosedNotice", function(f) f:SetPoint("CENTER", UIParent, "CENTER", 0, 0) end,
        "CENTER>CENTER -1280.0,0.0", "CENTER>CENTER 1280.0,0.0" },
    { "ForeverDungeonJournalRunTracker", function(f) f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -260, -220) end,
        "TOPRIGHT>TOPRIGHT -2820.0,-220.0", "TOPRIGHT>TOPRIGHT -260.0,-220.0" },
    { "ForeverDungeonJournalSettings", function(f) f:SetPoint("CENTER", UIParent, "CENTER", 0, 40) end,
        "CENTER>CENTER -1280.0,40.0", "CENTER>CENTER 1280.0,40.0" },
    { "ForeverDungeonJournalSmallMap", function(f) f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -24, -250) end,
        "TOPRIGHT>TOPRIGHT -2584.0,-250.0", "TOPRIGHT>TOPRIGHT -24.0,-250.0" },
    -- Systems/RouteReady.lua: the ready box without an arrow place, and the route note
    { "ForeverDungeonJournalRouteReady", function(f) f:SetPoint("CENTER", UIParent, "CENTER", 0, 120) end,
        "CENTER>CENTER -1280.0,120.0", "CENTER>CENTER 1280.0,120.0" },
    { "ForeverDungeonJournalRouteNote", function(f) f:SetPoint("TOP", UIParent, "TOP", 0, -190) end,
        "TOP>TOP -1280.0,-190.0", "TOP>TOP 1280.0,-190.0" },
}

local function Default(spot)
    local f = _G[spot[1]]
    f:ClearAllPoints()
    spot[2](f)
    return f
end

local function Make(spot)
    Client.Frame(spot[1], UIParent)
    return Default(spot)
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when ForeverDungeonJournal is not loaded
Inert({}, "ForeverDungeonJournal not loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { [FOLDER] = true }, toc = 120107 }, "retail client")

-- 4. Active, game on the left half: every spot moves; Bridge.lua loaded first registers too.
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
for _, spot in ipairs(SPOTS) do Make(spot) end
Client.Load(MAIN)
Client.Load(PATH)
assert(Registered(ID), "the anchors file must register on Forever with the addon loaded")
assert(Registered(FOLDER), "Bridge.lua must stay registered beside the anchors file")
Client.Tick()
for _, spot in ipairs(SPOTS) do
    Expect(_G[spot[1]], spot[3], spot[1] .. " must move to its spot of the game rectangle")
end
assert(Client.Diagnostics():find("ForeverDungeonJournalAnchors=23/23", 1, true),
    "diagnostics must count all twenty-three moved frames, got " .. tostring(Client.Diagnostics()))
assert(type(Client.addon.Bridges:Get(ID).catalog) == "nil", "the anchors file must have no catalog")
local addons = Client.addon.Bridges:Get(ID).addons
assert(type(addons) == "table" and #addons == 1 and addons[1] == FOLDER, "the anchors file must cover the journal's folder")
assert(type(Client.addon.AddonWindowCatalog[FOLDER]) == "table",
    "the journal catalog of Bridge.lua must still be registered")

-- The other load order registers both as well.
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
Client.Load(PATH)
Client.Load(MAIN)
assert(Registered(ID) and Registered(FOLDER), "both files must register when the anchors file loads first")
assert(next(Client.Errors()) == nil, "neither load order may raise an error")

-- 5. A frame created after the file loaded is picked up by the next tick
local chooser = Make(SPOTS[13])
local journal = Make(SPOTS[1])
Expect(chooser, "CENTER>CENTER 0.0,60.0", "a frame created after load stays put until the next refresh")
Client.Tick()
Expect(chooser, "CENTER>CENTER -1280.0,60.0", "the mode chooser created later must move on the next tick")
Expect(journal, "CENTER>CENTER -1280.0,10.0", "the journal created later must move on the next tick")

-- A box the addon re-anchors to its default and then shows (HomeEdit.lua, RunLogUI.lua) moves on Show.
local resetAsk = Make(SPOTS[17])
resetAsk:Hide()
Client.Tick()
Expect(resetAsk, "TOP>TOP -1280.0,-135.0", "the reset box must move on the tick")
resetAsk:ClearAllPoints()
resetAsk:SetPoint("TOP", UIParent, "TOP", 0, -135)
resetAsk:Show()
Expect(resetAsk, "TOP>TOP -1280.0,-135.0", "the reset box re-anchored before Show must move on Show")

-- 8a. Confirm boxes and notices the addon centres on its own frames are left alone.
local confirm = Make(SPOTS[14])
local done = Make(SPOTS[15])
local notice = Make(SPOTS[18])
local tracker = Make(SPOTS[19])
confirm:ClearAllPoints()
confirm:SetPoint("CENTER", chooser, "CENTER", 0, 0)        -- RPGMode.lua: centred on its parent card
done:ClearAllPoints()
done:SetPoint("CENTER", journal, "CENTER", 0, 0)           -- RPGMode.lua: centred on the open journal
notice:ClearAllPoints()
notice:SetPoint("CENTER", tracker, "CENTER", 0, 0)         -- RunLogUI.lua: centred on the run tracker
Client.Tick()
Expect(confirm, "CENTER>CENTER@ForeverDungeonJournalModeChooser 0.0,0.0", "a confirm box on the chooser must be left alone")
Expect(done, "CENTER>CENTER@ForeverDungeonJournalFrame 0.0,0.0", "a box on the journal must be left alone")
Expect(notice, "CENTER>CENTER@ForeverDungeonJournalRunTracker 0.0,0.0", "a notice on the tracker must be left alone")
confirm:ClearAllPoints()
confirm:SetPoint("CENTER", UIParent, "CENTER", 0, 0)       -- no parent given: UIParent
Client.Tick()
Expect(confirm, "CENTER>CENTER -1280.0,0.0", "a confirm box on UIParent must move")

-- RouteReady.lua: the ready box is centred on the arrow once the arrow has a place (left alone),
-- and re-anchored to its UIParent fallback before each Show (moved on Show).
local arrowNow = Make(SPOTS[7])
local ready = Make(SPOTS[22])
ready:Hide()
ready:ClearAllPoints()
ready:SetPoint("CENTER", arrowNow, "CENTER", 0, 0)
ready:Show()
Client.Tick()
Expect(ready, "CENTER>CENTER@ForeverDungeonJournalArrow 0.0,0.0", "a ready box on the arrow must be left alone")
ready:Hide()
ready:ClearAllPoints()
ready:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
ready:Show()
Expect(ready, "CENTER>CENTER -1280.0,120.0", "a ready box at its fallback must move on Show")

-- 8b. Saved spots (MapMarkers.lua arrow, RunLogUI.lua tracker, QuestText.lua tracker) are left alone.
local arrow = Make(SPOTS[7])
arrow:ClearAllPoints()
arrow:SetPoint("TOP", UIParent, "TOP", 300, -90)
tracker:ClearAllPoints()
tracker:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -400, -300)
local quest = Make(SPOTS[11])
quest:ClearAllPoints()
quest:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 900, 1000)
Client.Tick()
Expect(arrow, "TOP>TOP 300.0,-90.0", "an arrow at its saved spot must be left alone")
Expect(tracker, "TOPRIGHT>TOPRIGHT -400.0,-300.0", "a run tracker at its saved spot must be left alone")
Expect(quest, "TOPLEFT>BOTTOMLEFT 900.0,1000.0", "a quest tracker at its saved spot must be left alone")

-- 8c. Scaled frames: the favourites window follows the journal scale (Resize.lua SyncPopupScale,
-- 0.8: k = 1.25, -260 - 1280 * 1.25 = -1860) and the run tracker its own scale (1.25: k = 0.8,
-- -260 - 2560 * 0.8 = -2308). The small map divides its default by its own scale
-- (WorldMapOverlay.lua SmallPlace, 0.7: -24 / 0.7 - 2560 / 0.7 = -3691.4, -250 / 0.7 = -357.1).
local favourites = Client.Frame("ForeverDungeonJournalFavourites", UIParent, { scale = 0.8 })
favourites:SetPoint("CENTER", UIParent, "CENTER", -260, 20)
tracker:ClearAllPoints()
tracker:SetScale(1.25)
tracker:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -260, -220)
local smallMap = Client.Frame("ForeverDungeonJournalSmallMap", UIParent, { scale = 0.7 })
smallMap:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -24 / 0.7, -250 / 0.7)
Client.Tick()
Expect(favourites, "CENTER>CENTER -1860.0,20.0", "a scaled favourites window must shift in its own units")
Expect(tracker, "TOPRIGHT>TOPRIGHT -2308.0,-220.0", "a scaled run tracker must shift in its own units")
Expect(smallMap, "TOPRIGHT>TOPRIGHT -3691.4,-357.1", "a small map at scale 0.7 must shift from its scaled default")

-- 8d. The journal root placed by Offhand's Addon windows (TOPLEFT to BOTTOMLEFT) is left alone, and
-- when that placement is released back to the fitted anchor the fitter keeps it.
journal:ClearAllPoints()
journal:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 100, 900)
Client.Tick()
Expect(journal, "TOPLEFT>BOTTOMLEFT 100.0,900.0", "a journal placed by Addon windows must be left alone")
journal:ClearAllPoints()
journal:SetPoint("CENTER", UIParent, "CENTER", -1280, 10)
Client.Tick()
Expect(journal, "CENTER>CENTER -1280.0,10.0", "a released journal back on the fitted spot must stay there")

-- 6. A dragged frame is left alone; unspanned puts moved frames back
local runLog = Make(SPOTS[16])
runLog:ClearAllPoints()
runLog:SetPoint("CENTER", UIParent, "CENTER", 200, 50)
Client.Tick()
Expect(runLog, "CENTER>CENTER 200.0,50.0", "a run log the player dragged must be left alone")
Client.spanned = false
Client.Tick()
Expect(journal, "CENTER>CENTER 0.0,10.0", "unspanned must put the journal back at its default")
Expect(chooser, "CENTER>CENTER 0.0,60.0", "unspanned must put the chooser back at its default")
Expect(resetAsk, "TOP>TOP 0.0,-135.0", "unspanned must put the reset box back at its default")
Expect(confirm, "CENTER>CENTER 0.0,0.0", "unspanned must put the confirm box back at its default")
Expect(favourites, "CENTER>CENTER -260.0,20.0", "unspanned must put the scaled favourites window back")
Expect(tracker, "TOPRIGHT>TOPRIGHT -260.0,-220.0", "unspanned must put the scaled run tracker back")
Expect(smallMap, "TOPRIGHT>TOPRIGHT -34.3,-357.1", "unspanned must put the scaled small map back")
Expect(runLog, "CENTER>CENTER 200.0,50.0", "unspanned must leave the dragged run log alone")
Expect(arrow, "TOP>TOP 300.0,-90.0", "unspanned must leave the saved arrow alone")

-- 7. The game on the right half
Client.spanned = true
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(journal, "CENTER>CENTER 1280.0,10.0", "the journal must follow the game to the right half")
Expect(chooser, "CENTER>CENTER 1280.0,60.0", "the chooser must follow the game to the right half")
Expect(resetAsk, "TOP>TOP 1280.0,-135.0", "the reset box must follow the game to the right half")
Expect(tracker, "TOPRIGHT>TOPRIGHT -260.0,-220.0", "the right half's top right is the screen's: no shift")
Expect(favourites, "CENTER>CENTER 1340.0,20.0", "the scaled favourites window: -260 + 1280 * 1.25")
Expect(smallMap, "TOPRIGHT>TOPRIGHT -34.3,-357.1", "the scaled small map needs no shift on the right half")

-- Every spot from scratch on the right half
Client.Reset({ loaded = { [FOLDER] = true }, rect = { 2560, 0, 5120, 1440 } })
Client.LoadOffhand()
Client.Load(MAIN)
Client.Load(PATH)
for _, spot in ipairs(SPOTS) do Make(spot) end
Client.Tick("layout")
for _, spot in ipairs(SPOTS) do
    Expect(_G[spot[1]], spot[4], spot[1] .. " must move to its spot on the right half")
end

-- 9. Diagnostics and errors (the two TOPRIGHT trackers and the TOPRIGHT small map need no shift on
-- the right half: 20 of 23)
local diag = Client.Diagnostics()
assert(type(diag) == "string" and diag:find("ForeverDungeonJournalAnchors=20/23", 1, true),
    "diagnostics must show ForeverDungeonJournalAnchors, got " .. tostring(diag))
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: ForeverDungeonJournal anchors (inert load, twenty-three spots, both load orders, shown boxes, journal-centred and arrow-centred boxes, saved spots, scale, Addon windows placement, dragged, unspanned, right half)")
