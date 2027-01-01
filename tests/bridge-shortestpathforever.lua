-- Bridges/ShortestPathForever/Bridge.lua: inert loads, SPF's two windows moved
-- from UIParent's centre onto the game rectangle, and the destination pin's
-- ring offsets shifted to the game rectangle's centre through its SetPoint, and the unnamed alert
-- banner found from the FlashClientIcon hook and moved to the game rectangle's top.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/ShortestPathForever/Bridge.lua"
local ID = "ShortestPathForever"
local FOLDER = "ShortestPathForever"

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

-- UI/Farming.lua and UI/JourneyStops.lua: window:SetPoint("CENTER").
local function Window(name)
    local f = Client.Frame(name, UIParent)
    f:SetPoint("CENTER")
    return f
end

-- UI/DestinationPin.lua: created on first use, then SetPoint("CENTER", UIParent, "CENTER", x, y) per change.
local function Pin()
    return Client.Frame("ShortestPathForeverDestinationPin", UIParent)
end
local function Ring(pin, x, y)
    pin:SetPoint("CENTER", UIParent, "CENTER", x, y)
end

local function Loaded(extra)
    local options = extra or {}
    options.loaded = { [FOLDER] = true }
    return options
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when SPF is not loaded
Inert(nil, "without Shortest Path Forever")

-- 3. Inert on a non-Forever client
Inert(Loaded({ toc = 120107 }), "on a non-Forever client")

-- 4. Active (left half): both windows move to the middle of the game monitor
Client.Reset(Loaded())
Client.LoadOffhand()
local farming, stops = Window("ShortestPathForeverFarming"), Window("ShortestPathForeverJourneyStops")
local pin = Pin()
Ring(pin, 0, 180)
Client.Load(PATH)
assert(Listed(), "the bridge must register when SPF is loaded on Forever")
Client.Tick()
Expect(farming, "CENTER>CENTER -1280.0,0.0", "the farming window must move to the game monitor")
Expect(stops, "CENTER>CENTER -1280.0,0.0", "the journey stops window must move to the game monitor")
Diag("ShortestPathForeverAnchors=2/2", "diagnostics must count two moved windows")

-- 8. The destination pin: the spot set before the hook, then every new ring offset
Expect(pin, "CENTER>CENTER -1280.0,180.0", "the pin set before the hook must be shifted when the hook goes in")
Ring(pin, -150, 90)
Expect(pin, "CENTER>CENTER -1430.0,90.0", "a new ring offset must be shifted to the game monitor's centre")
Ring(pin, 120, -60)
Expect(pin, "CENTER>CENTER -1160.0,-60.0", "every ring offset must be shifted")
pin:ClearAllPoints()
pin:SetPoint("TOP", UIParent, "TOP", 0, -10)
Expect(pin, "TOP>TOP 0.0,-10.0", "an anchor of another form must be left alone")
pin:ClearAllPoints()
Ring(pin, 120, -60)
Client.Tick()
Client.Tick()
Expect(pin, "CENTER>CENTER -1160.0,-60.0", "ticks must not move the pin again")
Diag("ShortestPathForeverPin=4", "diagnostics must count four shifted pin spots")

-- 7. The game on the right half: the windows and the pin follow
Client.rect = { 2560, 0, 5120, 1440 }
Client.Geometry()
Expect(farming, "CENTER>CENTER 1280.0,0.0", "right half: the farming window must follow the game")
Expect(stops, "CENTER>CENTER 1280.0,0.0", "right half: the journey stops window must follow the game")
Expect(pin, "CENTER>CENTER 1400.0,-60.0", "right half: a geometry change must re-place the pin from SPF's offsets")
Client.rect = { 0, 0, 2560, 1440 }
Client.Geometry()

