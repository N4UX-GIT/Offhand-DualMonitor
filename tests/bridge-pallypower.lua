-- Bridges/PallyPower/Bridge.lua: inert loads, the button header and the assignment window moved
-- from their default spots onto the game rectangle, the assignment window refitted when the addon
-- re-anchors it, the lock click's saved offsets put back, combat, a dragged header and a saved
-- spot left alone, the addon table absent, unspanned and right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/PallyPower/Bridge.lua"
local ID = "PallyPower"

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

local function Near(a, b) return type(a) == "number" and math.abs(a - b) < 0.01 end

-- PallyPower.opt = self.db.profile; display.offsetX/offsetY default 0, 0 (PallyPowerValues.lua).
local function Addon(x, y)
    _G.PallyPower = { opt = { display = { offsetX = x or 0, offsetY = y or 0 } } }
    return _G.PallyPower.opt.display
end

-- PallyPower_Vanilla.xml PallyPowerFrame (holds secure buttons, scale opt.buffscale 0.9), then
-- OnInitialize: SetPoint("CENTER", "UIParent", "CENTER", offsetX, offsetY).
local function Header(x, y)
    local f = Client.Frame("PallyPowerFrame", UIParent, { protected = true, scale = 0.9 })
    f:ClearAllPoints()
    f:SetPoint("CENTER", "UIParent", "CENTER", x or 0, y or 0)
    return f
end

-- PallyPower_Vanilla.xml PallyPowerBlessingsFrame: hidden, TOPLEFT/BOTTOMLEFT 400,400, scale configscale.
local function Blessings()
    local f = Client.Frame("PallyPowerBlessingsFrame", UIParent, { shown = false, scale = 0.9 })
    f:SetPoint("TOPLEFT", "UIParent", "BOTTOMLEFT", 400, 400)
    return f
end

-- PallyPower.lua PallyPowerBlessings_Toggle (and PallyPower_StartScaling on a right-click).
local function Toggle(f)
    f:ClearAllPoints()
    f:SetPoint("CENTER", "UIParent", "CENTER", 0, 0)
    f:Show()
end

-- PallyPower.lua: the lock click stores the header's current offsets.
local function Lock(d)
    local _
    _, _, _, d.offsetX, d.offsetY = PallyPowerFrame:GetPoint()
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when PallyPower is not loaded
Inert(nil, "without PallyPower")

-- 3. Inert on a non-Forever client
Inert({ loaded = { PallyPower = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active, game on the left half: CENTER delta -1280,0, at scale 0.9 -1422.2 in the frames' units
Client.Reset({ loaded = { PallyPower = true } })
Client.LoadOffhand()
local display = Addon()
local header, blessings = Header(), Blessings()
Client.Load(PATH)
assert(Listed(), "the bridge must register when PallyPower is loaded on Forever")
Client.Tick()
Expect(header, "CENTER>CENTER -1422.2,0.0", "the button header must move to the game monitor")
Expect(blessings, "TOPLEFT>BOTTOMLEFT 400.0,400.0", "the unopened assignment window keeps its XML spot")
Diag("PallyPowerAnchors=1/2", "diagnostics must count the moved header")

-- 5. Opening the assignment window re-anchors it on the centre: refitted at once
Toggle(blessings)
Expect(blessings, "CENTER>CENTER -1422.2,0.0", "the assignment window must be refitted as soon as it opens")
Diag("PallyPowerAnchors=2/2", "diagnostics must count two moved windows")

-- 6. A left-drag of the resize grip adds a TOPLEFT anchor: left alone; a right-click re-centres it, refitted
blessings:SetPoint("TOPLEFT", "UIParent", "BOTTOMLEFT", 300, 900)
Client.Tick()
Expect(blessings, "CENTER>CENTER -1422.2,0.0 | TOPLEFT>BOTTOMLEFT 300.0,900.0",
    "a resized assignment window must be left alone")
Toggle(blessings)
Expect(blessings, "CENTER>CENTER -1422.2,0.0", "a right-click on the grip must be refitted at once")

-- 7. The lock click stores the moved offsets: the next refresh puts the default back, the header stays
Lock(display)
assert(Near(display.offsetX, -1280 / 0.9), "the lock click must have stored the moved offsets")
Client.Tick()
assert(display.offsetX == 0 and display.offsetY == 0, "the saved offsets must go back to the default 0,0")
Expect(header, "CENTER>CENTER -1422.2,0.0", "the header must stay on the game monitor after the lock")

-- 8. In combat the protected header waits; the assignment window follows at once
Client.combat = true
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(header, "CENTER>CENTER -1422.2,0.0", "the protected header must not move in combat")
Expect(blessings, "CENTER>CENTER 1422.2,0.0", "the assignment window must follow the game to the right half")
assert(header.hooks.OnShow == nil, "the protected header must get no OnShow hook")
Client.combat = false
Client.Tick()
Expect(header, "CENTER>CENTER 1422.2,0.0", "the header must follow the game to the right half after combat")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 9. Unspanned puts moved windows back
Client.spanned = false
Client.Tick()
Expect(header, "CENTER>CENTER 0.0,0.0", "unspanned, the header must go back to its default")
Expect(blessings, "CENTER>CENTER 0.0,0.0", "unspanned, the assignment window must go back to its default")
Client.spanned = true
Client.Tick()

-- 10. A dragged header and its locked offsets are left alone
header:ClearAllPoints()
header:SetPoint("CENTER", UIParent, "CENTER", 300, 200)
Lock(display)
Client.Tick()
Expect(header, "CENTER>CENTER 300.0,200.0", "a dragged header must be left alone")
assert(display.offsetX == 300 and display.offsetY == 200, "the player's locked offsets must not be touched")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 11. A header restored from saved offsets (OnInitialize) is not touched
Client.Reset({ loaded = { PallyPower = true } })
Client.LoadOffhand()
display = Addon(300, 200)
header = Header(300, 200)
Client.Load(PATH)
Client.Tick()
Expect(header, "CENTER>CENTER 300.0,200.0", "a saved header spot must be left alone")
assert(display.offsetX == 300 and display.offsetY == 200, "saved offsets must not be touched")
Diag("PallyPowerAnchors=0/2", "diagnostics must count no moved windows")

-- 12. Without the addon table the saved accessors do nothing and raise nothing; late frames are picked up
Client.Reset({ loaded = { PallyPower = true } })
Client.LoadOffhand()
_G.PallyPower = nil
Client.Load(PATH)
Client.Tick()
header = Header()
Client.Tick()
Expect(header, "CENTER>CENTER -1422.2,0.0", "a header created after load must move on the next tick")
_G.PallyPower = { opt = "not a table" }
Client.Tick()
Expect(header, "CENTER>CENTER -1422.2,0.0", "a malformed addon table must not disturb the header")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")
_G.PallyPower = nil

print("PASS: PallyPower bridge (inert loads, windows fit, refit, lock save, combat, dragged, saved spot, no addon table, unspanned, right half)")
