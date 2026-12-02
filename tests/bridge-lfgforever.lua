-- Bridges/LFGForever/Bridge.lua: inert loads, LFG Forever's browser moved from
-- UIParent's centre onto the game rectangle, a lazily built browser, a dragged
-- browser, unspanned and the game on the right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/LFGForever/Bridge.lua"
local ID = "LFGForever"
local FOLDER = "LFGForever"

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

-- UI.lua CreateUI: f:SetPoint("CENTER") when nothing is saved.
local function Browser()
    local f = Client.Frame("LFGForeverFrame", UIParent)
    f:SetSize(760, 520)
    f:SetPoint("CENTER")
    return f
end

-- Core.lua "/lfg reset"
local function Reset(f)
    f:ClearAllPoints()
    f:SetPoint("CENTER")
end

local function Active(options)
    Client.Reset(options or { loaded = { [FOLDER] = true } })
    Client.LoadOffhand()
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when LFG Forever is not loaded
Inert({}, "LFG Forever not loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { [FOLDER] = true }, toc = 120107 }, "retail client")

-- 4. Active, game on the left half: CENTER delta is -1280,0
Active()
local browser = Browser()
Client.Load(PATH)
assert(Listed(), "the bridge must register when LFG Forever is loaded on Forever")
Client.Tick()
Expect(browser, "CENTER>CENTER -1280.0,0.0", "the browser must move to the game's centre")
Client.Tick()
Expect(browser, "CENTER>CENTER -1280.0,0.0", "a later tick must keep the browser where it is")
assert(string.find(Client.Diagnostics(), "LFGForeverAnchors=1/1", 1, true), "one frame moved")

-- 5. The browser is built on first open, after the bridge loaded
Active()
Client.Load(PATH)
assert(string.find(Client.Diagnostics(), "LFGForeverAnchors=0/1", 1, true), "no browser yet")
browser = Browser()
Client.Tick()
Expect(browser, "CENTER>CENTER -1280.0,0.0", "a browser built later must be moved by the next tick")

-- 6. A dragged browser is left alone; "/lfg reset" puts it back to the default and it moves again;
-- unspanned puts it back at LFG Forever's default.
browser:ClearAllPoints()
browser:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 300, -200)   -- UI.lua OnDragStop saves GetPoint()
Client.Tick()
Expect(browser, "TOPLEFT>TOPLEFT 300.0,-200.0", "a dragged browser must be left alone")
browser:ClearAllPoints()
browser:SetPoint("CENTER", UIParent, "CENTER", 120, 40)
Client.Tick()
Expect(browser, "CENTER>CENTER 120.0,40.0", "a browser dragged to another centre offset must be left alone")
Reset(browser)
Client.Tick()
Expect(browser, "CENTER>CENTER -1280.0,0.0", "the browser must move again after /lfg reset")
Client.spanned = false
Client.Tick()
Expect(browser, "CENTER>CENTER 0.0,0.0", "unspanned must put the browser back at LFG Forever's default")
assert(string.find(Client.Diagnostics(), "LFGForeverAnchors=0/1", 1, true), "back at the default: nothing moved")

-- 7. The game on the right half: CENTER delta is +1280,0
Active({ loaded = { [FOLDER] = true }, rect = { 2560, 0, 5120, 1440 } })
browser = Browser()
Client.Load(PATH)
Client.Tick()
Expect(browser, "CENTER>CENTER 1280.0,0.0", "game on the right half: the browser must move right")

-- The browser is re-shown through its OnShow hook after LFG Forever re-anchored it.
browser:Hide()
Reset(browser)
browser:Show()
Expect(browser, "CENTER>CENTER 1280.0,0.0", "the OnShow hook must fit a browser re-anchored on open")

-- 8. There is no bridge-specific part beyond the fitter.

-- 9. Diagnostics and errors
assert(string.find(Client.Diagnostics(), "LFGForeverAnchors=1/1", 1, true), "diagnostics must show the token")
assert(next(Client.Errors()) == nil, "no bridge errors expected")

print("PASS: LFG Forever bridge")
