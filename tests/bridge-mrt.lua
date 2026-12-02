-- Bridges/MRT/Bridge.lua: inert loads, Method Raid Tools' windows and raid displays moved from
-- their default spots onto the game rectangle, frames reached through GMRT.A, dragged frames,
-- unspanned and the right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/MRT/Bridge.lua"
local ID = "MRT"
local FOLDER = "MRT"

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

local function Framed(name, point, relPoint, x, y)
    local f = Client.Frame(name, UIParent)
    f:SetPoint(point, UIParent, relPoint, x, y)
    return f
end

-- core.lua: _G.GMRT is the addon table, its modules are in GMRT.A[name].
local function DefineMRT()
    GMRT = { A = {} }
    return GMRT
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when MRT is not loaded
Inert({}, "MRT not loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { [FOLDER] = true }, toc = 120107 }, "retail client")

-- 4. Active, game on the left half of 5120x1440: CENTER and TOP delta -1280,0.
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
local mrt = DefineMRT()
local options = Client.Frame("MRTOptionsFrame", UIParent, { shown = false })
options:SetPoint("CENTER", 0, 0)
local fightLog = Framed("GMRTBWInterfaceFrame", "CENTER", "CENTER", 0, 0)
local battleRes = Client.Frame("MRTBattleRes", UIParent)
battleRes:SetPoint("TOP", 0, -200)
local marks = Framed("MRTMarksBar", "CENTER", "CENTER", 0, 0)
local timer = Client.Frame("MRTCombatTimer", UIParent)
timer:SetPoint("CENTER", 0, 0)
local note = Framed("MRTNote", "TOPLEFT", "CENTER", -150, 250)
local raidCheck = Framed(nil, "CENTER", "CENTER", 0, 0)
local reminder = Client.Frame(nil, UIParent)
reminder:SetPoint("CENTER", UIParent, "TOP", 0, -100)
local bars = Client.Frame(nil, UIParent)
bars:SetPoint("CENTER", UIParent, "TOP", 0, -250)
local popup = Framed(nil, "RIGHT", "CENTER", -200, 0)
mrt.A.RaidCheck = { frame = raidCheck }
mrt.A.Reminder2 = { frame = reminder, frameBars = bars, popup = popup }
Client.Load(PATH)
assert(Listed(), "the bridge must register when MRT is loaded on Forever")
Client.Tick()
Expect(options, "CENTER>CENTER -1280.0,0.0", "the options window must move to the game rectangle")
Expect(fightLog, "CENTER>CENTER -1280.0,0.0", "the fight log must move")
Expect(battleRes, "TOP>TOP -1280.0,-200.0", "the battle res tracker must move to the top of the game rectangle")
Expect(marks, "CENTER>CENTER -1280.0,0.0", "the marks bar must move")
Expect(timer, "CENTER>CENTER -1280.0,0.0", "the combat timer must move")
Expect(note, "TOPLEFT>CENTER -1430.0,250.0", "the note window must move")
Expect(raidCheck, "CENTER>CENTER -1280.0,0.0", "the ready check window reached through GMRT.A must move")
Expect(reminder, "CENTER>TOP -1280.0,-100.0", "the reminder text anchor must move")
Expect(bars, "CENTER>TOP -1280.0,-250.0", "the reminder bars anchor must move")
Expect(popup, "RIGHT>CENTER -1480.0,0.0", "the reminder share popup must move")
Diag("MRTAnchors=10/14", "diagnostics must count the moved frames")

-- The options window re-anchored at its default moves as it shows.
options:ClearAllPoints()
options:SetPoint("CENTER", 0, 0)
options:Show()
Expect(options, "CENTER>CENTER -1280.0,0.0", "the options window must move on Show()")

-- The marks bar reset button puts the bar back at its default; the next tick moves it.
marks:ClearAllPoints()
marks:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
Client.Tick()
Expect(marks, "CENTER>CENTER -1280.0,0.0", "a reset marks bar must move again")

-- 5. Frames created after the bridge loaded (chat window, personal note, cooldowns, VisNote popup).
local chat = Client.Frame("MRTToChatWindow", UIParent)
chat:SetPoint("CENTER")
local personal = Framed("MRTNotePersonal", "TOPLEFT", "CENTER", -150, 250)
local cooldowns = Framed(nil, "CENTER", "CENTER", 0, 0)
local visPopup = Framed(nil, "RIGHT", "CENTER", -200, 0)
mrt.A.ExCD2 = { frame = cooldowns }
mrt.A.VisNote = { popup = visPopup }
Client.Tick()
Expect(chat, "CENTER>CENTER -1280.0,0.0", "the chat window made later must move")
Expect(personal, "TOPLEFT>CENTER -1430.0,250.0", "the personal note made later must move")
Expect(cooldowns, "CENTER>CENTER -1280.0,0.0", "the cooldowns frame made later must move")
Expect(visPopup, "RIGHT>CENTER -1480.0,0.0", "the VisNote popup made later must move")

-- 8. A module without the field, or a module table that is not a table, is skipped without error.
mrt.A.ExCD2 = "broken"
mrt.A.VisNote = {}
Client.Tick()
Expect(cooldowns, "CENTER>CENTER -1280.0,0.0", "a frame no longer reachable must not be touched")

-- 6. Dragged frames (saved as TOPLEFT -> BOTTOMLEFT GetLeft/GetTop) are left alone; unspanned puts moved frames back.
battleRes:ClearAllPoints()
battleRes:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 2700, 1200)
note:ClearAllPoints()
note:SetPoint("TOPLEFT", UIParent, "CENTER", -500, 250)
Client.Tick()
Expect(battleRes, "TOPLEFT>BOTTOMLEFT 2700.0,1200.0", "a dragged battle res tracker must be left alone")
Expect(note, "TOPLEFT>CENTER -500.0,250.0", "a note window at another spot must be left alone")
Client.spanned = false
Client.Tick()
Expect(options, "CENTER>CENTER 0.0,0.0", "unspanned must put the options window back")
Expect(reminder, "CENTER>TOP 0.0,-100.0", "unspanned must put the reminder anchor back")
Expect(personal, "TOPLEFT>CENTER -150.0,250.0", "unspanned must put the personal note back")
Expect(battleRes, "TOPLEFT>BOTTOMLEFT 2700.0,1200.0", "unspanned must leave the dragged tracker alone")

-- 7. The game on the right half: delta 1280,0.
Client.spanned = true
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(options, "CENTER>CENTER 1280.0,0.0", "the options window must follow the game to the right half")
Expect(bars, "CENTER>TOP 1280.0,-250.0", "the bars anchor must follow the game to the right half")
Expect(popup, "RIGHT>CENTER 1080.0,0.0", "the reminder popup must follow the game to the right half")

-- A frame at a scale of 0.8 is moved in its own units (k = 1.25).
timer:ClearAllPoints()
timer:SetPoint("CENTER", 0, 0)
timer:SetScale(0.8)
Client.Tick()
Expect(timer, "CENTER>CENTER 1600.0,0.0", "a scaled frame must move in its own units")

-- Without GMRT the get spots are simply empty.
GMRT = nil
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
Client.Load(PATH)
Client.Tick()
Diag("MRTAnchors=0/14", "diagnostics must show the anchor token without frames")

-- 9. Diagnostics and errors
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: MRT bridge (inert load, named and GMRT.A frames, later frames, dragged, unspanned, right half, scale)")
