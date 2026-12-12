-- Bridges/TrainerSpells/Bridge.lua: inert loads, the D4Lib windows and plain frames moved from
-- their default spots onto the game rectangle, a frame created later, a dragged and a resized
-- window, unspanned and right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/TrainerSpells/Bridge.lua"
local ID = "TrainerSpells"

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

-- libs/D4Lib/UI/D4UIWindow.lua CreateUIWindow: SetPoint(unpack(tab.pTab or {"CENTER"})), then Hide.
-- CreateUIWindowFrame (ui/HunterBeasts.lua) is followed by SetPoint("CENTER") the same way.
local function Window(name)
    local f = Client.Frame(name, UIParent, { shown = false })
    f:SetPoint("CENTER")
    return f
end

local function PriceScan(name, x, y)                 -- core/PriceScan.lua PriceScan:CreateFrame
    local f = Client.Frame(name, UIParent, { shown = false })
    f:SetPoint("CENTER", x, y)
    return f
end

local CENTERED = {
    "TrainerSpellsSettings", "TrainerSpellsWhatsNew", "TrainerSpellsExportFrame",
    "TrainerSpellsBeastDetailFrame", "TrainerSpellsBeastAbilityFrame", "D4AtlasViewerFrame",
}

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when TrainerSpells is not loaded
Inert(nil, "without TrainerSpells")

-- 3. Inert on a non-Forever client
Inert({ loaded = { TrainerSpells = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active, game on the left half: CENTER delta -1280,0
Client.Reset({ loaded = { TrainerSpells = true } })
Client.LoadOffhand()
local windows = {}
for _, name in ipairs(CENTERED) do windows[name] = Window(name) end
local scan = PriceScan("TrainerSpellsPriceScanFrame", 0, 0)
Client.Load(PATH)
assert(Listed(), "the bridge must register when TrainerSpells is loaded on Forever")
Client.Tick()
for _, name in ipairs(CENTERED) do
    Expect(windows[name], "CENTER>CENTER -1280.0,0.0", name .. " must move to the game monitor")
end
Expect(scan, "CENTER>CENTER -1280.0,0.0", "the price scan window must move to the game monitor")
Diag("TrainerSpellsAnchors=7/8", "diagnostics must count seven moved windows")

-- 5. A frame created after the bridge loaded (the pet price scan on first use) is picked up by the next tick
local petScan = PriceScan("TrainerSpellsPetPriceScanFrame", 40, -40)
Client.Tick()
Expect(petScan, "CENTER>CENTER -1240.0,-40.0", "the pet price scan created later must move to the game monitor")

-- 6. Shown later: the OnShow hook keeps the fitted spot
local settings = windows.TrainerSpellsSettings
settings:Show()
Expect(settings, "CENTER>CENTER -1280.0,0.0", "the settings window must stay on the game monitor when shown")

-- 7. The game on the right half: CENTER delta 1280,0
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(settings, "CENTER>CENTER 1280.0,0.0", "the settings window must follow the game to the right half")
Expect(petScan, "CENTER>CENTER 1320.0,-40.0", "the pet price scan must follow the game to the right half")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 8. A dragged window and a resized D4 window (the grip re-anchors TOPLEFT to BOTTOMLEFT) are left alone
local export = windows.TrainerSpellsExportFrame
export:ClearAllPoints()
export:SetPoint("CENTER", UIParent, "CENTER", 400, 80)
local whatsNew = windows.TrainerSpellsWhatsNew
whatsNew:ClearAllPoints()
whatsNew:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 1020, 980)
Client.Tick()
Expect(export, "CENTER>CENTER 400.0,80.0", "a dragged export window must be left alone")
Expect(whatsNew, "TOPLEFT>BOTTOMLEFT 1020.0,980.0", "a resized What's New window must be left alone")

-- 9. Unspanned puts moved windows back; dragged ones stay
Client.spanned = false
Client.Tick()
Expect(settings, "CENTER>CENTER 0.0,0.0", "unspanned, the settings window must go back to its default")
Expect(petScan, "CENTER>CENTER 40.0,-40.0", "unspanned, the pet price scan must go back to its default")
Expect(export, "CENTER>CENTER 400.0,80.0", "unspanned, a dragged window must stay where the player put it")
Diag("TrainerSpellsAnchors=0/8", "diagnostics must count no moved windows")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: TrainerSpells bridge (inert loads, windows fit, late frame, dragged, resized, unspanned, right half)")
