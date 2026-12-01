-- Bridges/Plumber/Bridge.lua: the loot window's computed default spot follows the game rectangle,
-- a saved or dragged spot and the under-the-mouse spot are left alone, and the bridge is inert when
-- not active.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/Plumber/Bridge.lua"
local ID = "Plumber"
local FOLDER = "Plumber"

local function Registered()
    for _, id in ipairs(Client.addon.Bridges:List()) do
        if id == ID then return true end
    end
    return false
end

local function Inert(options, label)
    Client.Reset(options)
    Client.LoadOffhand()
    Client.Load(PATH)
    local frames, timers, tickers, slashes = Client.Counts()
    assert(frames == 0 and timers == 0 and tickers == 0 and slashes == 0,
        label .. ": the bridge must create no frame, timer, ticker or slash command")
    assert(not Registered(), label .. ": the bridge must not register")
end

local function Expect(frame, want, message)
    local got = Client.Point(frame)
    assert(got == want, string.format("%s: expected %s, got %s", message, want, got))
end

local function Moves(n, message)
    local diag = Client.Diagnostics() or ""
    assert(diag:find("PlumberLoot=" .. n, 1, true), message .. ", got " .. diag)
end

-- Modules/LootUI/Basic.lua + MainFrame.lua LoadPosition. The game view is 2560 wide here, so the
-- default offset is floor((0.5 - 0.3333) * 2560) = 426 from UIParent's CENTER.
local function LootWindow()
    local frame = Client.Frame("PlumberLootWindow", UIParent, { shown = false })
    frame:SetSize(300, 200)
    function frame:LoadPosition()
        self:ClearAllPoints()
        local DB = PlumberDB
        local point = DB.LootUI_GrowUpwards and "BOTTOMLEFT" or "TOPLEFT"
        if DB.LootUI_PositionX and DB.LootUI_PositionY then
            self:SetPoint(point, UIParent, "BOTTOMLEFT", DB.LootUI_PositionX, DB.LootUI_PositionY)
        else
            self:SetPoint(point, nil, "CENTER", math.floor((0.5 - 0.3333) * 2560), 0)
        end
    end
    function frame:PositionUnderMouse()
        self:ClearAllPoints()
        self:SetPoint("TOPLEFT", nil, "BOTTOMLEFT", 1800, 600)
    end
    return frame
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Plumber is not loaded
Inert({}, "Plumber not loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { [FOLDER] = true }, toc = 120107 }, "retail client")

-- 4. Active, game on the left half: CENTER delta -1280,0, so 426 - 1280 = -854.
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
PlumberDB = {}
local loot = LootWindow()
loot:LoadPosition()
Client.Load(PATH)
assert(Registered(), "the bridge must register when Plumber is loaded on Forever")
Expect(loot, "TOPLEFT>CENTER -854.0,0.0", "the loot window must move beside the centre of the game rectangle")
Client.Tick()
Expect(loot, "TOPLEFT>CENTER -854.0,0.0", "a tick must keep the moved window")
Moves(1, "the window must be moved once")

-- Plumber re-runs LoadPosition (UI scale change, grow direction): the hook moves it at once.
PlumberDB.LootUI_GrowUpwards = true
loot:LoadPosition()
Expect(loot, "BOTTOMLEFT>CENTER -854.0,0.0", "a re-run LoadPosition must be moved at once")

-- 6a. Manual mode puts the window under the mouse: left alone, also when LoadPosition runs again.
loot:PositionUnderMouse()
Client.Tick()
Expect(loot, "TOPLEFT>BOTTOMLEFT 1800.0,600.0", "the window under the mouse must be left alone")
loot:LoadPosition()
Expect(loot, "BOTTOMLEFT>CENTER -854.0,0.0", "leaving manual mode must move Plumber's spot again")

-- 6b. A dragged window is saved by Plumber as BOTTOMLEFT offsets: left alone.
PlumberDB.LootUI_PositionX, PlumberDB.LootUI_PositionY = 700, 500
loot:LoadPosition()
Client.Tick()
Expect(loot, "BOTTOMLEFT>BOTTOMLEFT 700.0,500.0", "a saved spot must be left alone")
-- A spot moved by something else while no spot is saved is left alone too.
PlumberDB.LootUI_PositionX, PlumberDB.LootUI_PositionY = nil, nil
loot:LoadPosition()
Expect(loot, "BOTTOMLEFT>CENTER -854.0,0.0", "Plumber's reset must be moved again")
loot:ClearAllPoints()
loot:SetPoint("BOTTOMLEFT", UIParent, "CENTER", 100, 40)
Client.Tick()
Expect(loot, "BOTTOMLEFT>CENTER 100.0,40.0", "a window moved elsewhere must be left alone")

-- 6c. Unspanned puts a moved window back at Plumber's own spot.
loot:LoadPosition()
Client.spanned = false
Client.Tick()
Expect(loot, "BOTTOMLEFT>CENTER 426.0,0.0", "unspanned must put the window back at Plumber's spot")

-- 7. The game on the right half: CENTER delta 1280,0
Client.spanned = true
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(loot, "BOTTOMLEFT>CENTER 1706.0,0.0", "the window must follow the game to the right half")

-- The window scale counts: at scale 0.8 the shift is 1280 * 1.25 = 1600.
loot:SetScale(0.8)
loot:LoadPosition()
Expect(loot, "BOTTOMLEFT>CENTER 2026.0,0.0", "the shift must be converted to the window's own scale")

-- 5. A loot window that exists only after the bridge loaded is hooked by the next tick.
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
PlumberDB = {}
Client.Load(PATH)
Client.Tick()
assert(Client.Diagnostics():find("PlumberLoot=-", 1, true), "diagnostics must show no window yet")
loot = LootWindow()
Client.Tick()
loot:LoadPosition()
Expect(loot, "TOPLEFT>CENTER -854.0,0.0", "a window made later must be hooked by the next tick")

-- 8. A saved spot present when the bridge loads is never touched.
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
PlumberDB = { LootUI_PositionX = 300, LootUI_PositionY = 800 }
loot = LootWindow()
loot:LoadPosition()
Client.Load(PATH)
Client.Tick()
Expect(loot, "TOPLEFT>BOTTOMLEFT 300.0,800.0", "a saved spot must never be touched")
Moves(0, "a saved spot must not count as a move")

-- 9. Diagnostics and errors
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: Plumber bridge (inert load, loot window default fit, regrow, under mouse, saved spot, late window, right half)")
