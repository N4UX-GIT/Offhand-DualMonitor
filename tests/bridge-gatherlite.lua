-- Bridges/GatherLite/Bridge.lua: inert loads, GatherLite's window and HUDs moved from
-- their default spots onto the game rectangle, dragged HUDs, and world-map pins kept
-- under the holder frame instead of UIParent.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/GatherLite/Bridge.lua"
local ID = "GatherLite"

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

-- GatherLite's frames, anchored as its source does.
local function MainWindow()                          -- scripts/window.lua
    local f = Client.Frame("GatherLiteWindow", UIParent)
    f:SetPoint("CENTER")
    return f
end

local function HUD(name, circular)                   -- scripts/modules/hud.lua anchor(), x = y = 0
    local f = Client.Frame(name, UIParent)
    if circular then
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    else
        f:SetPoint("TOP", UIParent, "TOP", 0, 0)
    end
    return f
end

-- A HereBeDragons-Pins-2.0 stand-in: AddWorldMapIcon* store into worldmapPinRegistry[ref][icon].
local function NewPins()
    local Pins = { worldmapPinRegistry = {} }
    local function add(self, ref, icon)
        self.worldmapPinRegistry[ref] = self.worldmapPinRegistry[ref] or {}
        self.worldmapPinRegistry[ref][icon] = true
    end
    Pins.AddWorldMapIconMap = add
    Pins.AddWorldMapIconWorld = add
    return Pins
end

local function UseLibStub(Pins)
    LibStub = setmetatable({}, { __call = function(_, name)
        if name == "HereBeDragons-Pins-2.0" then return Pins end
    end })
end

local function NodePin(id)                           -- scripts/frame.lua newFrame: no parent
    return CreateFrame("Button", "GatherLite" .. id, nil)
end

local function FishPin()                             -- plugins/fishing/maps.lua
    return CreateFrame("Frame", nil, UIParent)
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when GatherLite is not loaded
Inert(nil, "without GatherLite")

