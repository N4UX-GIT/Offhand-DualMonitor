-- Bridges/SpeedyAutoLoot/Bridge.lua: inert loads, the loot display anchor moved
-- from its default spot onto the game rectangle, an anchor placed after the
-- bridge loaded, a dragged anchor, unspanned, the game on the right half, and
-- the Blizzard loot window following the game at Speedy AutoLoot's own spot
-- (also when it re-anchors it) and left alone anywhere else.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/SpeedyAutoLoot/Bridge.lua"
local ID = "SpeedyAutoLoot"
local FOLDER = "SpeedyAutoLoot"
local NAME = "SpeedyAutoLoot_LootDisplayAnchor"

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

-- LootDisplay.lua: created with SetPoint("CENTER"), hidden; ADDON_LOADED then applies the saved
-- uiPoint, default { point = "CENTER", x = 400, y = 260 }, as SetPoint(point, UIParent, point, x, y).
local function Anchor()
    local f = Client.Frame(NAME, UIParent, { shown = false })
    f:SetSize(200, 20)
    f:SetPoint("CENTER")
    return f
end

local function Loaded(f, x, y)
    f:ClearAllPoints()
    f:SetPoint("CENTER", UIParent, "CENTER", x or 400, y or 260)
end

local function Active(options)
    Client.Reset(options or { loaded = { [FOLDER] = true } })
    Client.LoadOffhand()
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Speedy AutoLoot is not loaded
Inert({}, "Speedy AutoLoot not loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { [FOLDER] = true }, toc = 120107 }, "retail client")

-- 4. Active, game on the left half: CENTER delta is -1280,0
Active()
local anchor = Anchor()
Loaded(anchor)
Client.Load(PATH)
assert(Listed(), "the bridge must register when Speedy AutoLoot is loaded on Forever")
Client.Tick()
Expect(anchor, "CENTER>CENTER -880.0,260.0", "the hidden anchor must move to the same spot of the game")
Client.Tick()
Expect(anchor, "CENTER>CENTER -880.0,260.0", "a later tick must keep the anchor where it is")
assert(string.find(Client.Diagnostics(), "SpeedyAutoLootAnchors=1/2", 1, true), "one frame moved")

-- 5. The saved point is applied after the bridge loaded: the next tick picks it up. Before that,
-- the creation-time CENTER 0,0 is not Speedy AutoLoot's default and is left alone.
Active()
Client.Load(PATH)
anchor = Anchor()
Client.Tick()
Expect(anchor, "CENTER>CENTER 0.0,0.0", "the creation-time anchor is not the saved default")
Loaded(anchor)
Client.Tick()
Expect(anchor, "CENTER>CENTER -880.0,260.0", "the anchor placed after load must be moved by the next tick")

-- 6. A dragged anchor (saved and restored as its own point) is left alone; unspanned puts a moved
-- anchor back at Speedy AutoLoot's default.
Loaded(anchor, -300, 120)
Client.Tick()
Expect(anchor, "CENTER>CENTER -300.0,120.0", "a dragged anchor must be left alone")
anchor:ClearAllPoints()
anchor:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 900, -400)
Client.Tick()
Expect(anchor, "TOPLEFT>TOPLEFT 900.0,-400.0", "an anchor saved with another point must be left alone")
Loaded(anchor)
Client.Tick()
Expect(anchor, "CENTER>CENTER -880.0,260.0", "the anchor back at the default must move again")
Client.spanned = false
Client.Tick()
Expect(anchor, "CENTER>CENTER 400.0,260.0", "unspanned must put the anchor back at the default")
assert(string.find(Client.Diagnostics(), "SpeedyAutoLootAnchors=0/2", 1, true), "back at the default: nothing moved")

-- 7. The game on the right half: CENTER delta is +1280,0
Active({ loaded = { [FOLDER] = true }, rect = { 2560, 0, 5120, 1440 } })
anchor = Anchor()
Loaded(anchor)
Client.Load(PATH)
Client.Tick()
Expect(anchor, "CENTER>CENTER 1680.0,260.0", "game on the right half: the anchor must move right")

-- 8. The Blizzard loot window. SpeedyAutoLoot.lua AutoLoot:AnchorLootFrame, without loot under the
-- mouse and without an Edit Mode loot window, anchors it TOPLEFT -> UIParent TOPLEFT 20,-125 on
-- every loot. With the game on the right half the TOPLEFT delta is +2560,0.
local loot = Client.Frame("LootFrame", UIParent)
local function SpeedyAnchor()
    loot:ClearAllPoints()
    loot:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 20, -125)
end
SpeedyAnchor()
Client.Tick()
Expect(loot, "TOPLEFT>TOPLEFT 2580.0,-125.0", "the loot window at Speedy AutoLoot's spot must move onto the game")
SpeedyAnchor()
Expect(loot, "TOPLEFT>TOPLEFT 2580.0,-125.0", "the loot window must move again at once when Speedy AutoLoot re-anchors it")
assert(string.find(Client.Diagnostics(), "SpeedyAutoLootAnchors=2/2", 1, true), "both frames moved")
-- Loot under the mouse: TOPLEFT -> UIParent BOTTOMLEFT at the cursor. Left alone, also on a tick.
loot:ClearAllPoints()
loot:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 1460, 720)
Client.Tick()
Expect(loot, "TOPLEFT>BOTTOMLEFT 1460.0,720.0", "a loot window under the mouse must be left alone")
-- Any other spot on the same points (the Edit Mode position, the player's own): left alone.
loot:ClearAllPoints()
loot:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 300, -200)
Client.Tick()
Expect(loot, "TOPLEFT>TOPLEFT 300.0,-200.0", "a loot window at another spot must be left alone")
-- Back at Speedy AutoLoot's spot it follows the game again; unspanned it stays at that spot.
SpeedyAnchor()
Expect(loot, "TOPLEFT>TOPLEFT 2580.0,-125.0", "the loot window back at Speedy AutoLoot's spot must move again")
Client.spanned = false
Client.Tick()
Expect(loot, "TOPLEFT>TOPLEFT 20.0,-125.0", "unspanned the loot window goes back to Speedy AutoLoot's spot")
SpeedyAnchor()
Expect(loot, "TOPLEFT>TOPLEFT 20.0,-125.0", "unspanned a re-anchored loot window stays at Speedy AutoLoot's spot")
Client.spanned = true
Client.Tick()
Expect(loot, "TOPLEFT>TOPLEFT 2580.0,-125.0", "spanned again the loot window follows the game")

-- 9. Diagnostics and errors
assert(string.find(Client.Diagnostics(), "SpeedyAutoLootAnchors=2/2", 1, true), "diagnostics must show the token")
assert(next(Client.Errors()) == nil, "no bridge errors expected")

print("PASS: Speedy AutoLoot bridge")
