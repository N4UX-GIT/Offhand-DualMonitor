-- The addon owns its group frames and previews. Alert and dialog placement uses the game rectangle.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/DandersFrames/Bridge.lua"
local ID = "DandersFrames"
local LOADED = { loaded = { DandersFrames = true } }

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

-- The addon table (Core/Config.lua DandersFrames = DF) with the pieces the bridge reads.
local personalDB = { personalTargetedSpellSize = 40, personalTargetedSpellScale = 1,
    personalTargetedSpellMaxIcons = 5, personalTargetedSpellSpacing = 6, personalTargetedSpellGrowth = "RIGHT",
    personalTargetedSpellX = 0, personalTargetedSpellY = -150 }
local function Addon()
    DandersFrames = {
        ClickCast = {},
        GetPersonalTargetedDB = function() return personalDB end,
    }
    return DandersFrames
end

local function Centred(name, x, y, scale, shown)
    local f = Client.Frame(name, UIParent, { scale = scale, shown = shown })
    if x then f:SetPoint("CENTER", x, y) else f:SetPoint("CENTER") end
    return f
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when DandersFrames is not loaded
Inert(nil, "without DandersFrames")

-- 3. Inert on a non-Forever client
Inert({ loaded = { DandersFrames = true }, toc = 120107 }, "on a non-Forever client")

-- The mover saves its original record plus the visual drag delta. Both native containers
-- and both previews must keep the same coordinate system on either side of combat.
Client.Reset(LOADED)
Client.LoadOffhand()
Addon()
local containers = {}
for _, name in ipairs({ "DandersFramesContainer", "DandersRaidFramesContainer",
    "DandersTestPartyContainer", "DandersTestRaidContainer" }) do
    local frame = Client.Frame(name, UIParent, { protected = name == "DandersRaidFramesContainer" })
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, -325)
    containers[#containers + 1] = frame
end
local originalSetPoint = containers[1].SetPoint
Client.Load(PATH)
assert(Listed(), "the bridge must register on Forever")
for _, combat in ipairs({ false, true, false }) do
    Client.combat = combat
    Client.Tick()
    Client.Geometry()
    for _, frame in ipairs(containers) do
        assert(frame.SetPoint == originalSetPoint and next(frame.hooks) == nil, "group frames must stay unhooked")
        Expect(frame, "CENTER>CENTER 0.0,-325.0", "each container stays at its mover record")
        frame:ClearAllPoints()
        frame:SetPoint("CENTER", UIParent, "CENTER", 15, -325)
        Expect(frame, "CENTER>CENTER 15.0,-325.0", "the first drag must land at the original record plus its delta")
        frame:ClearAllPoints()
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, -325)
    end
end

-- 11. Targeted displays: the personal block's default moves against growth (RIGHT: -2 * (40 + 6)),
-- the list sits at 0,-10; both are re-anchored on every update.
local personal = Client.Frame("DandersFramesPersonalTargetedSpells", UIParent, { shown = false })
personal:SetPoint("CENTER", UIParent, "CENTER", -92, -150)
local list = Client.Frame("DandersFramesTargetedListContainer", UIParent, { shown = false })
list:SetPoint("CENTER", UIParent, "CENTER", 0, -10)
Client.Tick()
Expect(personal, "CENTER>CENTER -1372.0,-150.0", "the personal targeted spells must move")
Expect(list, "CENTER>CENTER -1280.0,-10.0", "the targeted list must move")
list:ClearAllPoints()
list:SetPoint("CENTER", UIParent, "CENTER", 0, -10)
Expect(list, "CENTER>CENTER -1280.0,-10.0", "the targeted list must be refitted at once after a render pass")