-- 6. A dragged window is left alone; unspanned puts moved windows and the pin back
stops:ClearAllPoints()
stops:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 300, 1100)
Client.Tick()
Expect(stops, "TOPLEFT>BOTTOMLEFT 300.0,1100.0", "a dragged window must be left alone")
Client.spanned = false
Client.Geometry()
Expect(farming, "CENTER>CENTER 0.0,0.0", "unspanned, the farming window must go back to its default")
Expect(stops, "TOPLEFT>BOTTOMLEFT 300.0,1100.0", "unspanned, a dragged window must stay where the player put it")
Expect(pin, "CENTER>CENTER 120.0,-60.0", "unspanned, the pin must go back to SPF's own offsets")
Ring(pin, 30, 40)
Expect(pin, "CENTER>CENTER 30.0,40.0", "unspanned, SPF's offsets must stand")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 5. Frames created after the bridge loaded are picked up by the next tick
Client.Reset(Loaded())
Client.LoadOffhand()
Client.Load(PATH)
Client.Tick()
local lateFarming, latePin = Window("ShortestPathForeverFarming"), Pin()
Ring(latePin, 0, 200)
Client.Tick()
Expect(lateFarming, "CENTER>CENTER -1280.0,0.0", "a window created later must be moved by the next tick")
Expect(latePin, "CENTER>CENTER -1280.0,200.0", "a pin created later must be hooked and shifted by the next tick")
Ring(latePin, 10, 20)
Expect(latePin, "CENTER>CENTER -1270.0,20.0", "the hook installed from a tick must shift new ring offsets")

-- 7. The game on the right half from the start, with a scaled pin
Client.Reset(Loaded({ rect = { 2560, 0, 5120, 1440 } }))
Client.LoadOffhand()
local rightFarming = Window("ShortestPathForeverFarming")
local rightStops = Window("ShortestPathForeverJourneyStops")
local rightPin = Client.Frame("ShortestPathForeverDestinationPin", UIParent, { scale = 0.5 })
Client.Load(PATH)
Client.Tick()
Ring(rightPin, 0, 100)
Expect(rightFarming, "CENTER>CENTER 1280.0,0.0", "right half: the farming window must move to the game monitor")
Expect(rightStops, "CENTER>CENTER 1280.0,0.0", "right half: the journey stops window must move to the game monitor")
Expect(rightPin, "CENTER>CENTER 2560.0,100.0", "right half: the pin's shift must be in its own units")

-- 9. Diagnostics and errors
Diag("ShortestPathForeverAnchors=2/2", "diagnostics must count two moved windows")
Diag("ShortestPathForeverPin=1", "diagnostics must count one shifted pin spot")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 10. The alert banner. UI/Alert.lua ShowBanner makes an unnamed MessageFrame on the first alert
-- (800x100, SetPoint("TOP", 0, -182)); Alert then calls the global FlashClientIcon().
Client.Reset(Loaded())
Client.LoadOffhand()
Client.addon.db = { enabled = true, seamRedirect = true }
FlashClientIcon = function() end
local decoy = Client.Frame(nil, UIParent, { kind = "MessageFrame" })   -- same spot, another size
decoy:SetSize(400, 60)
decoy:SetPoint("TOP", 0, -182)
Client.Load(PATH)
Client.Tick()
Diag("ShortestPathForeverBanner=0/1", "no banner before the first alert")
local banner
local function Alert()
    if not banner then
        banner = Client.Frame(nil, UIParent, { kind = "MessageFrame" })
        banner:SetSize(800, 100)
        banner:SetPoint("TOP", 0, -182)
    end
    FlashClientIcon()
end
Alert()
Expect(banner, "TOP>TOP -1280.0,-182.0", "the banner must move to the game monitor in the alert that made it")
Expect(decoy, "TOP>TOP 0.0,-182.0", "an unnamed frame of another size must be left alone")
Diag("ShortestPathForeverBanner=1/1", "diagnostics must count the moved banner")
Client.rect = { 2560, 0, 5120, 1440 }
Client.Geometry()
Expect(banner, "TOP>TOP 1280.0,-182.0", "right half: the banner must follow the game")
Client.addon.db.seamRedirect = false
Client.Tick()
Expect(banner, "TOP>TOP 0.0,-182.0", "with the popup redirect off, the banner must go back to SPF's spot")
Client.addon.db.seamRedirect = true
Client.Tick()
banner:ClearAllPoints()
banner:SetPoint("TOP", UIParent, "TOP", 300, -400)
Alert()
Client.Tick()
Expect(banner, "TOP>TOP 300.0,-400.0", "a banner placed elsewhere must be left alone")
FlashClientIcon = nil
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: Shortest Path Forever bridge")
