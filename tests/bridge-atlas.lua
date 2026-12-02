-- Bridges/Atlas/Bridge.lua: inert loads, Atlas's map windows (TOPLEFT 0,-104) and map pack
-- guide (CENTER) moved onto the game rectangle, dragged windows, unspanned and right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/Atlas/Bridge.lua"
local ID = "Atlas"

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

-- Core/UI.lua: f:SetPoint("TOPLEFT", 0, -104)
local function MapWindow(name)
    local f = Client.Frame(name, UIParent, { shown = false })
    f:SetPoint("TOPLEFT", 0, -104)
    return f
end

-- Modules/StaticPopup.lua: frame:SetPoint("CENTER")
local function Guide()
    local f = Client.Frame("AtlasMapPackGuideFrame", UIParent, { shown = false })
    f:SetPoint("CENTER")
    return f
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Atlas is not loaded
Inert(nil, "without Atlas")

-- 3. Inert on a non-Forever client
Inert({ loaded = { Atlas = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active, game on the left half: TOPLEFT delta 0,0 (already on the game monitor),
-- CENTER delta -1280,0
Client.Reset({ loaded = { Atlas = true } })
Client.LoadOffhand()
local atlas, large, small = MapWindow("AtlasFrame"), MapWindow("AtlasFrameLarge"), MapWindow("AtlasFrameSmall")
Client.Load(PATH)
assert(Listed(), "the bridge must register when Atlas is loaded on Forever")
Client.Tick()
Expect(atlas, "TOPLEFT>TOPLEFT 0.0,-104.0", "the map window already sits on the leftmost game monitor")
Expect(large, "TOPLEFT>TOPLEFT 0.0,-104.0", "the large map window already sits on the leftmost game monitor")
Diag("AtlasAnchors=0/4", "nothing moves on the leftmost game monitor")

-- 5. A frame created after the bridge loaded is picked up by the next tick
local guide = Guide()
Client.Tick()
Expect(guide, "CENTER>CENTER -1280.0,0.0", "the map pack guide created later must move to the game monitor")

-- 7. The game on the right half: TOPLEFT delta 2560,0, CENTER delta 1280,0
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(atlas, "TOPLEFT>TOPLEFT 2560.0,-104.0", "the map window must move to the right-half game monitor")
Expect(large, "TOPLEFT>TOPLEFT 2560.0,-104.0", "the large map window must move to the right-half game monitor")
Expect(small, "TOPLEFT>TOPLEFT 2560.0,-104.0", "the small map window must move to the right-half game monitor")
Expect(guide, "CENTER>CENTER 1280.0,0.0", "the guide must follow the game to the right half")
Diag("AtlasAnchors=4/4", "diagnostics must count four moved windows")

-- 8. A window shown through ShowUIPanel moves as it shows when Atlas has re-anchored it
small:ClearAllPoints()
small:SetPoint("TOPLEFT", 0, -104)
small:Show()
Expect(small, "TOPLEFT>TOPLEFT 2560.0,-104.0", "the small map window must move as it shows")

-- 6. A dragged window is left alone; unspanned puts moved windows back
atlas:ClearAllPoints()
atlas:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 3000, -200)
Client.Tick()
Expect(atlas, "TOPLEFT>TOPLEFT 3000.0,-200.0", "a dragged map window must be left alone")
Client.spanned = false
Client.Tick()
Expect(large, "TOPLEFT>TOPLEFT 0.0,-104.0", "unspanned, the large map window must go back to its default")
Expect(guide, "CENTER>CENTER 0.0,0.0", "unspanned, the guide must go back to its default")
Expect(atlas, "TOPLEFT>TOPLEFT 3000.0,-200.0", "unspanned, a dragged map window must stay where the player put it")

-- 9. Diagnostics and errors
Diag("AtlasAnchors=0/4", "diagnostics must count no moved windows when unspanned")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: Atlas bridge (inert loads, map windows and guide fit, dragged, unspanned, right half)")
