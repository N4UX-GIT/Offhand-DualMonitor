-- Bridges/CraftersJournal/Bridge.lua: inert loads, the main window, options, What's New, help,
-- dialogs, investment and mail sales windows moved from their default spots onto the game
-- rectangle, the main window refitted as the addon re-centres it, the route assistant banner
-- reached through CraftersJournal.Assistant.Frame() and the farm panel and mini bar through
-- CraftersJournal.FarmUI.Panel() / Mini() (missing, erroring, no frame yet), the farm panel
-- refitted as FarmUI.ShowPanel re-places it, dragged, folded, resized, unspanned and right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/CraftersJournal/Bridge.lua"
local ID = "CraftersJournal"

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

-- The named windows, anchored as their source does: CreateFrame(..., UIParent), SetPoint("CENTER", 0, y).
local function Window(name, y)
    local f = Client.Frame(name, UIParent, { shown = false })
    f:SetPoint("CENTER", 0, y)
    return f
end

local WINDOWS = {
    { "CraftersJournalMainFrame", 0 },               -- UI.lua CreateMainFrame
    { "CraftersJournalOptionsFrame", 0 },            -- Options.lua CreateWindow
    { "CraftersJournalWhatsNew", 40 },               -- WhatsNew.lua CreateWindow
    { "CraftersJournalAssistantHelp", 40 },          -- Assistant.lua CreateHelp
    { "CraftersJournalExportDialog", 120 },          -- Export.lua Dialog
    { "CraftersJournalReportDialog", 120 },          -- HeaderUI.lua ReportDialog
    { "CraftersJournalPostConfirm", 120 },           -- UI.lua ConfirmDialog
    { "CraftersJournalInvestEntry", 60 },            -- InvestUI.lua EntryFrame
    { "CraftersJournalInvestCraft", 60 },            -- InvestUI.lua CraftFrame
    { "CraftersJournalInvestMail", 80 },             -- InvestUI.lua MailFrame
}

-- Assistant.lua CreateUI and ApplyLayout: the unnamed banner, A.Frame() returns it.
local banner
local function Banner()
    banner = Client.Frame(nil, UIParent)
    banner:SetPoint("TOP", UIParent, "TOP", 0, -140)
    return banner
end

-- UI.lua ES:KeepTabsOnScreen
local function KeepTabsOnScreen(main)
    main:ClearAllPoints()
    main:SetPoint("CENTER")
end

-- CraftersJournal_Farming/FarmUI.lua: the unnamed session panel and mini bar, CreateFrame(..., nil,
-- UIParent); FarmUI.Panel() / FarmUI.Mini() return them.
local panel, mini
local FarmUI = {
    Panel = function() return panel end,
    Mini = function() return mini end,
}

-- FarmUI.lua PlacePanel (no saved place), run by FarmUI.ShowPanel on every open
local function PlacePanel()
    panel:ClearAllPoints()
    panel:SetPoint("RIGHT", UIParent, "RIGHT", -120, 60)
end

-- FarmUI.lua CreatePanel and CreateMini (no saved mini place)
local function Farm()
    panel = Client.Frame(nil, UIParent, { shown = false })
    mini = Client.Frame(nil, UIParent, { shown = false })
    mini:SetPoint("RIGHT", UIParent, "RIGHT", -120, 160)
    PlacePanel()
end

-- FarmUI.lua PlaceTopRight, used by FarmUI.SetCollapsed
local function PlaceTopRight(f, x, y)
    f:ClearAllPoints()
    f:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", x, y)
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Crafter's Journal is not loaded
CraftersJournal = nil
Inert(nil, "without CraftersJournal")

-- 3. Inert on a non-Forever client
Inert({ loaded = { CraftersJournal = true }, toc = 120107 }, "on a non-Forever client")

-- 4. The banner's accessor missing, erroring or without a frame yet: nothing found, nothing raised
Client.Reset({ loaded = { CraftersJournal = true } })
Client.LoadOffhand()
CraftersJournal = nil
Client.Load(PATH)
assert(Listed(), "the bridge must register when CraftersJournal is loaded on Forever")
Client.Tick()
CraftersJournal = {}
Client.Tick()
CraftersJournal = { Assistant = {} }
Client.Tick()
CraftersJournal = { Assistant = { Frame = function() error("gone") end } }
Client.Tick()
CraftersJournal = { Assistant = { Frame = function() return banner end } }
banner = nil
Client.Tick()
banner = "not a frame"
Client.Tick()
CraftersJournal.FarmUI = {}
Client.Tick()
CraftersJournal.FarmUI = { Panel = function() error("gone") end, Mini = function() error("gone") end }
Client.Tick()
CraftersJournal.FarmUI = FarmUI
panel, mini = "not a frame", nil
Client.Tick()
panel = nil
Diag("CraftersJournalAnchors=0/13", "no frame means nothing moved")
assert(next(Client.Errors()) == nil, "a missing or erroring accessor must raise no error")

-- 5. Active, game on the left half: CENTER and TOP delta -1280,0
local frames = {}
for _, entry in ipairs(WINDOWS) do frames[entry[1]] = Window(entry[1], entry[2]) end
Client.Tick()
for _, entry in ipairs(WINDOWS) do
    Expect(frames[entry[1]], string.format("CENTER>CENTER -1280.0,%d.0", entry[2]), entry[1] .. " must move to the game monitor")
end
Diag("CraftersJournalAnchors=10/13", "diagnostics must count ten moved windows")

