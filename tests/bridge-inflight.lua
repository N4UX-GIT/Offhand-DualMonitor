-- Bridges/InFlight/Bridge.lua: inert loads, the timer bar moved from its default spot (and from
-- the pre-v2 default) onto the game rectangle, refitted when ApplyBarPosition re-anchors it,
-- a Shift-dragged or Edit Mode bar left alone, unspanned and right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/InFlight/Bridge.lua"
local ID = "InFlight"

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

-- InFlight.lua CreateBar / ApplyBarPosition: the profile's p on UIParent's rp at x, y
-- (Defaults.lua: TOP, TOP, 0, -36; replacedDefaults[1]: BOTTOM, TOP, 0, -170).
local look
local function ApplyBarPosition(f)
    f:ClearAllPoints()
    f:SetPoint(look.p, UIParent, look.rp, look.x, look.y)
end

local function Bar(profile)
    look = profile or { p = "TOP", rp = "TOP", x = 0, y = -36 }
    local f = Client.Frame("InFlightBar", UIParent, { kind = "StatusBar", shown = false })
    f:SetPoint(look.p, UIParent, look.rp, look.x, look.y)
    return f
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when InFlight is not loaded
Inert(nil, "without InFlight")

-- 3. Inert on a non-Forever client
Inert({ loaded = { InFlight = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active, game on the left half; the bar, created on the first flight, is picked up by the next tick
Client.Reset({ loaded = { InFlight = true } })
Client.LoadOffhand()
Client.Load(PATH)
assert(Listed(), "the bridge must register when InFlight is loaded on Forever")
Client.Tick()
Diag("InFlightAnchors=0/1", "diagnostics must count no moved bar before the first flight")
local bar = Bar()
bar:Show()
Client.Tick()
Expect(bar, "TOP>TOP -1280.0,-36.0", "the bar must move to the game monitor")
Diag("InFlightAnchors=1/1", "diagnostics must count the moved bar")

-- 5. ApplyBarPosition (profile change, Edit Mode) puts it back on the default: refitted at once
ApplyBarPosition(bar)
Expect(bar, "TOP>TOP -1280.0,-36.0", "the bar must be refitted as soon as ApplyBarPosition re-anchors it")

-- 6. The game on the right half: TOP delta 1280,0
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(bar, "TOP>TOP 1280.0,-36.0", "the bar must follow the game to the right half")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 7. A profile switch to a pre-v2 profile (BOTTOM on TOP 0,-170): refitted at once from that default
look = { p = "BOTTOM", rp = "TOP", x = 0, y = -170 }
ApplyBarPosition(bar)
Expect(bar, "BOTTOM>TOP -1280.0,-170.0", "a bar at the pre-v2 default must move to the game monitor")
Client.spanned = false
Client.Tick()
Expect(bar, "BOTTOM>TOP 0.0,-170.0", "unspanned, the bar must go back to the pre-v2 default")
Client.spanned = true
Client.Tick()
Expect(bar, "BOTTOM>TOP -1280.0,-170.0", "spanned again, the pre-v2 bar must move to the game monitor")

-- 8. A Shift-dragged bar (OnDragStop saves GetPoint, rounded) is left alone, also unspanned
look = { p = "TOPLEFT", rp = "BOTTOMLEFT", x = 400, y = 900 }
ApplyBarPosition(bar)
Expect(bar, "TOPLEFT>BOTTOMLEFT 400.0,900.0", "a dragged bar must be left alone")
Client.Tick()
Expect(bar, "TOPLEFT>BOTTOMLEFT 400.0,900.0", "a dragged bar must not be pulled back by a tick")
Client.spanned = false
Client.Tick()
Expect(bar, "TOPLEFT>BOTTOMLEFT 400.0,900.0", "unspanned, a dragged bar must stay where the player put it")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 9. A bar placed in Edit Mode on its default point pair at other offsets is left alone
Client.Reset({ loaded = { InFlight = true } })
Client.LoadOffhand()
bar = Bar({ p = "TOP", rp = "TOP", x = 0, y = -220 })
Client.Load(PATH)
bar:Show()
Client.Tick()
Expect(bar, "TOP>TOP 0.0,-220.0", "a bar at other offsets must be left alone")

-- 10. Diagnostics and errors
Diag("InFlightAnchors=0/1", "diagnostics must count no moved bar")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: InFlight bridge (inert loads, bar fit, pre-v2 default, refit, dragged, unspanned, right half)")
