-- Bridges/GearQuest/Bridge.lua: inert loads, GearQuest Forever's windows, toast and tracker moved
-- from their default spots onto the game rectangle, the tracker fitted from its RestorePosition
-- hook before GearQuest re-anchors it, saved and dragged frames left alone.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/GearQuest/Bridge.lua"
local ID = "GearQuest"
local FOLDER = "GearQuestForever"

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

-- The centred windows, anchored as GearQuest's source does.
local CENTRED = { GearQuestLogFrame = 0, GearQuestCopyName = 48, GearQuestOrderNotice = 0 }

local function Centred(name, y)
    local f = Client.Frame(name, UIParent)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, y)
    return f
end

local function SimulateDialog()                     -- Preview.lua: dialog:SetPoint("CENTER")
    local f = Client.Frame("GearQuestSimulateDialog", UIParent)
    f:SetPoint("CENTER")
    return f
end

local function Toast()                              -- Toast.lua PositionFrame
    local f = Client.Frame("GearQuestObtainToast", UIParent, { kind = "Button" })
    f:ClearAllPoints()
    local height = UIParent:GetHeight() or 768
    f:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, math.floor(height * 0.20))
    return f
end

-- A GearQuest stand-in: _G.GearQuest.Tracker with Tracker.lua's RestorePosition and SetFrameSize.
local function NewGearQuest(savedPos)
    local Tracker = {}
    function Tracker:RestorePosition()
        local pos = savedPos
        self.frame:ClearAllPoints()
        if pos and pos.point then
            self.frame:SetPoint(pos.point, UIParent, pos.relPoint or pos.point, pos.x or 0, pos.y or 0)
        else
            self.frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -40, -120)
        end
    end
    function Tracker:SetFrameSize()
        local top, left = self.frame:GetTop(), self.frame:GetLeft()
        self.frame:ClearAllPoints()
        self.frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    end
    function Tracker:Create()
        self.frame = Client.Frame("GearQuestTracker", UIParent)
        self:RestorePosition()
        return self.frame
    end
    _G.GearQuest = { Tracker = Tracker }
    return Tracker
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when GearQuest Forever is not loaded
Inert(nil, "without GearQuest Forever")

