-- Bridges/NorthernSkyRaidTools/Bridge.lua: inert loads, the pace comparison display and the
-- timeline popups moved from their default spots onto the game rectangle, popups re-anchored on
-- every open, dragged frames, unspanned and the right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/NorthernSkyRaidTools/Bridge.lua"
local ID = "NorthernSkyRaidTools"
local FOLDER = "NorthernSkyRaidTools"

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

-- Timeline.lua: the popup is built once and re-anchored at CENTER (no ClearAllPoints) on each open.
local function Popup(name)
    local f = Client.Frame(name, UIParent, { shown = false })
    f:SetPoint("CENTER", UIParent, "CENTER")
    return f
end

local function Open(popup)
    popup:SetPoint("CENTER", UIParent, "CENTER")
    popup:Show()
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Northern Sky Raid Tools is not loaded
Inert({}, "Northern Sky Raid Tools not loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { [FOLDER] = true }, toc = 120107 }, "retail client")

-- 4. Active, game on the left half of 5120x1440: CENTER delta -1280,0.
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
local pace = Client.Frame("NSRTPaceComparisonFrame", UIParent)
pace:SetPoint("CENTER", UIParent, "CENTER", -400, 400)
local reminder = Popup("NSRTReminderDialogPopup")
Client.Load(PATH)
assert(Listed(), "the bridge must register when Northern Sky Raid Tools is loaded on Forever")
local addons = Client.addon.Bridges:Get(ID).addons
assert(type(addons) == "table" and #addons == 1 and addons[1] == "NorthernSkyRaidTools_UI",
    "the bridge must cover the NorthernSkyRaidTools_UI folder that makes the timeline popups")
Client.Tick()
Expect(pace, "CENTER>CENTER -1680.0,400.0", "the pace comparison display must move to the game rectangle")
Expect(reminder, "CENTER>CENTER -1280.0,0.0", "the reminder popup must move")
Diag("NorthernSkyRaidToolsAnchors=2/4", "diagnostics must count the moved frames")

-- The popup re-anchored at CENTER on the next open moves again as it shows.
reminder:Hide()
Open(reminder)
Expect(reminder, "CENTER>CENTER -1280.0,0.0", "a reopened popup must move on Show()")

-- 5. Popups created after the bridge loaded are picked up by the next tick.
local rename = Popup("NSRTRenameNotePopup")
local delete = Popup("NSRTDeleteNotePopup")
Client.Tick()
Expect(rename, "CENTER>CENTER -1280.0,0.0", "the rename popup made later must move")
Expect(delete, "CENTER>CENTER -1280.0,0.0", "the delete popup made later must move")
Open(delete)
Expect(delete, "CENTER>CENTER -1280.0,0.0", "the delete popup must move as it opens")

-- 8. A popup the player dragged keeps that anchor and gets a second CENTER one on the next open:
-- two anchors are never touched.
rename:ClearAllPoints()
rename:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 900, 1000)
rename:Hide()
Open(rename)
Expect(rename, "TOPLEFT>BOTTOMLEFT 900.0,1000.0 | CENTER>CENTER 0.0,0.0", "a popup with two anchors must be left alone")

-- 6. A dragged pace display (saved from GetPoint) is left alone; unspanned puts moved frames back.
pace:ClearAllPoints()
pace:SetPoint("CENTER", UIParent, "CENTER", -2000, 300)
Client.Tick()
Expect(pace, "CENTER>CENTER -2000.0,300.0", "a dragged pace display must be left alone")
Client.spanned = false
Client.Tick()
Expect(reminder, "CENTER>CENTER 0.0,0.0", "unspanned must put the reminder popup back")
Expect(delete, "CENTER>CENTER 0.0,0.0", "unspanned must put the delete popup back")
Expect(pace, "CENTER>CENTER -2000.0,300.0", "unspanned must leave the dragged pace display alone")

-- 7. The game on the right half: CENTER delta 1280,0.
Client.spanned = true
Client.rect = { 2560, 0, 5120, 1440 }
pace:ClearAllPoints()
pace:SetPoint("CENTER", UIParent, "CENTER", -400, 400)
Client.Tick()
Expect(pace, "CENTER>CENTER 880.0,400.0", "the pace display must follow the game to the right half")
Expect(reminder, "CENTER>CENTER 1280.0,0.0", "the reminder popup must follow the game to the right half")

-- 9. Diagnostics and errors
Diag("NorthernSkyRaidToolsAnchors=3/4", "diagnostics must show the anchor token")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: NorthernSkyRaidTools bridge (inert load, pace display and timeline popups, reopen, dragged, unspanned, right half)")
