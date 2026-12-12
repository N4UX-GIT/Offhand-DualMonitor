-- Bridges/RareNet/Bridge.lua: inert loads, the banner, prompt, options, database and sightings
-- windows moved from their default spots onto the game rectangle, windows built after load,
-- "Reset positions", dragged, unspanned and right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/RareNet/Bridge.lua"
local ID = "RareNet"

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

local function Sightings()                           -- UI.lua build, at login
    local f = Client.Frame("RareNetFrame", UIParent)
    f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -220, -200)
    return f
end

local function Banner()                              -- Alert.lua buildBanner, then Hide
    local f = Client.Frame("RareNetBanner", UIParent, { shown = false })
    f:SetPoint("TOP", UIParent, "TOP", 0, -110)
    return f
end

local function Ask()                                 -- Scan.lua
    local f = Client.Frame("RareNetAskFrame", UIParent)
    f:SetPoint("TOP", UIParent, "TOP", 0, -160)
    return f
end

local function Options()                             -- Options.lua build, then Hide
    local f = Client.Frame("RareNetOptions", UIParent, { shown = false })
    f:SetPoint("CENTER")
    return f
end

local function Database()                            -- Database.lua build
    local f = Client.Frame("RareNetDatabase", UIParent)
    f:SetPoint("CENTER")
    return f
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when RareNet is not loaded
Inert(nil, "without RareNet")

-- 3. Inert on a non-Forever client
Inert({ loaded = { RareNet = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active, game on the left half: CENTER and TOP delta -1280,0, TOPRIGHT delta -2560,0
Client.Reset({ loaded = { RareNet = true } })
Client.LoadOffhand()
local list = Sightings()
Client.Load(PATH)
assert(Listed(), "the bridge must register when RareNet is loaded on Forever")
Client.Tick()
Expect(list, "TOPRIGHT>TOPRIGHT -2780.0,-200.0", "the sightings list must move to the game monitor")
Diag("RareNetAnchors=1/5", "diagnostics must count the moved sightings list")

-- 5. Windows built on first use after the bridge loaded are picked up by the next tick
local banner, ask, options, database = Banner(), Ask(), Options(), Database()
banner:Show()
options:Show()
Client.Tick()
Expect(banner, "TOP>TOP -1280.0,-110.0", "the alert banner must move to the game monitor")
Expect(ask, "TOP>TOP -1280.0,-160.0", "the nameplate prompt must move to the game monitor")
Expect(options, "CENTER>CENTER -1280.0,0.0", "the options window must move to the game monitor")
Expect(database, "CENTER>CENTER -1280.0,0.0", "the database window must move to the game monitor")
Diag("RareNetAnchors=5/5", "diagnostics must count five moved windows")

-- 6. The game on the right half: CENTER and TOP delta 1280,0; the TOPRIGHT corner is the screen's own
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(banner, "TOP>TOP 1280.0,-110.0", "the alert banner must follow the game to the right half")
Expect(ask, "TOP>TOP 1280.0,-160.0", "the nameplate prompt must follow the game to the right half")
Expect(options, "CENTER>CENTER 1280.0,0.0", "the options window must follow the game to the right half")
Expect(database, "CENTER>CENTER 1280.0,0.0", "the database window must follow the game to the right half")
Expect(list, "TOPRIGHT>TOPRIGHT -220.0,-200.0", "the sightings list must sit at the game's top right on the right half")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 7. "Reset positions" (ns.UI.ResetPosition and the options window's own reset) is fitted again
list:ClearAllPoints()
list:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -220, -200)
options:ClearAllPoints()
options:SetPoint("CENTER")
Client.Tick()
Expect(list, "TOPRIGHT>TOPRIGHT -2780.0,-200.0", "a reset sightings list must move to the game monitor again")
Expect(options, "CENTER>CENTER -1280.0,0.0", "a reset options window must move to the game monitor again")

-- 8. A dragged window is left alone; unspanned puts moved windows back
database:ClearAllPoints()
database:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 500, 1000)
Client.Tick()
Expect(database, "TOPLEFT>BOTTOMLEFT 500.0,1000.0", "a dragged database window must be left alone")
Client.spanned = false
Client.Tick()
Expect(banner, "TOP>TOP 0.0,-110.0", "unspanned, the alert banner must go back to its default")
Expect(ask, "TOP>TOP 0.0,-160.0", "unspanned, the nameplate prompt must go back to its default")
Expect(options, "CENTER>CENTER 0.0,0.0", "unspanned, the options window must go back to its default")
Expect(list, "TOPRIGHT>TOPRIGHT -220.0,-200.0", "unspanned, the sightings list must go back to its default")
Expect(database, "TOPLEFT>BOTTOMLEFT 500.0,1000.0", "unspanned, a dragged window must stay where the player put it")

-- 9. Diagnostics and errors
Diag("RareNetAnchors=0/5", "diagnostics must count no moved windows")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: RareNet bridge (inert loads, windows fit, late windows, reset positions, dragged, unspanned, right half)")
