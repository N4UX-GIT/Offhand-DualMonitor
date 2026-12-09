-- Bridges/DandersFrames/Bridge.lua: inert loads; the party and raid containers moved from their
-- computed defaults (record / frameScale, raid plus GetRaidContainerOffset) on the left and right
-- layouts at a non-1 scale, refitted at once from their own SetPoint post-hook without recursion,
-- a player record left alone, nothing moved in combat and caught up afterwards; the test
-- containers, targeted displays, popup and Options dialogs; the unnamed click-cast popups through
-- get and their post-hooks; the addon table absent; unspanned and diagnostics.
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
local raidOffset = { 0, 0 }
local personalDB = { personalTargetedSpellSize = 40, personalTargetedSpellScale = 1,
    personalTargetedSpellMaxIcons = 5, personalTargetedSpellSpacing = 6, personalTargetedSpellGrowth = "RIGHT",
    personalTargetedSpellX = 0, personalTargetedSpellY = -150 }
local function Addon()
    DandersFrames = {
        ClickCast = {},
        GetRaidContainerOffset = function() return raidOffset[1], raidOffset[2] end,
        GetPersonalTargetedDB = function() return personalDB end,
    }
    return DandersFrames
end

-- Frames/Position.lua UpdateContainerPosition / UpdateRaidContainerPosition: SetScale, then
-- ClearAllPoints and SetPoint(CENTER, UIParent, CENTER, x / scale, y / scale).
local PARTY_SCALE, RAID_SCALE = 1.25, 0.5
local partyRecord = { 0, -325 }
local RAID_RECORD = { -6.666610717773438, -25 }
local function PlaceParty(f)
    f:SetScale(PARTY_SCALE)
    f:ClearAllPoints()
    f:SetPoint("CENTER", UIParent, "CENTER", partyRecord[1] / PARTY_SCALE, partyRecord[2] / PARTY_SCALE)
end
local function PlaceRaid(f)
    f:SetScale(RAID_SCALE)
    f:ClearAllPoints()
    f:SetPoint("CENTER", UIParent, "CENTER", (RAID_RECORD[1] + raidOffset[1]) / RAID_SCALE,
        (RAID_RECORD[2] + raidOffset[2]) / RAID_SCALE)
end

-- Frames/Init.lua: the party container is a plain Frame (its secure headers come later), the raid
-- container a SecureFrameTemplate frame, hidden until a raid.
local function Party()
    local f = Client.Frame("DandersFramesContainer", UIParent)
    PlaceParty(f)
    return f
end
local function Raid()
    local f = Client.Frame("DandersRaidFramesContainer", UIParent, { protected = true })
    PlaceRaid(f)
    return f
end

local function Centred(name, x, y, scale, shown)
    local f = Client.Frame(name, UIParent, { scale = scale, shown = shown })
    if x then f:SetPoint("CENTER", x, y) else f:SetPoint("CENTER") end
    return f
end

