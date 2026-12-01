-- Bridges/NovaInstanceTracker/Bridge.lua: inert loads, Nova Instance Tracker's windows moved from
-- their default spots onto the game rectangle, dragged windows, unspanned, the right half, and
-- the bouncing loot reminder text shifted through its SetPoint hook.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/NovaInstanceTracker/Bridge.lua"
local ID = "NovaInstanceTracker"
local FOLDER = "NovaInstanceTracker"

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

-- A window anchored as the addon's source does: SetPoint(point, UIParent, x, y) or with a relative point.
local function Window(name, point, relPoint, x, y, parentless)
    local parent = UIParent
    if parentless then parent = nil end
    local f = Client.Frame(name, parent)
    if relPoint then
        f:SetPoint(point, UIParent, relPoint, x, y)
    else
        f:SetPoint(point, UIParent, x, y)
    end
    return f
end

-- Modules/LootReminder.lua: a 1x1 frame at CENTER -10,100, re-anchored by the bounce animation
-- (and by updateLootReminderFrame from the settings) without ClearAllPoints.
local function Reminder()
    local f = Client.Frame("NITLootReminderFrame", UIParent)
    f:SetSize(1, 1)
    f:SetPoint("CENTER", UIParent, -10, 100)
    return f
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Nova Instance Tracker is not loaded
Inert({}, "Nova Instance Tracker not loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { [FOLDER] = true }, toc = 120107 }, "retail client")

-- 4. Active, game on the left half of 5120x1440: CENTER delta -1280,0.
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
local instance = Window("NITInstanceFrame", "CENTER", nil, 0, 100)
local alts = Window("NITAltsFrame", "CENTER", nil, 0, 100)
local tradeLog = Window("NITTradeLogFrame", "CENTER", nil, 20, 120)
local tradeCopy = Window("NITTradeCopyFrame", "CENTER", nil, -70, 150)
local copy = Window("NITCopyFrame", "CENTER", nil, -100, 100, true)
local instanceDC = Window("NITInstanceFrameDC", "CENTER", nil, 0, 200)
local charsDC = Window("NITCharsFrameDC", "CENTER", nil, 0, 200)
local notes = Window("NovaInstanceTrackerUpdateNotesFrame", "TOP", "CENTER", 30, 200)
local reminder = Reminder()
Client.Load(PATH)
assert(Listed(), "the bridge must register when Nova Instance Tracker is loaded on Forever")
Client.Tick()
Expect(instance, "CENTER>CENTER -1280.0,100.0", "the instance log must move to the game rectangle")
Expect(alts, "CENTER>CENTER -1280.0,100.0", "the alts window must move")
Expect(tradeLog, "CENTER>CENTER -1260.0,120.0", "the trade log must move")
Expect(tradeCopy, "CENTER>CENTER -1350.0,150.0", "the trade copy window must move")
Expect(copy, "CENTER>CENTER -1380.0,100.0", "the parentless copy window must move")
Expect(instanceDC, "CENTER>CENTER -1280.0,200.0", "the instance delete confirmation must move")
Expect(charsDC, "CENTER>CENTER -1280.0,200.0", "the character delete confirmation must move")
Expect(notes, "TOP>CENTER -1250.0,200.0", "the update notes must move")
Expect(reminder, "CENTER>CENTER -1290.0,100.0", "the loot reminder must be shifted once hooked")
Diag("NovaInstanceTrackerAnchors=8/12", "diagnostics must count the moved windows")
Diag("NovaInstanceTrackerReminder=1", "diagnostics must count the reminder shift")

-- The options reset puts the instance log back at its default; it moves again as it shows.
instance:Hide()
instance:ClearAllPoints()
instance:SetPoint("CENTER", UIParent, 0, 100)
instance:Show()
Expect(instance, "CENTER>CENTER -1280.0,100.0", "the instance log must move again on Show()")

-- 5. Windows created later (lockouts, level log, loot lists) are picked up by the next tick.
local lockouts = Client.Frame("NRCLockoutsFrame", UIParent)
lockouts:SetPoint("CENTER", UIParent, 0, 330)
lockouts:ClearAllPoints()
lockouts:SetPoint("TOP", UIParent, "CENTER", 0, 270)
local levelLog = Window("NITLevelLogFrame", "CENTER", nil, 0, 100)
local list = Window("NITLootReminderListFrame", "CENTER", nil, 0, 100)
local remnants = Window("NITRemantsFrame", "CENTER", nil, 0, 100)
Client.Tick()
Expect(lockouts, "TOP>CENTER -1280.0,270.0", "the lockouts window made later must move")
Expect(levelLog, "CENTER>CENTER -1280.0,100.0", "the level log made later must move")
Expect(list, "CENTER>CENTER -1280.0,100.0", "the loot reminder list made later must move")
Expect(remnants, "CENTER>CENTER -1280.0,100.0", "the remnants window made later must move")

-- 8. The bounce animation and the settings write unshifted centre anchors; each is shifted at once.
reminder:SetPoint("CENTER", UIParent, "CENTER", -10, 100 + 25)
Expect(reminder, "CENTER>CENTER -1290.0,125.0", "a bounce step must be shifted at once")
reminder:SetPoint("CENTER", UIParent, -10, 150)
Expect(reminder, "CENTER>CENTER -1290.0,150.0", "the settings spot must be shifted at once")
Client.Tick()
Expect(reminder, "CENTER>CENTER -1290.0,150.0", "a tick must not shift the reminder twice")
reminder:SetPoint("CENTER", UIParent, "TOP", 0, -50)
Expect(reminder, "CENTER>TOP 0.0,-50.0", "an anchor on another point must not be touched")
reminder:ClearAllPoints()
reminder:SetPoint("CENTER", UIParent, -10, 100)

-- 6. Dragged windows are left alone; unspanned puts moved windows back.
alts:ClearAllPoints()
alts:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 300, 900)
tradeLog:ClearAllPoints()
tradeLog:SetPoint("CENTER", UIParent, "CENTER", 400, -50)
Client.Tick()
Expect(alts, "TOPLEFT>BOTTOMLEFT 300.0,900.0", "a dragged alts window must be left alone")
Expect(tradeLog, "CENTER>CENTER 400.0,-50.0", "a dragged trade log must be left alone")
Client.spanned = false
Client.Tick()
Expect(instance, "CENTER>CENTER 0.0,100.0", "unspanned must put the instance log back")
Expect(lockouts, "TOP>CENTER 0.0,270.0", "unspanned must put the lockouts window back")
Expect(notes, "TOP>CENTER 30.0,200.0", "unspanned must put the update notes back")
Expect(reminder, "CENTER>CENTER -10.0,100.0", "unspanned must put the reminder back at the addon's spot")
Expect(tradeLog, "CENTER>CENTER 400.0,-50.0", "unspanned must leave the dragged trade log alone")

