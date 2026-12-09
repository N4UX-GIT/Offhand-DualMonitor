-- Bridges/Gargul/Bridge.lua: inert loads, Gargul's named frames moved from their default spot onto
-- the game rectangle, windows placed by Interface:restorePosition() moved at once (and refitted
-- after restoreDimensions() changes their scale), the item data progress bar refitted as Gargul
-- re-anchors it, saved spots, AceGUI widgets, dragged frames, unspanned and the right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/Gargul/Bridge.lua"
local ID = "Gargul"
local FOLDER = "Gargul"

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

-- Interface/Interface.lua: getPosition falls back to CENTER, UIParent, CENTER, 0, 0; restorePosition
-- applies it; restoreDimensions may change the scale.
local function DefineGargul()
    local saved, scales = {}, {}
    local Interface = {}
    function Interface:getPosition(identifier)
        local s = saved[identifier]
        if s then return s[1], UIParent, s[2], s[3], s[4] end
        return "CENTER", UIParent, "CENTER", 0, 0
    end
    function Interface:restorePosition(item, identifier)
        identifier = identifier or item:GetName()
        if not identifier then return false end
        item:ClearAllPoints()
        item:SetPoint(self:getPosition(identifier))
        return true
    end
    function Interface:restoreDimensions(item, identifier)
        identifier = identifier or item:GetName()
        item:SetSize(400, 300)
        if scales[identifier] then item:SetScale(scales[identifier]) end
    end
    Gargul = { Interface = Interface }
    return Interface, saved, scales
end

-- Interface:createWindow(): CENTER, restorePosition, restoreDimensions. Its Show() then runs
-- StartMoving/StopMovingOrSizing, which the mock stands in for by a TOPLEFT -> BOTTOMLEFT anchor.
local function CreateWindow(Interface, name)
    local w = Client.Frame(name, UIParent)
    w:SetPoint("CENTER", UIParent, "CENTER")
    Interface:restorePosition(w)
    Interface:restoreDimensions(w)
    return w
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Gargul is not loaded
Inert({}, "Gargul not loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { [FOLDER] = true }, toc = 120107 }, "retail client")

-- 4. Active, game on the left half of 5120x1440: CENTER delta -1280,0.
Gargul = nil
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
local Interface, saved, scales = DefineGargul()
local roller = Client.Frame("GargulUI_RollerUI_Window", UIParent)
roller:SetPoint(Interface:getPosition("Roller"))
local bidder = Client.Frame("GARGUL_GDKP_BIDDER_WINDOW", UIParent)
bidder:SetPoint(Interface:getPosition("Bidder"))
local reopen = Client.Frame("ReopenMasterLooterButton", UIParent, { kind = "Button" })
reopen:SetPoint(Interface:getPosition("ReopenMasterLooterUIButton"))
Client.Load(PATH)
assert(Listed(), "the bridge must register when Gargul is loaded on Forever")
Client.Tick()
Expect(roller, "CENTER>CENTER -1280.0,0.0", "the roll window must move to the game rectangle")
Expect(bidder, "CENTER>CENTER -1280.0,0.0", "the bidder window must move")
Expect(reopen, "CENTER>CENTER -1280.0,0.0", "the reopen button must move")
Diag("GargulAnchors=3/5", "diagnostics must count the moved frames")
Diag("GargulWindows=0/0", "diagnostics must show the hook installed")

-- 5. The gear panel made later is picked up by the next tick.
local gear = Client.Frame("GARGUL_GEAR_PANEL", UIParent)
gear:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
Client.Tick()
Expect(gear, "CENTER>CENTER -1280.0,0.0", "the gear panel made later must move")

-- 5b. Interface/ItemPicker.lua updateProgress(): the progress bar is re-anchored on every update,
-- TOP 0,-20 without an open picker, BOTTOMLEFT above it otherwise.
local function UpdateProgress(bar, left, top)
    bar:ClearAllPoints()
    if left and top then
        bar:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, top + 4)
    else
        bar:SetPoint("TOP", UIParent, "TOP", 0, -20)
    end
end
local progress = Client.Frame("GargulItemDataProgressBar", UIParent)
UpdateProgress(progress)
Client.Tick()
Expect(progress, "TOP>TOP -1280.0,-20.0", "the progress bar must move to the game rectangle's top")
UpdateProgress(progress, 700, 900)
Expect(progress, "BOTTOMLEFT>BOTTOMLEFT 700.0,904.0", "the progress bar above an open picker must be left alone")
UpdateProgress(progress)
Expect(progress, "TOP>TOP -1280.0,-20.0", "the next progress update must be refitted at once")

