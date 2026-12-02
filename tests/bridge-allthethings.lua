-- Bridges/AllTheThings/Bridge.lua: inert loads, ATT's list windows (static and
-- built later through OnWindowCreated), the settings window and the copy box
-- moved from their default spots onto the game rectangle, recorded settings kept
-- at ATT's default while the bridge holds a window, docked and dragged windows.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/AllTheThings/Bridge.lua"
local ID = "AllTheThings"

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

-- A stand-in for ATT's app table (_G.AllTheThings): Windows, AddEventHandler and the profile store.
local handlers, profile
local DefaultWindowSettings = { movable = true, x = 0, y = 0 }
local function NewApp()
    handlers, profile = {}, {}
    AllTheThings = {
        Windows = {},
        AddEventHandler = function(event, handler)
            handlers[event] = handlers[event] or {}
            table.insert(handlers[event], handler)
        end,
        Settings = { SetWindowSettingsToProfile = function(suffix, s) profile[suffix] = { s.point, s.x, s.y } end },
    }
end

-- BuildWindow + LoadSettingsForWindow + ApplyWindowSettings (src/UI/Window Definitions.lua).
local function Window(suffix, defaults, scale)
    local window = CreateFrame("Frame", "ATTWindow" .. suffix, UIParent)
    window:SetScale(scale or 1)
    window.Suffix = suffix
    window.Defaults = defaults
    if defaults then setmetatable(defaults, { __index = DefaultWindowSettings }) end
    window.Settings = setmetatable({}, { __index = defaults or DefaultWindowSettings })
    function window:RecordSettings()
        local s = self.Settings
        local point, relativeTo, relativePoint, x, y = self:GetPoint()
        if x then s.x, s.y, s.point, s.relativePoint = x, y, point, relativePoint end
        AllTheThings.Settings.SetWindowSettingsToProfile(self.Suffix, s)
        return s
    end
    local s = window.Settings
    if s.movable then
        window:ClearAllPoints()
        window:SetPoint(s.point or "CENTER", UIParent, s.relativePoint or "CENTER", s.x, s.y)
    end
    AllTheThings.Windows[suffix] = window
    for _, handler in ipairs(handlers.OnWindowCreated or {}) do handler(window, suffix) end
    return window
end

local function PrimeDefaults() return { x = 0, y = 20, point = "CENTER", relativePoint = "CENTER" } end
local function MiniDefaults() return { x = 0, y = 0, point = "BOTTOMRIGHT", relativePoint = "BOTTOMRIGHT" } end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when ATT is not loaded
Inert(nil, "without ALL THE THINGS")