-- 12. Popup, settings window, test panel and dialogs (the Options companion loads later).
local popup = Centred("DFPopupFrame", nil, nil, nil, false)
local gui = Centred("DandersFramesGUI")
local testPanel = Client.Frame("DandersFramesTestPanel", UIParent)
testPanel:SetPoint("CENTER", UIParent, "CENTER", 300, 0)
local macro = Centred("DFMacroEditorDialog", 0, 50, 0.8)
local picker = Centred("DFNicknamePicker")
Client.Tick()
Expect(gui, "CENTER>CENTER -1280.0,0.0", "the settings window must move")
Expect(testPanel, "CENTER>CENTER -980.0,0.0", "the test panel must move")
Expect(macro, "CENTER>CENTER -1600.0,50.0", "a scaled dialog must move in its own units")
Expect(picker, "CENTER>CENTER -1280.0,0.0", "the nickname picker must move")
popup:ClearAllPoints()
popup:SetPoint("CENTER")
popup:Show()
Expect(popup, "CENTER>CENTER -1280.0,0.0", "the popup must be refitted as it is re-centred and shown")
gui:ClearAllPoints()
gui:SetPoint("CENTER", UIParent, "CENTER", 300, -40)
Client.Tick()
Expect(gui, "CENTER>CENTER 300.0,-40.0", "a dragged settings window must be left alone")

-- 13. The unnamed click-cast popups: get through DandersFrames.ClickCast, fitted as they open by the
-- post-hooks once the Options companion defines the functions (a new frame on every call).
local CC = DandersFrames.ClickCast
function CC:ShowClickCastConflictPopup()
    if self.conflictPopup then self.conflictPopup:Hide() end
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetPoint("CENTER")
    self.conflictPopup = f
end
function CC:ShowBlizzardClickCastWarning()
    if self.blizzardWarningPopup then self.blizzardWarningPopup:Hide() end
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetPoint("CENTER")
    self.blizzardWarningPopup = f
end
Client.Tick()                                       -- installs the two post-hooks
CC:ShowClickCastConflictPopup()
Expect(CC.conflictPopup, "CENTER>CENTER -1280.0,0.0", "the conflict popup must be fitted as it opens")
local first = CC.conflictPopup
CC:ShowClickCastConflictPopup()
assert(CC.conflictPopup ~= first, "a new popup per call")
Expect(CC.conflictPopup, "CENTER>CENTER -1280.0,0.0", "the second conflict popup must be fitted as it opens")
CC:ShowBlizzardClickCastWarning()
Expect(CC.blizzardWarningPopup, "CENTER>CENTER -1280.0,0.0", "the Blizzard warning must be fitted as it opens")

-- 14. Unspanned: everything held goes back to the addon's default; the dragged window stays.
Client.spanned = false
Client.Tick()
Expect(testPanel, "CENTER>CENTER 300.0,0.0", "unspanned, the test panel must go back")
Expect(gui, "CENTER>CENTER 300.0,-40.0", "unspanned, the dragged settings window stays")
Diag("DandersFramesAnchors=0/18", "nothing is held moved when not spanned")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 15. Without the addon settings the targeted display keeps its position.
Client.Reset(LOADED)
Client.LoadOffhand()
DandersFrames = nil
personal = Client.Frame("DandersFramesPersonalTargetedSpells", UIParent)
personal:SetPoint("CENTER", UIParent, "CENTER", -92, -150)
Client.Load(PATH)
Client.Tick()
Expect(personal, "CENTER>CENTER -92.0,-150.0", "without the addon table the personal block is left alone")
DandersFrames = { ClickCast = 5 }
Client.Tick()
Expect(personal, "CENTER>CENTER -92.0,-150.0", "without GetPersonalTargetedDB the personal block is left alone")
Diag("DandersFramesAnchors=0/18", "diagnostics without the addon table")
assert(next(Client.Errors()) == nil, "the bridge must raise no error without the addon table")
DandersFrames = nil

print("PASS: DandersFrames bridge (inert loads, native group and preview ownership, targeted, popups, dialogs, click-cast get and hooks, absent table, unspanned)")