-- 8a. A createWindow() window is moved inside restorePosition(), before its Show() re-anchors it.
local ledger = CreateWindow(Interface, "Gargul.Interface.GDKP.Auctioneer.Window")
Expect(ledger, "CENTER>CENTER -1280.0,0.0", "a window placed by restorePosition must move at once")
Diag("GargulWindows=1/1", "diagnostics must count the placed window")

-- 8b. restoreDimensions() with a saved scale of 0.8 refits it in its own units (k = 1.25).
scales["Gargul.Interface.Importer.Window"] = 0.8
local importer = CreateWindow(Interface, "Gargul.Interface.Importer.Window")
Expect(importer, "CENTER>CENTER -1600.0,0.0", "a rescaled window must be refitted in its own units")

-- 8c. A window restored from a saved spot is left alone.
saved["Gargul.Interface.Locale.Window"] = { "CENTER", "CENTER", 300, 40 }
local locale = CreateWindow(Interface, "Gargul.Interface.Locale.Window")
Expect(locale, "CENTER>CENTER 300.0,40.0", "a window at its saved spot must be left alone")

-- 8d. An AceGUI widget passed to restorePosition() is a library window and is left alone.
local aceFrame = Client.Frame(nil, UIParent)
local widget = { frame = aceFrame, type = "Frame" }
function widget:GetName() return nil end
function widget:ClearAllPoints() aceFrame:ClearAllPoints() end
function widget:SetPoint(...) aceFrame:SetPoint(...) end
Interface:restorePosition(widget, "Settings")
Expect(aceFrame, "CENTER>CENTER 0.0,0.0", "an AceGUI widget must be left alone")

-- 8e. Show() re-anchors the window (StartMoving/StopMovingOrSizing): the bridge stops following it.
ledger:ClearAllPoints()
ledger:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 1080, 870)
Client.Tick()
Expect(ledger, "TOPLEFT>BOTTOMLEFT 1080.0,870.0", "a re-anchored window must be left alone")
Diag("GargulWindows=1/3", "only the importer is still held (restoreDimensions refitted it once)")

-- 6. Dragged frames are left alone; unspanned puts moved frames back.
bidder:ClearAllPoints()
bidder:SetPoint("CENTER", UIParent, "CENTER", 500, 200)
Client.Tick()
Expect(bidder, "CENTER>CENTER 500.0,200.0", "a dragged bidder must be left alone")
Client.spanned = false
Client.Tick()
Expect(roller, "CENTER>CENTER 0.0,0.0", "unspanned must put the roll window back")
Expect(progress, "TOP>TOP 0.0,-20.0", "unspanned must put the progress bar back")
Expect(importer, "CENTER>CENTER 0.0,0.0", "unspanned must put the placed window back")
Expect(bidder, "CENTER>CENTER 500.0,200.0", "unspanned must leave the dragged bidder alone")
Diag("GargulWindows=0/4", "unspanned windows are no longer held")

-- 7. The game on the right half: CENTER delta 1280,0. A window placed while unspanned is not
-- held, so a new restorePosition() (the next build) is what moves it.
Client.spanned = true
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(roller, "CENTER>CENTER 1280.0,0.0", "the roll window must follow the game to the right half")
Expect(gear, "CENTER>CENTER 1280.0,0.0", "the gear panel must follow the game to the right half")
Expect(progress, "TOP>TOP 1280.0,-20.0", "the progress bar must follow the game to the right half")
local onboarding = CreateWindow(Interface, "Gargul.Interface.Onboarding.Window")
Expect(onboarding, "CENTER>CENTER 1280.0,0.0", "a window placed on the right half must move there")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()
Expect(onboarding, "CENTER>CENTER -1280.0,0.0", "a held window must follow a geometry change")

-- The hook goes in once Gargul's Interface exists.
Gargul = nil
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
Client.Load(PATH)
Diag("GargulWindows=-", "diagnostics must show the hook as absent")
local lateInterface = DefineGargul()
Client.Tick()
local late = CreateWindow(lateInterface, "Gargul.popupMessage")
Expect(late, "CENTER>CENTER -1280.0,0.0", "a late hook must still move windows")

-- 9. Diagnostics and errors
Diag("GargulAnchors=0/5", "diagnostics must show the anchor token")
Diag("GargulWindows=1/1", "diagnostics must show the window token")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: Gargul bridge (inert load, named frames, restorePosition and restoreDimensions hooks, progress bar refit, saved spots, AceGUI, dragged, unspanned, right half)")