-- 3. Inert on a non-Forever client
Inert({ loaded = { GatherLite = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active: every frame moves from its default spot to the game rectangle (left half)
Client.Reset({ loaded = { GatherLite = true } })
Client.LoadOffhand()
local Fishing = { frames = {} }
GatherLite = { plugins = { Fishing = Fishing } }
local Pins = NewPins()
UseLibStub(Pins)
local window, bar, ring = MainWindow(), HUD("GatherLiteHUD"), HUD("GatherLiteCircularHUD", true)
local pinA, fishA = NodePin(1), FishPin()
local canvas = Client.Frame("WorldMapCanvas", UIParent)
Pins:AddWorldMapIconMap("GatherLite", pinA, 1429, 0.5, 0.5)
pinA:SetParent(canvas)                               -- HereBeDragons puts it on the open map
Pins:AddWorldMapIconMap(Fishing, fishA, 1429, 0.2, 0.2, 1)
Client.Load(PATH)
assert(Listed(), "the bridge must register when GatherLite is loaded on Forever")
local holder = _G.OffhandGatherLitePins
assert(type(holder) == "table", "the active bridge must create its pin holder")
Client.Tick()
Expect(window, "CENTER>CENTER -1280.0,0.0", "the main window must move to the game monitor")
Expect(bar, "TOP>TOP -1280.0,0.0", "the compass bar must move to the game monitor")
Expect(ring, "CENTER>CENTER -1280.0,0.0", "the round HUD must move to the game monitor")
Diag("GatherLiteAnchors=3/3", "diagnostics must count three moved frames")

-- 8. World-map pins
assert(pinA:GetParent() == canvas, "a node pin on the open map must stay under the map")
assert(fishA:GetParent() == holder, "a fishing pin left on UIParent must be adopted by the sweep")
pinA:SetParent(UIParent)                             -- HereBeDragons returns it when it leaves the map
assert(pinA:GetParent() == holder, "a node pin returned to UIParent must end under the holder")
local pinB, other = NodePin(2), FishPin()
Pins:AddWorldMapIconMap("GatherLite", pinB, 1429, 0.3, 0.3)
Pins:AddWorldMapIconMap("Questie", other, 1429, 0.3, 0.3)
assert(other:GetParent() == UIParent, "a pin of another addon's ref must be left on UIParent")
pinB:SetParent(UIParent)
assert(pinB:GetParent() == holder, "a node pin added later must be adopted by the hook")
local fishB = FishPin()
Pins:AddWorldMapIconMap(Fishing, fishB, 1429, 0.4, 0.4, 1)
assert(fishB:GetParent() == holder, "a fishing pin added later must be adopted by the hook")
local pinC = NodePin(3)
pinC:SetParent(UIParent)
Pins.worldmapPinRegistry.GatherLite[pinC] = true     -- not through the hooked functions
Client.Tick()
assert(pinC:GetParent() == UIParent, "with the hooks installed a tick must not walk the registry")
Client.Tick("layout")
assert(pinC:GetParent() == holder, "a layout refresh must sweep the registry")
Diag("GatherLitePins=5", "diagnostics must count five pins taken over")

-- 7. The game on the right half
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(window, "CENTER>CENTER 1280.0,0.0", "the main window must follow the game to the right half")
Expect(bar, "TOP>TOP 1280.0,0.0", "the compass bar must follow the game to the right half")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 8. GatherLite re-anchors a HUD to its default on every settings change; the next tick fits it again
ring:ClearAllPoints()
ring:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
Client.Tick()
Expect(ring, "CENTER>CENTER -1280.0,0.0", "a HUD put back at its default must be moved again")

-- 6. A dragged HUD is left alone (saved from UIParent's centre); unspanned puts moved frames back
bar:ClearAllPoints()
bar:SetPoint("TOP", UIParent, "TOP", -900, -40)
Client.Tick()
Expect(bar, "TOP>TOP -900.0,-40.0", "a dragged HUD must be left alone")
Client.spanned = false
Client.Tick()
Expect(window, "CENTER>CENTER 0.0,0.0", "unspanned, the main window must go back to its default")
Expect(ring, "CENTER>CENTER 0.0,0.0", "unspanned, the round HUD must go back to its default")
Expect(bar, "TOP>TOP -900.0,-40.0", "unspanned, a dragged HUD must stay where the player put it")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 5. A window created after the bridge loaded is picked up by the next tick
Client.Reset({ loaded = { GatherLite = true } })
Client.LoadOffhand()
GatherLite = nil
LibStub = nil
Client.Load(PATH)
local late = MainWindow()
Client.Tick()
Expect(late, "CENTER>CENTER -1280.0,0.0", "a window created later must be moved by the next tick")

-- 8. Without the GatherLite global a table ref is not taken; a late HereBeDragons is hooked by a tick
local stray = FishPin()
Pins = NewPins()
Pins:AddWorldMapIconMap({}, stray, 1429, 0.1, 0.1, 1)
UseLibStub(Pins)
Client.Tick()
assert(stray:GetParent() == UIParent, "a table ref that is not GatherLite's fishing plugin must be left alone")
local pinD = NodePin(4)
Pins:AddWorldMapIconWorld("GatherLite", pinD, 0, 1, 1)
pinD:SetParent(UIParent)
assert(pinD:GetParent() == _G.OffhandGatherLitePins, "the hooks installed from a tick must adopt new pins")

-- 7. The game on the right half from the start
Client.Reset({ loaded = { GatherLite = true }, rect = { 2560, 0, 5120, 1440 } })
Client.LoadOffhand()
LibStub = nil
local window2, ring2 = MainWindow(), HUD("GatherLiteCircularHUD", true)
Client.Load(PATH)
Client.Tick()
Expect(window2, "CENTER>CENTER 1280.0,0.0", "right half: the main window must move to the game monitor")
Expect(ring2, "CENTER>CENTER 1280.0,0.0", "right half: the round HUD must move to the game monitor")

-- 9. Diagnostics and errors
Diag("GatherLiteAnchors=2/3", "diagnostics must count two moved frames")
Diag("GatherLitePins=0", "diagnostics must count no pins without HereBeDragons")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: GatherLite bridge")
