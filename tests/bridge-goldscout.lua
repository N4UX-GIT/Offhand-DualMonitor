-- Bridges/GoldScout/Bridge.lua: inert loads, the hunt panel moved from its default spot onto
-- the game rectangle, a saved panel left alone, the CENTER windows left to core, dragged,
-- unspanned and right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/GoldScout/Bridge.lua"
local ID = "GoldScout"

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

-- Hunt.lua CreatePanel: the saved huntPanelPos point pair, else TOP on UIParent's TOP 0,-150.
local function Panel(saved)
    local f = Client.Frame("GoldScoutHuntPanel", UIParent, { shown = false })
    if saved then
        f:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
    else
        f:SetPoint("TOP", UIParent, "TOP", 0, -150)
    end
    return f
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when GoldScout is not loaded
Inert(nil, "without GoldScout")

-- 3. Inert on a non-Forever client
Inert({ loaded = { GoldScout = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active, game on the left half: TOP delta -1280,0
Client.Reset({ loaded = { GoldScout = true } })
Client.LoadOffhand()
local main = Client.Frame("GoldScoutFrame", UIParent, { shown = false })   -- UI.lua UI:Create
main:SetPoint("CENTER")
Client.Load(PATH)
assert(Listed(), "the bridge must register when GoldScout is loaded on Forever")
Client.Tick()
Diag("GoldScoutAnchors=0/1", "diagnostics must count no moved panel before the first hunt")

-- 5. The hunt panel, created on the first hunt after the bridge loaded, is picked up by the next tick
local panel = Panel()
panel:Show()
Client.Tick()
Expect(panel, "TOP>TOP -1280.0,-150.0", "the hunt panel must move to the game monitor")
Expect(main, "CENTER>CENTER 0.0,0.0", "the main window is core's and must not be touched by the bridge")
Diag("GoldScoutAnchors=1/1", "diagnostics must count the moved panel")

-- 6. The game on the right half: TOP delta 1280,0
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(panel, "TOP>TOP 1280.0,-150.0", "the hunt panel must follow the game to the right half")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()
Expect(panel, "TOP>TOP -1280.0,-150.0", "the hunt panel must follow the game back to the left half")

-- 7. Unspanned puts the panel back on its default
Client.spanned = false
Client.Tick()
Expect(panel, "TOP>TOP 0.0,-150.0", "unspanned, the hunt panel must go back to its default")
Client.spanned = true
Client.Tick()
Expect(panel, "TOP>TOP -1280.0,-150.0", "spanned again, the hunt panel must move to the game monitor")

-- 8. A dragged panel (OnDragStop keeps GetPoint's pair) is left alone, also unspanned
panel:ClearAllPoints()
panel:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 400, 900)
Client.Tick()
Expect(panel, "TOPLEFT>BOTTOMLEFT 400.0,900.0", "a dragged hunt panel must be left alone")
Client.spanned = false
Client.Tick()
Expect(panel, "TOPLEFT>BOTTOMLEFT 400.0,900.0", "unspanned, a dragged hunt panel must stay where the player put it")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 9. A panel restored from huntPanelPos (a drag the player saved) is not touched
Client.Reset({ loaded = { GoldScout = true } })
Client.LoadOffhand()
panel = Panel({ "TOP", "TOP", 300, -400 })
Client.Load(PATH)
Client.Tick()
Expect(panel, "TOP>TOP 300.0,-400.0", "a saved hunt panel spot must be left alone")

-- 10. Diagnostics and errors
Diag("GoldScoutAnchors=0/1", "diagnostics must count no moved panel")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: GoldScout bridge (inert loads, hunt panel fit, saved spot, dragged, unspanned, right half)")