-- 3. Inert on a non-Forever client
Inert({ loaded = { [FOLDER] = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active: every frame moves from its default spot to the game rectangle (left half)
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
local frames = {}
for name, y in pairs(CENTRED) do frames[name] = Centred(name, y) end
frames.GearQuestSimulateDialog = SimulateDialog()
frames.GearQuestObtainToast = Toast()
local tracker = Client.Frame("GearQuestTracker", UIParent)
tracker:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -40, -120)
Client.Load(PATH)
assert(Listed(), "the bridge must register when GearQuest Forever is loaded on Forever")
local addons = Client.addon.Bridges:Get(ID).addons
assert(type(addons) == "table" and #addons == 1 and addons[1] == FOLDER, "the bridge must cover the GearQuestForever folder")
Client.Tick()
for name, y in pairs(CENTRED) do
    Expect(frames[name], string.format("CENTER>CENTER -1280.0,%.1f", y), name .. " must move to the game monitor")
end
Expect(frames.GearQuestSimulateDialog, "CENTER>CENTER -1280.0,0.0", "the simulate dialog must move to the game monitor")
Expect(frames.GearQuestObtainToast, "BOTTOM>BOTTOM -1280.0,288.0", "the toast must move to the game monitor")
Expect(tracker, "TOPRIGHT>TOPRIGHT -2600.0,-120.0", "the tracker must move to the game monitor's top right")
Diag("GearQuestAnchors=6/6", "diagnostics must count six moved frames")
Diag("GearQuestTrackerFits=0", "without GearQuest's table there is no hook to count")

-- 7. The game on the right half: the moved frames follow
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(frames.GearQuestLogFrame, "CENTER>CENTER 1280.0,0.0", "the log window must follow the game to the right half")
Expect(frames.GearQuestObtainToast, "BOTTOM>BOTTOM 1280.0,288.0", "the toast must follow the game to the right half")
Expect(tracker, "TOPRIGHT>TOPRIGHT -40.0,-120.0", "on the right half the tracker is back at the screen's top right")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 6. A dragged frame is left alone; unspanned puts moved frames back
local log = frames.GearQuestLogFrame
log:ClearAllPoints()
log:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 250, 1000)
Client.Tick()
Expect(log, "TOPLEFT>BOTTOMLEFT 250.0,1000.0", "a dragged window must be left alone")
Client.spanned = false
Client.Tick()
Expect(frames.GearQuestCopyName, "CENTER>CENTER 0.0,48.0", "unspanned, the copy box must go back to its default")
Expect(frames.GearQuestObtainToast, "BOTTOM>BOTTOM 0.0,288.0", "unspanned, the toast must go back to its default")
Expect(tracker, "TOPRIGHT>TOPRIGHT -40.0,-120.0", "unspanned, the tracker must go back to its default")
Expect(log, "TOPLEFT>BOTTOMLEFT 250.0,1000.0", "unspanned, a dragged window must stay where the player put it")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 5. A frame created after the bridge loaded is picked up by the next tick
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
Client.Load(PATH)
local notice = Centred("GearQuestOrderNotice", 0)
Client.Tick()
Expect(notice, "CENTER>CENTER -1280.0,0.0", "a notice created later must be moved by the next tick")

-- 8. The tracker: RestorePosition is hooked once GearQuest's table exists, and the tracker is
-- fitted at once, so SetFrameSize re-anchors it from the game monitor's corner.
local Tracker = NewGearQuest(nil)
Client.Tick()
local made = Tracker:Create()
Expect(made, "TOPRIGHT>TOPRIGHT -2600.0,-120.0", "RestorePosition must leave the tracker on the game monitor")
Diag("GearQuestTrackerFits=1", "diagnostics must count the hooked fit")
made.left, made.top = 2320, 1320
Tracker:SetFrameSize()
Expect(made, "TOPLEFT>BOTTOMLEFT 2320.0,1320.0", "GearQuest's own re-anchor must follow from the fitted spot")
Client.Tick()
Expect(made, "TOPLEFT>BOTTOMLEFT 2320.0,1320.0", "a tick must not touch the re-anchored tracker")
local hookedRestore = Tracker.RestorePosition
Client.Tick("layout")
assert(Tracker.RestorePosition == hookedRestore, "a later refresh must not hook RestorePosition again")
Tracker:RestorePosition()
Diag("GearQuestTrackerFits=2", "each RestorePosition to the default must be fitted once")

-- 8. A tracker position GearQuest saved after a drag is left alone by the hook
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
Tracker = NewGearQuest({ point = "TOPLEFT", relPoint = "TOPLEFT", x = 600, y = -300 })
Client.Load(PATH)
made = Tracker:Create()
Expect(made, "TOPLEFT>TOPLEFT 600.0,-300.0", "a saved tracker position must be left alone")
Diag("GearQuestTrackerFits=0", "a saved position must not count as a fit")

-- 8. The toast follows UIParent's height, as Toast.lua does
Client.Reset({ loaded = { [FOLDER] = true }, height = 1200 })
Client.LoadOffhand()
local toast = Toast()
Client.Load(PATH)
Client.Tick()
Expect(toast, "BOTTOM>BOTTOM -1280.0,240.0", "the toast's default height must follow UIParent's height")

-- 7. The game on the right half from the start
Client.Reset({ loaded = { [FOLDER] = true }, rect = { 2560, 0, 5120, 1440 } })
Client.LoadOffhand()
local rightLog, rightDialog = Centred("GearQuestLogFrame", 0), SimulateDialog()
Client.Load(PATH)
Client.Tick()
Expect(rightLog, "CENTER>CENTER 1280.0,0.0", "right half: the log window must move to the game monitor")
Expect(rightDialog, "CENTER>CENTER 1280.0,0.0", "right half: the simulate dialog must move to the game monitor")

-- 9. Diagnostics and errors
Diag("GearQuestAnchors=2/6", "diagnostics must count two moved frames")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")
_G.GearQuest = nil

print("PASS: GearQuest Forever bridge")