-- Counts the SetPoint calls a frame receives (installed after the bridge's own hook).
local function CountSetPoint(f)
    local counter = { n = 0 }
    hooksecurefunc(f, "SetPoint", function() counter.n = counter.n + 1 end)
    return counter
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when DandersFrames is not loaded
Inert(nil, "without DandersFrames")

-- 3. Inert on a non-Forever client
Inert({ loaded = { DandersFrames = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Fresh install, game on the left half (CENTER delta -1280,0): both containers move, in their
-- own scaled units (party 1.25: -1280 / 1.25 = -1024; raid 0.5: (-6.67 - 1280) / 0.5).
Client.Reset(LOADED)
Client.LoadOffhand()
Addon()
local party, raid = Party(), Raid()
Expect(party, "CENTER>CENTER 0.0,-260.0", "the party container starts at its record / scale")
Expect(raid, "CENTER>CENTER -13.3,-50.0", "the raid container starts at its record / scale")
Client.Load(PATH)
assert(Listed(), "the bridge must register when DandersFrames is loaded on Forever")
Expect(party, "CENTER>CENTER -1024.0,-260.0", "the party container must move on load")
Expect(raid, "CENTER>CENTER -2573.3,-50.0", "the raid container must move on load")
Diag("DandersFramesAnchors=2/22", "diagnostics must count the two moved containers")

-- 5. The addon puts a container back at its record (every layout, profile and roster pass): the
-- SetPoint post-hook fits it again at once, with exactly one SetPoint of its own (no recursion).
local partyCalls, raidCalls = CountSetPoint(party), CountSetPoint(raid)
PlaceParty(party)
Expect(party, "CENTER>CENTER -1024.0,-260.0", "the re-anchored party container must be refitted at once")
assert(partyCalls.n == 2, "the addon's SetPoint and one refit, got " .. partyCalls.n)
PlaceRaid(raid)
Expect(raid, "CENTER>CENTER -2573.3,-50.0", "the re-anchored raid container must be refitted at once")
assert(raidCalls.n == 2, "the addon's SetPoint and one refit, got " .. raidCalls.n)
Client.Tick()
assert(partyCalls.n == 2 and raidCalls.n == 2, "a tick on a fitted container must not set it again")

-- 6. The game on the right half (CENTER delta 1280,0)
Client.rect = { 2560, 0, 5120, 1440 }
Client.Geometry()
Expect(party, "CENTER>CENTER 1024.0,-260.0", "the party container must follow the game to the right half")
Expect(raid, "CENTER>CENTER 2546.7,-50.0", "the raid container must follow the game to the right half")
PlaceRaid(raid)
Expect(raid, "CENTER>CENTER 2546.7,-50.0", "the raid container is refitted on the right half too")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()
Expect(party, "CENTER>CENTER -1024.0,-260.0", "the party container must come back to the left half")

-- 7. Combat: nothing of the containers is moved, not by the hook and not by the tick; the first
-- tick after combat catches up.
Client.combat = true
PlaceRaid(raid)                                     -- Core.lua FullProfileRefresh's combat fallback
Expect(raid, "CENTER>CENTER -13.3,-50.0", "the raid container re-anchored in combat must not be refitted")
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(party, "CENTER>CENTER -1024.0,-260.0", "the party container must not follow a geometry change in combat")
Expect(raid, "CENTER>CENTER -13.3,-50.0", "the raid container must not move in combat")
Client.combat = false
Client.Tick()
Expect(party, "CENTER>CENTER 1024.0,-260.0", "the party container must catch up after combat")
Expect(raid, "CENTER>CENTER 2546.7,-50.0", "the raid container must catch up after combat")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 8. A player record (a mover drop or DandersFrames_SetPosition) is left alone, on the
-- re-anchor and on every tick after.
partyRecord = { 100, -200 }
PlaceParty(party)
Expect(party, "CENTER>CENTER 80.0,-160.0", "a player record must be left alone by the hook")
Client.Tick()
Expect(party, "CENTER>CENTER 80.0,-160.0", "a player record must be left alone by the tick")
partyRecord = { 0, -325 }
PlaceParty(party)
Expect(party, "CENTER>CENTER -1024.0,-260.0", "back at the shipped record, the container is fitted again")

-- 9. Anchor To: Main Group shifts the raid default by GetRaidContainerOffset (20,10 here).
raidOffset = { 20, 10 }
PlaceRaid(raid)
Expect(raid, "CENTER>CENTER -2533.3,-30.0", "the raid default must include the container offset")
raidOffset = { 0, 0 }
PlaceRaid(raid)

-- 10. The Options test containers (non-secure, made hidden on demand, re-anchored with the live ones).
local testParty = Client.Frame("DandersTestPartyContainer", UIParent, { shown = false })
PlaceParty(testParty)
local testRaid = Client.Frame("DandersTestRaidContainer", UIParent, { shown = false })
PlaceRaid(testRaid)
Client.Tick()
Expect(testParty, "CENTER>CENTER -1024.0,-260.0", "the test party container made later must move")
Expect(testRaid, "CENTER>CENTER -2573.3,-50.0", "the test raid container made later must move")
PlaceParty(testParty)
Expect(testParty, "CENTER>CENTER -1024.0,-260.0", "the test party container must be refitted at once")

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
Expect(party, "CENTER>CENTER 0.0,-260.0", "unspanned, the party container must go back")
Expect(raid, "CENTER>CENTER -13.3,-50.0", "unspanned, the raid container must go back")
Expect(testPanel, "CENTER>CENTER 300.0,0.0", "unspanned, the test panel must go back")
Expect(gui, "CENTER>CENTER 300.0,-40.0", "unspanned, the dragged settings window stays")
Diag("DandersFramesAnchors=0/22", "nothing is held moved when not spanned")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 15. The addon table absent (or without its functions): the containers still use the shipped
-- records, the personal block (whose default needs the addon's settings) and the click-cast
-- spots are skipped, and nothing errors.
Client.Reset(LOADED)
Client.LoadOffhand()
DandersFrames = nil
party, raid = Party(), Raid()
personal = Client.Frame("DandersFramesPersonalTargetedSpells", UIParent)
personal:SetPoint("CENTER", UIParent, "CENTER", -92, -150)
Client.Load(PATH)
Client.Tick()
Expect(party, "CENTER>CENTER -1024.0,-260.0", "without the addon table the party container still moves")
Expect(raid, "CENTER>CENTER -2573.3,-50.0", "without the addon table the raid offset is 0,0")
Expect(personal, "CENTER>CENTER -92.0,-150.0", "without the addon table the personal block is left alone")
DandersFrames = { ClickCast = 5 }
Client.Tick()
Expect(personal, "CENTER>CENTER -92.0,-150.0", "without GetPersonalTargetedDB the personal block is left alone")
Diag("DandersFramesAnchors=2/22", "diagnostics without the addon table")
assert(next(Client.Errors()) == nil, "the bridge must raise no error without the addon table")
DandersFrames = nil

print("PASS: DandersFrames bridge (inert loads, containers left/right/scale/hook/record/combat/offset, test containers, targeted, popups, dialogs, click-cast get and hooks, absent table, unspanned)")
