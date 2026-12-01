-- Bridges/WIM/Bridge.lua: inert loads, WIM's history viewer and filter editor
-- moved from UIParent's centre onto the game rectangle, windows built later,
-- dragged windows, unspanned, the game on the right half, and the expose
-- border anchored to the game rectangle (and left alone once re-anchored).
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/WIM/Bridge.lua"
local ID = "WIM"
local FOLDER = "WIM"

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

local function Diag(token, message)
    local text = Client.Diagnostics() or ""
    assert(string.find(text, token, 1, true), string.format("%s: expected %s in %s", message, token, text))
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

-- Modules/History.lua and Modules/Filters.lua: win:SetPoint("CENTER"); the stock spot stays
-- while historyLoc / filterLoc are unset (Sources/EditMode.lua applyPlacement).
local function Window(name)
    local f = Client.Frame(name, UIParent, { shown = false })
    f:SetSize(700, 505)
    f:SetPoint("CENTER")
    return f
end

-- Modules/Expose.lua: CreateFrame("Frame", "WIM_UIParent_Expose", UIParent); SetAllPoints()
local function Expose()
    local f = Client.Frame("WIM_UIParent_Expose", UIParent)
    f:SetAllPoints()
    return f
end

local OWN = "TOPLEFT>TOPLEFT 0.0,0.0 | BOTTOMRIGHT>BOTTOMRIGHT 0.0,0.0"
local LEFT_GAME = "BOTTOMLEFT>BOTTOMLEFT 0.0,0.0 | TOPRIGHT>BOTTOMLEFT 2560.0,1440.0"
local RIGHT_GAME = "BOTTOMLEFT>BOTTOMLEFT 2560.0,0.0 | TOPRIGHT>BOTTOMLEFT 5120.0,1440.0"

local function Active(options)
    Client.Reset(options or { loaded = { [FOLDER] = true } })
    Client.LoadOffhand()
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when WIM is not loaded
Inert({}, "WIM not loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { [FOLDER] = true }, toc = 120107 }, "retail client")

-- 4. Active, game on the left half: CENTER delta is -1280,0
Active()
local history, filters, expose = Window("WIM3_HistoryFrame"), Window("WIM3_FilterFrame"), Expose()
Client.Load(PATH)
assert(Listed(), "the bridge must register when WIM is loaded on Forever")
Client.Tick()
Expect(history, "CENTER>CENTER -1280.0,0.0", "the history viewer must move to the game's centre")
Expect(filters, "CENTER>CENTER -1280.0,0.0", "the filter editor must move to the game's centre")
Expect(expose, LEFT_GAME, "the expose border must fill the game rectangle")
Client.Tick()
Expect(expose, LEFT_GAME, "a later tick must keep the expose border")
Diag("WIMAnchors=2/2", "two windows moved")
Diag("WIMExpose=game/1", "the expose border was written once")

-- 5. Windows built on first open, after the bridge loaded
Active()
Client.Load(PATH)
Diag("WIMAnchors=0/2", "no windows yet")
Diag("WIMExpose=-/0", "no expose border yet")
history = Window("WIM3_HistoryFrame")
expose = Expose()
Client.Tick()
Expect(history, "CENTER>CENTER -1280.0,0.0", "a history viewer built later must be moved by the next tick")
Expect(expose, LEFT_GAME, "an expose border made later must be anchored by the next tick")

-- 6. A dragged window is left alone (Sources/EditMode.lua savePosition / applyPlacement restore it
-- as TOPLEFT -> UIParent BOTTOMLEFT); unspanned puts moved frames back.
filters = Window("WIM3_FilterFrame")
Client.Tick()
filters:ClearAllPoints()
filters:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 400, 900)
Client.Tick()
Expect(filters, "TOPLEFT>BOTTOMLEFT 400.0,900.0", "a dragged filter editor must be left alone")
Client.spanned = false
Client.Tick()
Expect(history, "CENTER>CENTER 0.0,0.0", "unspanned must put the history viewer back at WIM's default")
Expect(filters, "TOPLEFT>BOTTOMLEFT 400.0,900.0", "unspanned must not touch a dragged window")
Expect(expose, OWN, "unspanned must give the expose border WIM's own SetAllPoints back")
Diag("WIMExpose=screen/2", "the expose border is back on the screen")
Client.Tick()
Diag("WIMExpose=screen/2", "an unspanned tick must not rewrite the border")
Client.spanned = true
Client.Tick()
Expect(expose, LEFT_GAME, "spanned again: the expose border follows the game rectangle")

-- 7. The game on the right half: CENTER delta is +1280,0
Active({ loaded = { [FOLDER] = true }, rect = { 2560, 0, 5120, 1440 } })
history, filters, expose = Window("WIM3_HistoryFrame"), Window("WIM3_FilterFrame"), Expose()
Client.Load(PATH)
Client.Tick()
Expect(history, "CENTER>CENTER 1280.0,0.0", "game on the right half: the history viewer must move right")
Expect(filters, "CENTER>CENTER 1280.0,0.0", "game on the right half: the filter editor must move right")
Expect(expose, RIGHT_GAME, "game on the right half: the expose border must fill the right half")

-- The game rectangle moves: the border follows it.
Client.rect = { 0, 0, 2560, 1440 }
Client.Geometry()
Expect(expose, LEFT_GAME, "a geometry change must move the expose border with the game rectangle")

-- 8. An expose border re-anchored by someone else is left alone, spanned or not.
expose:ClearAllPoints()
expose:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
Client.Tick()
Expect(expose, "CENTER>CENTER 0.0,0.0", "a re-anchored expose border must be left alone")
Diag("WIMExpose=other/", "the re-anchored border shows as other")
Client.spanned = false
Client.Tick()
Expect(expose, "CENTER>CENTER 0.0,0.0", "unspanned must not touch a re-anchored expose border")
Client.spanned = true

-- 9. Diagnostics and errors
Diag("WIMAnchors=", "diagnostics must show the anchors token")
assert(next(Client.Errors()) == nil, "no bridge errors expected")

print("PASS: WIM bridge")