-- 3. Inert on a non-Forever client
Inert({ loaded = { AllTheThings = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active (left half): windows built before the bridge loaded
Client.Reset({ loaded = { AllTheThings = true } })
Client.LoadOffhand()
NewApp()
local prime = Window("Prime", PrimeDefaults())
local mini = Window("MiniList", MiniDefaults(), 0.7)
local localList = Window("Local List", MiniDefaults())
local quests = Window("Quests", { Flat = false })
local auctions = Window("Auctions", { movable = false })
auctions:SetPoint("LEFT", UIParent, "CENTER", 0, 0)   -- stands in for the dock beside AuctionFrame
local settings = Client.Frame("ATTSettingsWindow", UIParent)
settings:SetPoint("CENTER")
Client.Load(PATH)
assert(Listed(), "the bridge must register when ATT is loaded on Forever")
Client.Tick()
Expect(prime, "CENTER>CENTER -1280.0,20.0", "the main list must move to the game monitor")
Expect(mini, "BOTTOMRIGHT>BOTTOMRIGHT -3657.1,0.0", "the mini list must move to the game monitor's corner, in its own units")
Expect(localList, "BOTTOMRIGHT>BOTTOMRIGHT -2560.0,0.0", "the local list must move to the game monitor's corner")
Expect(quests, "CENTER>CENTER -1280.0,0.0", "a window without its own spot must move from CENTER 0,0")
Expect(settings, "CENTER>CENTER -1280.0,0.0", "the settings window must move to the game monitor")
Expect(auctions, "LEFT>CENTER 0.0,0.0", "a docked window must be left alone")
Diag("AllTheThingsAnchors=5/6", "diagnostics must count five moved frames of six spots")

-- 8. A window built later (a popout) is adopted through OnWindowCreated
local popout = Window("a1b2c3", { visible = true })
Client.Tick()
Expect(popout, "CENTER>CENTER -1280.0,0.0", "a popout must move to the game monitor on the next tick")

-- 8. Recorded settings keep ATT's default while the bridge holds the window
local recordedPrime = prime:RecordSettings()
assert(recordedPrime.x == 0 and recordedPrime.y == 20, "a held window must record ATT's default offsets")
assert(profile.Prime[2] == 0 and profile.Prime[3] == 20, "the profile must get ATT's default offsets too")
mini:RecordSettings()
assert(mini.Settings.x == 0 and mini.Settings.point == "BOTTOMRIGHT", "the mini list must record its default")
Expect(prime, "CENTER>CENTER -1280.0,20.0", "recording must not move the window")
Diag("AllTheThingsSaves=2", "diagnostics must count two kept records")

-- 5. A copy box created after the bridge loaded is picked up by the next tick
local edit = Client.Frame("ATTEditBox", UIParent)
edit:SetPoint("CENTER")
Client.Tick()
Expect(edit, "CENTER>CENTER -1280.0,0.0", "a copy box created later must be moved by the next tick")

-- 7. The game on the right half: moved windows follow
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(prime, "CENTER>CENTER 1280.0,20.0", "right half: the main list must follow the game")
Expect(mini, "BOTTOMRIGHT>BOTTOMRIGHT 0.0,0.0", "right half: the mini list's own corner is the game monitor's")
Expect(popout, "CENTER>CENTER 1280.0,0.0", "right half: the popout must follow the game")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 6. A dragged window is left alone and records its own spot; unspanned puts moved windows back
quests:ClearAllPoints()
quests:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 500, 900)
Client.Tick()
Expect(quests, "TOPLEFT>BOTTOMLEFT 500.0,900.0", "a dragged window must be left alone")
quests:RecordSettings()
assert(quests.Settings.point == "TOPLEFT" and quests.Settings.x == 500, "a dragged window's record must be ATT's own")
Client.spanned = false
Client.Tick()
Expect(prime, "CENTER>CENTER 0.0,20.0", "unspanned, the main list must go back to its default")
Expect(mini, "BOTTOMRIGHT>BOTTOMRIGHT 0.0,0.0", "unspanned, the mini list must go back to its default")
Expect(quests, "TOPLEFT>BOTTOMLEFT 500.0,900.0", "unspanned, a dragged window must stay where the player put it")
prime:RecordSettings()
Diag("AllTheThingsSaves=2", "unspanned, a window at its default must record without the bridge")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 8. ATT loaded after the first refresh: the next tick listens and sweeps
Client.Reset({ loaded = { AllTheThings = true }, rect = { 2560, 0, 5120, 1440 } })
Client.LoadOffhand()
AllTheThings = nil
Client.Load(PATH)
Client.Tick()
NewApp()
local early = Window("Achievements", {})
Client.Tick()
local later = Window("Toys", { Flat = false })
local rightPrime = Window("Prime", PrimeDefaults())
Client.Tick()

-- 7. The game on the right half from the start
Expect(early, "CENTER>CENTER 1280.0,0.0", "right half: a window built before ATT was seen must move")
Expect(later, "CENTER>CENTER 1280.0,0.0", "right half: a window built later must move")
Expect(rightPrime, "CENTER>CENTER 1280.0,20.0", "right half: the main list must move")
assert(#(handlers.OnWindowCreated or {}) == 1, "the bridge must listen to OnWindowCreated once")

-- 9. Diagnostics and errors
Diag("AllTheThingsAnchors=3/7", "diagnostics must count three moved windows of seven spots")
Diag("AllTheThingsSaves=0", "diagnostics must count no kept record")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: AllTheThings bridge")