-- 6. The banner, built once the assistant starts (after the bridge loaded), is picked up by the next tick
Banner()
Client.Tick()
Expect(banner, "TOP>TOP -1280.0,-140.0", "the assistant banner must move to the game monitor")
Diag("CraftersJournalAnchors=11/13", "diagnostics must count eleven moved frames")

-- 6b. The farm panel and mini bar, built once the module loads: RIGHT delta -2560,0
Farm()
Client.Tick()
Expect(panel, "RIGHT>RIGHT -2680.0,60.0", "the farm panel must move to the game monitor")
Expect(mini, "RIGHT>RIGHT -2680.0,160.0", "the farm mini bar must move to the game monitor")
Diag("CraftersJournalAnchors=13/13", "diagnostics must count thirteen moved frames")
PlacePanel()                                                     -- FarmUI.ShowPanel
Expect(panel, "RIGHT>RIGHT -2680.0,60.0", "a re-placed farm panel must stay on the game monitor")
panel:Show()
PlacePanel()
Expect(panel, "RIGHT>RIGHT -2680.0,60.0", "a shown, re-placed farm panel must stay on the game monitor")

-- 7. ES:KeepTabsOnScreen re-centres the main window: refitted at once, without a tick
local main = frames.CraftersJournalMainFrame
KeepTabsOnScreen(main)
Expect(main, "CENTER>CENTER -1280.0,0.0", "a re-centred main window must stay on the game monitor")
main:Show()
KeepTabsOnScreen(main)
Expect(main, "CENTER>CENTER -1280.0,0.0", "a shown, re-centred main window must stay on the game monitor")

-- 8. The game on the right half: CENTER and TOP delta 1280,0
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(main, "CENTER>CENTER 1280.0,0.0", "the main window must follow the game to the right half")
Expect(frames.CraftersJournalWhatsNew, "CENTER>CENTER 1280.0,40.0", "What's New must follow the game to the right half")
Expect(banner, "TOP>TOP 1280.0,-140.0", "the banner must follow the game to the right half")
KeepTabsOnScreen(main)
Expect(main, "CENTER>CENTER 1280.0,0.0", "a re-centred main window must land on the right half")
Expect(panel, "RIGHT>RIGHT -120.0,60.0", "the farm panel must follow the game to the right half")
PlacePanel()
Expect(panel, "RIGHT>RIGHT -120.0,60.0", "a re-placed farm panel must stay at the right edge of the right half")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()
Expect(panel, "RIGHT>RIGHT -2680.0,60.0", "the farm panel must come back to the left half")
Expect(mini, "RIGHT>RIGHT -2680.0,160.0", "the farm mini bar must come back to the left half")

-- 9. Dragged, resized and restored frames are left alone; unspanned puts moved frames back
main:ClearAllPoints()
main:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 300, 1100)       -- UI.lua ScaleToCursor
local options = frames.CraftersJournalOptionsFrame
options:ClearAllPoints()
options:SetPoint("CENTER", UIParent, "CENTER", 400, 80)           -- dragged
banner:ClearAllPoints()
banner:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 900, 1300)     -- Assistant.lua ApplyLayout, db.left/top
PlaceTopRight(mini, 2400, 900)                                    -- FarmUI.SetCollapsed
Client.Tick()
Expect(main, "TOPLEFT>BOTTOMLEFT 300.0,1100.0", "a resized main window must be left alone")
Expect(options, "CENTER>CENTER 400.0,80.0", "a dragged options window must be left alone")
Expect(banner, "TOPLEFT>BOTTOMLEFT 900.0,1300.0", "a banner at its saved spot must be left alone")
Expect(mini, "TOPRIGHT>BOTTOMLEFT 2400.0,900.0", "a folded mini bar at its saved place must be left alone")
Client.spanned = false
Client.Tick()
Expect(frames.CraftersJournalInvestCraft, "CENTER>CENTER 0.0,60.0", "unspanned, an investment window must go back")
Expect(frames.CraftersJournalPostConfirm, "CENTER>CENTER 0.0,120.0", "unspanned, the confirmation must go back")
Expect(frames.CraftersJournalInvestMail, "CENTER>CENTER 0.0,80.0", "unspanned, the mail sales window must go back")
Expect(panel, "RIGHT>RIGHT -120.0,60.0", "unspanned, the farm panel must go back")
Expect(options, "CENTER>CENTER 400.0,80.0", "unspanned, a dragged window must stay where the player put it")
Expect(banner, "TOPLEFT>BOTTOMLEFT 900.0,1300.0", "unspanned, a dragged banner must stay")
Expect(mini, "TOPRIGHT>BOTTOMLEFT 2400.0,900.0", "unspanned, a folded mini bar must stay")

-- 10. The accessor going away after the banner was moved raises nothing
Client.Reset({ loaded = { CraftersJournal = true } })
Client.LoadOffhand()
CraftersJournal = { Assistant = { Frame = function() return banner end } }
Banner()
Client.Load(PATH)
Client.Tick()
Expect(banner, "TOP>TOP -1280.0,-140.0", "a banner present at load must move to the game monitor")
CraftersJournal.Assistant.Frame = function() error("gone") end
Client.Tick()
Diag("CraftersJournalAnchors=0/13", "an erroring accessor leaves no frame counted")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")
CraftersJournal, banner, panel, mini = nil, nil, nil, nil

print("PASS: CraftersJournal bridge (inert loads, windows fit, main window and farm panel refit, banner and farm accessors, dragged, folded, unspanned, right half)")
