-- Bridges/KiwiFarm/Bridge.lua: inert loads, the stats window moved from its default spot onto
-- the game rectangle, refitted when RestorePosition re-anchors it, a saved spot and the Details
-- plugin window left alone, dragged, unspanned and right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/KiwiFarm/Bridge.lua"
local ID = "KiwiFarm"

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

-- KiwiFarm.lua: CreateFrame('Frame', "KiwiFarm", UIParent) at file load; RestorePosition puts
-- config.framePos.anchor on UIParent's CENTER at framePos.x, framePos.y (default TOPLEFT 0,0).
local framePos
local function RestorePosition(f)
    f:ClearAllPoints()
    f:SetPoint(framePos.anchor, UIParent, "CENTER", framePos.x, framePos.y)
end

local function Window(pos)
    framePos = pos or { anchor = "TOPLEFT", x = 0, y = 0 }
    local f = Client.Frame("KiwiFarm", UIParent)
    RestorePosition(f)
    return f
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Kiwi Farm is not loaded
Inert(nil, "without Kiwi Farm")

-- 3. Inert on a non-Forever client
Inert({ loaded = { KiwiFarm = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active, game on the left half: CENTER delta -1280,0
Client.Reset({ loaded = { KiwiFarm = true } })
Client.LoadOffhand()
local window = Window()
Client.Load(PATH)
assert(Listed(), "the bridge must register when Kiwi Farm is loaded on Forever")
Client.Tick()
Expect(window, "TOPLEFT>CENTER -1280.0,0.0", "the stats window must move to the game monitor")
Diag("KiwiFarmAnchors=1/1", "diagnostics must count the moved window")

-- 5. RestorePosition (/kfarm resetpos, login setup) puts it back on the default: refitted at once
RestorePosition(window)
Expect(window, "TOPLEFT>CENTER -1280.0,0.0", "the window must be refitted as soon as RestorePosition re-anchors it")

-- 6. The game on the right half: CENTER delta 1280,0
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(window, "TOPLEFT>CENTER 1280.0,0.0", "the window must follow the game to the right half")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 7. Unspanned puts the window back on its default
Client.spanned = false
Client.Tick()
Expect(window, "TOPLEFT>CENTER 0.0,0.0", "unspanned, the window must go back to its default")
Client.spanned = true
Client.Tick()
Expect(window, "TOPLEFT>CENTER -1280.0,0.0", "spanned again, the window must move to the game monitor")

-- 8. A drag: OnDragStop saves offsets from UIParent's centre, then RestorePosition; left alone
framePos.x, framePos.y = -1500, 300
RestorePosition(window)
Expect(window, "TOPLEFT>CENTER -1500.0,300.0", "a dragged window must be left alone")
Client.Tick()
Expect(window, "TOPLEFT>CENTER -1500.0,300.0", "a dragged window must not be pulled back by a tick")
Client.spanned = false
Client.Tick()
Expect(window, "TOPLEFT>CENTER -1500.0,300.0", "unspanned, a dragged window must stay where the player put it")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 9. Another anchor corner chosen in the menu (non-zero offsets saved) is left alone
Client.Reset({ loaded = { KiwiFarm = true } })
Client.LoadOffhand()
window = Window({ anchor = "BOTTOMRIGHT", x = 200, y = -150 })
Client.Load(PATH)
Client.Tick()
Expect(window, "BOTTOMRIGHT>CENTER 200.0,-150.0", "a window on another anchor corner must be left alone")
Diag("KiwiFarmAnchors=0/1", "diagnostics must count no moved window")

-- 10. As a Details plugin (SetupDetailsPlugin: SetParent(Plugin.Frame), SetAllPoints) it is left alone
Client.Reset({ loaded = { KiwiFarm = true } })
Client.LoadOffhand()
window = Window()
local plugin = Client.Frame("DetailsKiwiFarmPlugin", UIParent)
window:SetParent(plugin)
window:ClearAllPoints()
window:SetAllPoints()
Client.Load(PATH)
Client.Tick()
Expect(window, "TOPLEFT>TOPLEFT@DetailsKiwiFarmPlugin 0.0,0.0 | BOTTOMRIGHT>BOTTOMRIGHT@DetailsKiwiFarmPlugin 0.0,0.0",
    "the Details plugin window must be left alone")

-- 11. Diagnostics and errors
Diag("KiwiFarmAnchors=0/1", "diagnostics must count no moved window")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: KiwiFarm bridge (inert loads, window fit, refit, anchor corner, Details plugin, dragged, unspanned, right half)")
