-- Bridges/SpellActivationOverlay/Bridge.lua: inert loads, the overlay box moved from its default
-- spot onto the game rectangle, a protected box waiting for the end of combat, a box created
-- after load, moved by someone else, unspanned and right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/SpellActivationOverlay/Bridge.lua"
local ID = "SpellActivationOverlay"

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

-- SpellActivationOverlay.xml: parent UIParent, <Anchor point="CENTER"/>.
local function Container(options)
    local f = Client.Frame("SpellActivationOverlayContainerFrame", UIParent, options)
    f:SetPoint("CENTER")
    return f
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when SpellActivationOverlay is not loaded
Inert(nil, "without SpellActivationOverlay")

-- 3. Inert on a non-Forever client
Inert({ loaded = { SpellActivationOverlay = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active, game on the left half: CENTER delta -1280,0
Client.Reset({ loaded = { SpellActivationOverlay = true } })
Client.LoadOffhand()
local box = Container()
Client.Load(PATH)
assert(Listed(), "the bridge must register when SpellActivationOverlay is loaded on Forever")
Client.Tick()
Expect(box, "CENTER>CENTER -1280.0,0.0", "the overlay box must move to the game monitor")
Diag("SpellActivationOverlayAnchors=1/1", "diagnostics must count the moved box")

-- 5. The game on the right half: CENTER delta 1280,0; hidden and shown again (alerts off and on) it stays
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(box, "CENTER>CENTER 1280.0,0.0", "the overlay box must follow the game to the right half")
box:Hide()
box:Show()
Expect(box, "CENTER>CENTER 1280.0,0.0", "the overlay box must keep its spot when shown again")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 6. Unspanned puts the box back; a box moved by someone else is left alone
Client.spanned = false
Client.Tick()
Expect(box, "CENTER>CENTER 0.0,0.0", "unspanned, the overlay box must go back to its default")
Client.spanned = true
box:ClearAllPoints()
box:SetPoint("CENTER", UIParent, "CENTER", 0, -120)
Client.Tick()
Expect(box, "CENTER>CENTER 0.0,-120.0", "a box moved by someone else must be left alone")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 7. A protected box (AuraContainer children) loaded in combat waits for the end of combat
Client.Reset({ loaded = { SpellActivationOverlay = true }, combat = true })
Client.LoadOffhand()
box = Container({ protected = true })
Client.Load(PATH)
Client.Tick()
Expect(box, "CENTER>CENTER 0.0,0.0", "a protected box must not be moved in combat")
Diag("SpellActivationOverlayAnchors=0/1", "diagnostics must count no moved box in combat")
assert(box.hooks.OnShow == nil, "a protected box must get no OnShow hook")
Client.combat = false
Client.Tick()
Expect(box, "CENTER>CENTER -1280.0,0.0", "a protected box must move on the first refresh out of combat")
Client.combat = true
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(box, "CENTER>CENTER -1280.0,0.0", "a protected box must not follow the layout in combat")
Client.combat = false
Client.Tick()
Expect(box, "CENTER>CENTER 1280.0,0.0", "a protected box must follow the layout after combat")

-- 8. A box that exists only after the bridge loaded is picked up by the next tick
Client.Reset({ loaded = { SpellActivationOverlay = true } })
Client.LoadOffhand()
Client.Load(PATH)
Client.Tick()
Diag("SpellActivationOverlayAnchors=0/1", "diagnostics must count no moved box before it exists")
box = Container()
Client.Tick()
Expect(box, "CENTER>CENTER -1280.0,0.0", "a box created after load must move on the next tick")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: SpellActivationOverlay bridge (inert loads, box fit, combat, late box, moved, unspanned, right half)")