-- 7. The game on the right half: CENTER delta 1280,0.
Client.spanned = true
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(instance, "CENTER>CENTER 1280.0,100.0", "the instance log must follow the game to the right half")
Expect(tradeCopy, "CENTER>CENTER 1210.0,150.0", "the trade copy window must follow the game to the right half")
Expect(lockouts, "TOP>CENTER 1280.0,270.0", "the lockouts window must follow the game to the right half")
Expect(reminder, "CENTER>CENTER 1270.0,100.0", "the reminder must follow the game to the right half")
reminder:SetPoint("CENTER", UIParent, "CENTER", -10, 140)
Expect(reminder, "CENTER>CENTER 1270.0,140.0", "a bounce step on the right half must be shifted")

-- A reminder at a scale of 0.5 is shifted in its own units (k = 2).
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
local scaled = Reminder()
scaled:SetScale(0.5)
Client.Load(PATH)
Expect(scaled, "CENTER>CENTER -2570.0,100.0", "a scaled reminder must be shifted in its own units")

-- A reminder made after the bridge loaded is hooked by the next tick.
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
Client.Load(PATH)
Diag("NovaInstanceTrackerReminder=-", "diagnostics must show the reminder as absent")
local late = Reminder()
Client.Tick()
Expect(late, "CENTER>CENTER -1290.0,100.0", "a reminder made later must be shifted by the next tick")
late:SetPoint("CENTER", UIParent, "CENTER", -10, 130)
Expect(late, "CENTER>CENTER -1290.0,130.0", "the late reminder's bounce must be shifted")

-- 9. Diagnostics and errors
Diag("NovaInstanceTrackerAnchors=0/12", "diagnostics must show the anchor token")
Diag("NovaInstanceTrackerReminder=2", "diagnostics must count the late reminder's shifts")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: NovaInstanceTracker bridge (inert load, windows fit, later windows, dragged, unspanned, right half, loot reminder SetPoint hook)")
