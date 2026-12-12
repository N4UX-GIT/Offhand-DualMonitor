-- Bridges/ForeverThreat/Bridge.lua: inert loads, the threat meter and the error dump window
-- moved from their default spots onto the game rectangle, the addon's own re-anchor at
-- ADDON_LOADED, a saved (dragged) meter, a dragged window, unspanned and right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/ForeverThreat/Bridge.lua"
local ID = "ForeverThreat"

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

-- Core.lua frame construction: CENTER 250,-50, hidden out of combat.
local function Meter()
    local f = Client.Frame("ForeverThreatFrame", UIParent, { shown = false })
    f:SetPoint("CENTER", UIParent, "CENTER", 250, -50)
    return f
end

-- Core.lua ADDON_LOADED: ClearAllPoints and SetPoint from ForeverThreatDB.
local function Restore(f, db)
    f:ClearAllPoints()
    f:SetPoint(db.point or "CENTER", UIParent, db.relativePoint or "CENTER", db.x, db.y)
end

local function ErrorWindow()                         -- Core.lua error dump window
    local f = Client.Frame("ForeverThreatErrorFrame", UIParent, { shown = false })
    f:SetPoint("CENTER")
    return f
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when ForeverThreat is not loaded
Inert(nil, "without ForeverThreat")

-- 3. Inert on a non-Forever client
Inert({ loaded = { ForeverThreat = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active, game on the left half: CENTER delta -1280,0
Client.Reset({ loaded = { ForeverThreat = true } })
Client.LoadOffhand()
local meter = Meter()
Client.Load(PATH)
assert(Listed(), "the bridge must register when ForeverThreat is loaded on Forever")
Client.Tick()
Expect(meter, "CENTER>CENTER -1030.0,-50.0", "the meter must move to the game monitor")
Diag("ForeverThreatAnchors=1/2", "diagnostics must count one moved window")

-- 5. ADDON_LOADED re-anchors the meter at the first-run seed (the default): the next tick fits it again
Restore(meter, { point = "CENTER", relativePoint = "CENTER", x = 250, y = -50 })
Expect(meter, "CENTER>CENTER 250.0,-50.0", "the addon's own restore puts the meter at its default")
Client.Tick()
Expect(meter, "CENTER>CENTER -1030.0,-50.0", "the restored meter must move to the game monitor again")

-- 6. The error window, created after the bridge loaded, is picked up by the next tick
local errors = ErrorWindow()
Client.Tick()
Expect(errors, "CENTER>CENTER -1280.0,0.0", "the error window created later must move to the game monitor")
errors:Show()
Expect(errors, "CENTER>CENTER -1280.0,0.0", "the error window must stay on the game monitor as it shows")

-- 7. The game on the right half: CENTER delta 1280,0
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(meter, "CENTER>CENTER 1530.0,-50.0", "the meter must follow the game to the right half")
Expect(errors, "CENTER>CENTER 1280.0,0.0", "the error window must follow the game to the right half")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 8. A dragged window is left alone; unspanned puts moved windows back
errors:ClearAllPoints()
errors:SetPoint("CENTER", UIParent, "CENTER", 400, 80)
Client.Tick()
Expect(errors, "CENTER>CENTER 400.0,80.0", "a dragged error window must be left alone")
Client.spanned = false
Client.Tick()
Expect(meter, "CENTER>CENTER 250.0,-50.0", "unspanned, the meter must go back to its default")
Expect(errors, "CENTER>CENTER 400.0,80.0", "unspanned, a dragged error window must stay where the player put it")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 9. A meter restored from ForeverThreatDB after a drag (OnDragStop's GetPoint) is not touched
Client.Reset({ loaded = { ForeverThreat = true } })
Client.LoadOffhand()
meter = Meter()
Restore(meter, { point = "TOPLEFT", relativePoint = "BOTTOMLEFT", x = 300, y = 900 })
Client.Load(PATH)
Client.Tick()
Expect(meter, "TOPLEFT>BOTTOMLEFT 300.0,900.0", "a saved meter spot must be left alone")
Restore(meter, { point = "CENTER", relativePoint = "CENTER", x = 600, y = -50 })
Client.Tick()
Expect(meter, "CENTER>CENTER 600.0,-50.0", "a saved CENTER spot other than the default must be left alone")

-- 10. Diagnostics and errors
Diag("ForeverThreatAnchors=0/2", "diagnostics must count no moved windows")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- Loyftwa 1.17.2 has a different default and named warning frames. A player who
-- stored the other fork's default coordinates in this version must keep them.
Client.Reset({ loaded = { ForeverThreat = true } })
Client.LoadOffhand()
ForeverThreat = { defaults = { point = "CENTER", x = 0, y = 0 } }
local db = { point = "CENTER", x = 250, y = -50 }
ForeverThreat.db = db
meter = Meter()
Restore(meter, db)
local warning = Client.Frame("ForeverThreatWarningFrame", UIParent)
warning:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
local fun = Client.Frame("ForeverThreatFunFrame", UIParent)
fun:SetPoint("CENTER", UIParent, "CENTER", 0, 62)
local unrelated = ErrorWindow()
Client.Load(PATH)
Client.Tick()
Expect(meter, "CENTER>CENTER 250.0,-50.0", "the other port's coordinates are a custom position here")
Expect(warning, "CENTER>CENTER -1280.0,120.0", "the warning follows Mainhand")
Expect(fun, "CENTER>CENTER -1280.0,62.0", "the fun message follows Mainhand")
Expect(unrelated, "CENTER>CENTER 0.0,0.0", "the installed release owns no error window of this name")
db.x, db.y = 0, 0
Restore(meter, db)
Client.Tick()
Expect(meter, "CENTER>CENTER -1280.0,0.0", "the installed version's default is centered")
assert(db.x == 0 and db.y == 0, "visual placement must preserve the saved default")
Diag("ForeverThreatAnchors=3/3", "diagnostics list the installed release's windows")
Client.spanned = false
Client.Tick()
Expect(meter, "CENTER>CENTER 0.0,0.0", "the original center returns when unspanned")
assert(next(Client.Errors()) == nil, "the installed version must raise no error")
Client.Reset({ loaded = { ForeverThreat = true } })
Client.LoadOffhand()
ForeverThreat = { defaults = { point = "CENTER", x = 100, y = 75 } }
meter = Meter()
Client.Load(PATH)
Client.Tick()
Expect(meter, "CENTER>CENTER 250.0,-50.0", "a package publishing other defaults owns its own placement")
assert(not Listed(), "the bridge must defer on unknown published defaults")
ForeverThreat = nil

print("PASS: ForeverThreat bridge (inert loads, windows fit, addon re-anchor, dragged, saved spot, unspanned, right half)")
