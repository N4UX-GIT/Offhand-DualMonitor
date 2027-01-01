-- Bridges/NorthernSkyRaidTools/Bridge.lua: inert loads, the pace comparison display and the
-- timeline popups moved from their default spots onto the game rectangle, popups re-anchored on
-- every open, the layout editor panel, main window and Kit text boxes and dialogs (one in pixel
-- space), dragged frames, unspanned and the right half, the boss preview's unnamed status bar found
-- after StartEncounterPreview, and the "options could not load" prompt.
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
assert(type(addons) == "table" and #addons == 2 and addons[1] == "NorthernSkyRaidTools_UI"
    and addons[2] == "NorthernSkyRaidTools_Kit",
    "the bridge must cover the NorthernSkyRaidTools_UI and NorthernSkyRaidTools_Kit folders that make its frames")
Client.Tick()
Expect(pace, "CENTER>CENTER -1680.0,400.0", "the pace comparison display must move to the game rectangle")
Expect(reminder, "CENTER>CENTER -1280.0,0.0", "the reminder popup must move")
Diag("NorthernSkyRaidToolsAnchors=2/24", "diagnostics must count the moved frames")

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

-- 5b. The layout editor panel (TOP 0,-60), the main window and the Kit's text boxes and dialogs,
-- made later: TOP delta -1280,0. The Kit's dialogs are in pixel space (their own scale): at scale
-- 0.5 the offsets are doubled.
local hud = Client.Frame("NSRTEditModeHUD", UIParent)
hud:SetPoint("TOP", UIParent, "TOP", 0, -60)
local main = Client.Frame("NSUI", UIParent)
main:SetPoint("CENTER")
local export = Client.Frame("NSRTTextBox_PaceExport", UIParent)
export:SetPoint("CENTER", UIParent, "CENTER")
local import = Client.Frame("NSRTTextBox_AlertsImport", UIParent)
import:SetPoint("CENTER", UIParent, "CENTER")
local dialog = Client.Frame("NSRTDialog_Input_NewEncounterGroup", UIParent, { scale = 0.5 })
dialog:SetPoint("CENTER", UIParent, "CENTER")
Client.Tick()
Expect(hud, "TOP>TOP -1280.0,-60.0", "the layout editor panel must move to the game rectangle's top")
Expect(main, "CENTER>CENTER -1280.0,0.0", "the main window must move")
Expect(export, "CENTER>CENTER -1280.0,0.0", "a text box made later must move")
Expect(dialog, "CENTER>CENTER -2560.0,0.0", "a dialog at scale 0.5 must move by the scaled delta")

-- A text box the player dragged is left alone.
import:ClearAllPoints()
import:SetPoint("CENTER", UIParent, "CENTER", 600, 200)
Client.Tick()
Expect(import, "CENTER>CENTER 600.0,200.0", "a dragged text box must be left alone")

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
Expect(hud, "TOP>TOP 0.0,-60.0", "unspanned must put the layout editor panel back")
Expect(dialog, "CENTER>CENTER 0.0,0.0", "unspanned must put the scaled dialog back")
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
Expect(hud, "TOP>TOP 1280.0,-60.0", "the layout editor panel must follow the game to the right half")
Expect(main, "CENTER>CENTER 1280.0,0.0", "the main window must follow the game to the right half")
Expect(dialog, "CENTER>CENTER 2560.0,0.0", "the scaled dialog must follow the game to the right half")
Expect(import, "CENTER>CENTER 600.0,200.0", "the dragged text box must stay put")

-- 9. Diagnostics and errors
Diag("NorthernSkyRaidToolsAnchors=7/24", "diagnostics must show the anchor token")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 10. The boss preview's status bar: NorthernSkyRaidTools.lua sets _G.NorthernSkyRaidTools = NSI;
-- NorthernSkyRaidTools_UI UI/EncounterAlerts/Preview.lua defines NSI:StartEncounterPreview. The
-- "Preview Boss" click handler (UI/EncounterAlerts.lua) calls it, then RefreshBossPreview makes the
-- unnamed bar on the first preview (CreateBossPreviewStatus: 356x76, TOP 0,-18 on UIParent) and
-- shows it.
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
local started = true
NorthernSkyRaidTools = {}
function NorthernSkyRaidTools:StartEncounterPreview(encID, difficultyID, speed, onStop)
    return started
end
local decoy = Client.Frame(nil, UIParent)          -- another unnamed frame at the same spot, other size
decoy:SetSize(200, 40)
decoy:SetPoint("TOP", UIParent, "TOP", 0, -18)
Client.Load(PATH)
Client.Tick()
Diag("NorthernSkyRaidToolsPreviewBar=-", "no preview bar before the first preview")
local bar
local function PreviewBoss()
    local ok = NorthernSkyRaidTools:StartEncounterPreview(1, 1, 1, function() end)
    if not ok then return end
    if not bar then
        bar = Client.Frame(nil, UIParent, { shown = false })
        bar:SetSize(356, 76)
        bar:SetPoint("TOP", UIParent, "TOP", 0, -18)
        bar:SetFrameStrata("HIGH")
    end
    bar:Show()
end
started = false
PreviewBoss()
Client.RunTimers()
Diag("NorthernSkyRaidToolsPreviewBar=-", "a preview that did not start makes no bar")
started = true
PreviewBoss()
Expect(bar, "TOP>TOP 0.0,-18.0", "the bar is made after StartEncounterPreview returns")
Client.RunTimers()
Expect(bar, "TOP>TOP -1280.0,-18.0", "the boss preview bar must move to the game rectangle's top on the next frame")
Expect(decoy, "TOP>TOP 0.0,-18.0", "an unnamed frame of another size must be left alone")
Diag("NorthernSkyRaidToolsPreviewBar=found", "diagnostics must show the bar found")
bar:Hide()
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
PreviewBoss()
Client.RunTimers()
Expect(bar, "TOP>TOP 1280.0,-18.0", "the bar must follow the game to the right half")
Client.spanned = false
Client.Tick()
Expect(bar, "TOP>TOP 0.0,-18.0", "unspanned must put the bar back")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 11. The "options could not load" prompt (NorthernSkyRaidTools.lua NSI:ShowAddonPrompt: CENTER 0,0
-- set again before every Show).
Client.spanned = true
Client.rect = { 0, 0, 2560, 1440 }
local missing = Client.Frame("NSRTDialog_NSRT_UI_MISSING", UIParent, { shown = false })
local function Prompt()
    missing:ClearAllPoints()
    missing:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    missing:Show()
end
Prompt()
Client.Tick()
Expect(missing, "CENTER>CENTER -1280.0,0.0", "the prompt must move to the game rectangle")
missing:Hide()
Prompt()
Expect(missing, "CENTER>CENTER -1280.0,0.0", "the prompt re-anchored on show must move again as it shows")
Diag("NorthernSkyRaidToolsAnchors=2/24", "diagnostics must count the bar and the prompt")
NorthernSkyRaidTools = nil
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: NorthernSkyRaidTools bridge (inert load, pace display and timeline popups, reopen, dragged, unspanned, right half)")
