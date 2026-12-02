-- Bridges/AtlasLoot/Bridge.lua: inert loads, the windows of both AtlasLoot forks (folders
-- AtlasLootClassic and AtlasLootContinued) moved from their default spots onto the game
-- rectangle, the browser's saved spot kept at the default, dragged windows, unspanned and
-- right-half layouts.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/AtlasLoot/Bridge.lua"
local ID = "AtlasLoot"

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

-- GUI/GUI.lua: CreateFrame with no parent, SetParent(UIParent), SetPoint(unpack({ "CENTER" })).
local function Browser()
    local f = Client.Frame("AtlasLoot_GUI-Frame", UIParent)
    f:SetPoint("CENTER", nil, nil, nil, nil)
    return f
end

local function Window(name, y)
    local f = Client.Frame(name, UIParent)
    if y == 0 then f:SetPoint("CENTER") else f:SetPoint("CENTER", 0, y) end
    return f
end

-- the Continued-only windows and their default heights
local CONTINUED = {
    AtlasLootChangelogFrame = 40, AtlasLootChangelogNavFrame = 40, ["AtlasLoot_ThemeChoice-Frame"] = 30,
    ["AtlasLoot_GUI-FavouritesForeverFrame"] = 0,
}

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when neither fork is loaded
Inert(nil, "without AtlasLoot")

-- 3. Inert on a non-Forever client
Inert({ loaded = { AtlasLootClassic = true }, toc = 120107 }, "AtlasLootClassic on a non-Forever client")
Inert({ loaded = { AtlasLootContinued = true }, toc = 120107 }, "AtlasLootContinued on a non-Forever client")

-- 4. Active with AtlasLoot Classic Forever (left half: CENTER delta -1280,0)
Client.Reset({ loaded = { AtlasLootClassic = true } })
Client.LoadOffhand()
local browser = Browser()
local favourites = Window("AtlasLoot_GUI-FavouritesFrame", 0)
Client.Load(PATH)
assert(Listed(), "the bridge must register when AtlasLootClassic is loaded on Forever")
local addons = Client.addon.Bridges:Get(ID).addons
assert(type(addons) == "table" and #addons == 2 and addons[1] == "AtlasLootClassic" and addons[2] == "AtlasLootContinued",
    "the bridge must cover both fork folders")
Client.Tick()
Expect(browser, "CENTER>CENTER -1280.0,0.0", "the loot browser must move to the game monitor")
Expect(favourites, "CENTER>CENTER -1280.0,0.0", "the favourites window must move to the game monitor")
Diag("AtlasLootAnchors=2/7", "diagnostics must count two moved windows")
Diag("AtlasLootFork=Classic", "diagnostics must name the Classic fork")

-- 8. GUI.ResetFrames puts the browser back at { "CENTER" }; it moves again as it shows
browser:Hide()
browser:ClearAllPoints()
browser:SetPoint("CENTER")
browser:Show()
Expect(browser, "CENTER>CENTER -1280.0,0.0", "a reset browser must move again as it shows")

-- 5. A window created after the bridge loaded is picked up by the next tick
local settings = Window("AtlasLoot_Settings-Frame", 0)
Client.Tick()
Expect(settings, "CENTER>CENTER -1280.0,0.0", "a window created later must be moved by the next tick")

-- 7. The game on the right half
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(browser, "CENTER>CENTER 1280.0,0.0", "the browser must follow the game to the right half")
Expect(favourites, "CENTER>CENTER 1280.0,0.0", "the favourites window must follow the game to the right half")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 8. GUI.lua FrameOnDragStop: a click on the held browser saves its moved spot into the
-- profile (AtlasLoot.db.GUI.point); the next refresh puts AtlasLoot's default back.
local function MouseUp()
    local a, _, c, d, e = browser:GetPoint()
    AtlasLoot.db.GUI.point = { a, nil, c, d, e }
end
AtlasLoot = { db = { GUI = { point = { "CENTER" } } } }
Client.Tick()
Diag("AtlasLootSaves=0", "a saved spot at the default must not be rewritten")
MouseUp()
Client.Tick()
local saved = AtlasLoot.db.GUI.point
assert(saved[1] == "CENTER" and saved[3] == "CENTER" and saved[4] == 0 and saved[5] == 0,
    "a click on the held browser must leave AtlasLoot's default offsets saved")
Expect(browser, "CENTER>CENTER -1280.0,0.0", "keeping the saved spot must not move the browser")
Diag("AtlasLootSaves=1", "diagnostics must count the kept save")

-- 6. A dragged window is left alone; unspanned puts moved windows back.
-- The browser saves GetPoint() on mouse up, so a dragged browser keeps a CENTER anchor.
browser:ClearAllPoints()
browser:SetPoint("CENTER", UIParent, "CENTER", -900, 120)
Client.Tick()
Expect(browser, "CENTER>CENTER -900.0,120.0", "a dragged browser must be left alone")
MouseUp()
Client.Tick()
assert(AtlasLoot.db.GUI.point[4] == -900 and AtlasLoot.db.GUI.point[5] == 120,
    "a dragged browser's saved spot must be AtlasLoot's own")
AtlasLoot = nil
Client.spanned = false
Client.Tick()
Expect(favourites, "CENTER>CENTER 0.0,0.0", "unspanned, the favourites window must go back to its default")
Expect(settings, "CENTER>CENTER 0.0,0.0", "unspanned, the settings window must go back to its default")
Expect(browser, "CENTER>CENTER -900.0,120.0", "unspanned, a dragged browser must stay where the player put it")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 8. Active with AtlasLootClassic Continued alone: its own windows move too
Client.Reset({ loaded = { AtlasLootContinued = true } })
Client.LoadOffhand()
local frames = {}
for name, y in pairs(CONTINUED) do frames[name] = Window(name, y) end
browser = Browser()
Client.Load(PATH)
assert(Listed(), "the bridge must register when AtlasLootContinued is loaded on Forever")
Client.Tick()
for name, y in pairs(CONTINUED) do
    Expect(frames[name], string.format("CENTER>CENTER -1280.0,%.1f", y), name .. " must move to the game monitor")
end
Expect(browser, "CENTER>CENTER -1280.0,0.0", "Continued's loot browser must move to the game monitor")
Diag("AtlasLootAnchors=5/7", "diagnostics must count five moved windows")
Diag("AtlasLootFork=Continued", "diagnostics must name the Continued fork")

-- 8. A window at another default spot of the same point is not touched
local other = Window("AtlasLootChangelogNavFrame", 0)
Client.Tick()
Expect(other, "CENTER>CENTER 0.0,0.0", "a window off its default spot must be left alone")

-- 7. Both forks loaded, game on the right half from the start (CENTER delta 1280,0)
Client.Reset({ loaded = { AtlasLootClassic = true, AtlasLootContinued = true }, rect = { 2560, 0, 5120, 1440 } })
Client.LoadOffhand()
browser = Browser()
local theme = Window("AtlasLoot_ThemeChoice-Frame", 30)
Client.Load(PATH)
Client.Tick()
Expect(browser, "CENTER>CENTER 1280.0,0.0", "right half: the browser must move to the game monitor")
Expect(theme, "CENTER>CENTER 1280.0,30.0", "right half: the theme choice must move to the game monitor")

-- 9. Diagnostics and errors
Diag("AtlasLootAnchors=2/7 AtlasLootFork=Both", "diagnostics must count two moved windows and name both forks")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: AtlasLoot bridge (both forks, inert loads, fit, dragged, unspanned, right half)")
