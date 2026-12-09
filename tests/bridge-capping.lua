-- Bridges/Capping/Bridge.lua: inert loads, the bar anchor moved from its default spot onto the
-- game rectangle, refitted when RefixPosition re-anchors it, a dragged (saved) position and a
-- frame anchored to another frame left alone, a frame created after load, unspanned and right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/Capping/Bridge.lua"
local ID = "Capping"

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

-- Core.lua RefixPosition: ClearAllPoints, then SetPoint(pos[1], pos[5], pos[2], pos[3], pos[4])
-- with db.profile.position, by default { "CENTER", "CENTER", 0, 0, "UIParent" }.
local position = { "CENTER", "CENTER", 0, 0, "UIParent" }
local function Refix(f)
    f:ClearAllPoints()
    f:SetPoint(position[1], position[5], position[2], position[3], position[4])
end

local function Bars()                                -- Core.lua: CreateFrame("Frame", "CappingFrame", UIParent)
    local f = Client.Frame("CappingFrame", UIParent)
    Refix(f)
    return f
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Capping is not loaded
Inert(nil, "without Capping")

-- 3. Inert on a non-Forever client
Inert({ loaded = { Capping = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active, game on the left half: CENTER delta -1280,0
Client.Reset({ loaded = { Capping = true } })
Client.LoadOffhand()
local bars = Bars()
Client.Load(PATH)
assert(Listed(), "the bridge must register when Capping is loaded on Forever")
local folders = Client.addon.Bridges:ListForAddon("Capping_Options")
assert(type(folders) == "table" and type(folders[1]) == "table" and folders[1].id == ID,
    "the bridge must cover the Capping_Options folder")
Client.Tick()
Expect(bars, "CENTER>CENTER -1280.0,0.0", "the bar anchor must move to the game monitor")
Diag("CappingAnchors=1/1", "diagnostics must count the moved bar anchor")

-- 5. RefixPosition (profile update, options change) puts it back on the default: refitted at once
Refix(bars)
Expect(bars, "CENTER>CENTER -1280.0,0.0", "the bar anchor must be refitted as soon as RefixPosition runs")

-- 6. The game on the right half: CENTER delta 1280,0
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(bars, "CENTER>CENTER 1280.0,0.0", "the bar anchor must follow the game to the right half")
Refix(bars)
Expect(bars, "CENTER>CENTER 1280.0,0.0", "the bar anchor must be refitted on the right half too")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 7. Unspanned puts it back
Client.spanned = false
Client.Tick()
Expect(bars, "CENTER>CENTER 0.0,0.0", "unspanned, the bar anchor must go back to its default")
Client.spanned = true
Client.Tick()
Expect(bars, "CENTER>CENTER -1280.0,0.0", "spanned again, the bar anchor must move back to the game monitor")

-- 8. A dragged header saves its spot (Core.lua OnDragStop); RefixPosition restores it: left alone
position = { "CENTER", "CENTER", 350, -200, "UIParent" }
Refix(bars)
Client.Tick()
Expect(bars, "CENTER>CENTER 350.0,-200.0", "a dragged bar anchor must be left alone")
Diag("CappingAnchors=0/1", "diagnostics must not count a dragged bar anchor")

-- 9. Anchored to another frame by name (position[5]): left alone
Client.Frame("SomeAnchorFrame", UIParent)
position = { "CENTER", "CENTER", 0, 0, "SomeAnchorFrame" }
Refix(bars)
Client.Tick()
Expect(bars, "CENTER>CENTER@SomeAnchorFrame 0.0,0.0", "a bar anchor on another frame must be left alone")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 10. A frame that exists only after the bridge loaded is picked up by the next tick
Client.Reset({ loaded = { Capping = true } })
Client.LoadOffhand()
Client.Load(PATH)
Client.Tick()
position = { "CENTER", "CENTER", 0, 0, "UIParent" }
bars = Bars()
Client.Tick()
Expect(bars, "CENTER>CENTER -1280.0,0.0", "a bar anchor created after load must move on the next tick")
Refix(bars)
Expect(bars, "CENTER>CENTER -1280.0,0.0", "a bar anchor created after load must be refitted at once")

-- 11. Diagnostics and errors
Diag("CappingAnchors=1/1", "diagnostics must count the moved bar anchor")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: Capping bridge (inert loads, bar anchor fit, refit, dragged, other frame, late frame, unspanned, right half)")
