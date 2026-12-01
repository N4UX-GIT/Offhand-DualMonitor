-- Bridges/Prat/Bridge.lua: inert loads, Prat's popup message and copy chat
-- window moved from the screen's centre onto the game rectangle, a lazily built
-- copy window, a dragged window, unspanned and the game on the right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/Prat/Bridge.lua"
local ID = "Prat"
local FOLDER = "Prat-3.0"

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

-- frames/popup.xml: hidden, no parent, <Anchor point="CENTER"><Offset><AbsDimension y="84"/>
local function Popup()
    local f = Client.Frame("Prat_PopupFrame", nil, { shown = false })
    f:SetPoint("CENTER", 0, 84)
    return f
end

-- modules/CopyChat.lua: CreateFrame("Frame", "PratCCFrame", UIParent, "DialogBoxFrame,BackdropTemplate");
-- the DialogBoxFrame template carries <Anchor point="CENTER"/>.
local function Copy()
    local f = Client.Frame("PratCCFrame", UIParent, { shown = false })
    f:SetSize(500, 400)
    f:SetPoint("CENTER")
    return f
end

local function Active(options)
    Client.Reset(options or { loaded = { [FOLDER] = true } })
    Client.LoadOffhand()
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Prat is not loaded
Inert({}, "Prat not loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { [FOLDER] = true }, toc = 120107 }, "retail client")

-- 4. Active, game on the left half: CENTER delta is -1280,0
Active()
local popup, copy = Popup(), Copy()
Client.Load(PATH)
assert(Listed(), "the bridge must register when Prat is loaded on Forever")
local addons = Client.addon.Bridges:Get(ID).addons
assert(type(addons) == "table" and #addons == 1 and addons[1] == "Prat-3.0", "the bridge must cover the Prat-3.0 folder")
Client.Tick()
Expect(popup, "CENTER>CENTER -1280.0,84.0", "the popup must move to the game's centre")
Expect(copy, "CENTER>CENTER -1280.0,0.0", "the copy window must move to the game's centre")
Client.Tick()
Expect(popup, "CENTER>CENTER -1280.0,84.0", "a later tick must keep the popup where it is")
assert(string.find(Client.Diagnostics(), "PratAnchors=2/2", 1, true), "two frames moved")

-- 5. The copy window is built on first use, after the bridge loaded
Active()
popup = Popup()
Client.Load(PATH)
Client.Tick()
assert(string.find(Client.Diagnostics(), "PratAnchors=1/2", 1, true), "only the popup so far")
copy = Copy()
Client.Tick()
Expect(copy, "CENTER>CENTER -1280.0,0.0", "a copy window built later must be moved by the next tick")

-- 6. A dragged copy window is left alone; unspanned puts moved frames back at Prat's defaults.
copy:ClearAllPoints()
copy:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 600, 1000)   -- after StartMoving/StopMovingOrSizing
Client.Tick()
Expect(copy, "TOPLEFT>BOTTOMLEFT 600.0,1000.0", "a dragged copy window must be left alone")
Client.spanned = false
Client.Tick()
Expect(popup, "CENTER>CENTER 0.0,84.0", "unspanned must put the popup back at Prat's default")
Expect(copy, "TOPLEFT>BOTTOMLEFT 600.0,1000.0", "unspanned must not touch a dragged copy window")
assert(string.find(Client.Diagnostics(), "PratAnchors=0/2", 1, true), "nothing moved when unspanned")

-- 7. The game on the right half: CENTER delta is +1280,0
Active({ loaded = { [FOLDER] = true }, rect = { 2560, 0, 5120, 1440 } })
popup, copy = Popup(), Copy()
Client.Load(PATH)
Client.Tick()
Expect(popup, "CENTER>CENTER 1280.0,84.0", "game on the right half: the popup must move right")
Expect(copy, "CENTER>CENTER 1280.0,0.0", "game on the right half: the copy window must move right")

-- 8. The parentless popup keeps its own scale: with UIParent at 0.8 the shift is 1280 * 0.8.
Active()
Client.uiScale = 0.8
popup = Popup()
Client.Load(PATH)
Client.Tick()
Expect(popup, "CENTER>CENTER -1024.0,84.0", "the parentless popup's offset must be in its own units")
Client.uiScale = 1

-- 9. Diagnostics and errors
assert(string.find(Client.Diagnostics(), "PratAnchors=", 1, true), "diagnostics must show the token")
assert(next(Client.Errors()) == nil, "no bridge errors expected")

print("PASS: Prat bridge")
