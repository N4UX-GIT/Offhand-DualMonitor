-- Bridges/Manners/Bridge.lua: inert loads, the buff prompt at each of its three shipped places at
-- its own scale, the consumables button, the move bar and its toast (at the top and the foot, as
-- each move opens), the ledger, given box, seal and windows (the first setup at both its places)
-- moved from their default spots onto the game rectangle, combat, the options
-- window's stored offsets put back, a placed prompt and window left alone, the full-screen ask
-- layer and the prompt spot left alone, the addon API absent, unspanned and right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/Manners/Bridge.lua"
local ID = "Manners"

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

-- Prompt/Panel.lua Prompt:Create (SecureActionButtonTemplate) and ApplyStyle.
local function Prompt(scale)
    local f = Client.Frame("MannersPrompt", UIParent, { protected = true })
    f.place = { point = "BOTTOM", relPoint = "BOTTOM", x = 0, y = 300 }   -- Core.lua defaults
    f.place.scale = scale or 1
    return f
end

local function ApplyStyle(f, place)
    if place then
        place.scale = f.place.scale
        f.place = place
    end
    local p = f.place
    f:SetScale(p.scale)
    f:ClearAllPoints()
    f:SetPoint(p.point, UIParent, p.relPoint, p.x / p.scale, p.y / p.scale)
end

local function Window(name, point, x, y, options)
    local f = Client.Frame(name, UIParent, options or { shown = false })
    f:SetPoint(point, UIParent, point, x, y)
    return f
end

-- Options/Window/Window.lua UI.State and UI.Dropped, through MannersAPI:GetDB() (Modules.lua).
local function Api()
    local db = { global = { window = {} } }
    _G.MannersAPI = { GetDB = function() return db end }
    return db.global.window
end

local function Dropped(f, s)
    local point, _, relPoint, x, y = f:GetPoint()
    s.point, s.relPoint, s.x, s.y = point, relPoint or point, x, y
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Manners is not loaded
Inert(nil, "without Manners")

-- 3. Inert on a non-Forever client
Inert({ loaded = { Manners = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active, game on the left half: the prompt at its default at scale 1.25 moves by -1280 / 1.25
Client.Reset({ loaded = { Manners = true } })
Client.LoadOffhand()
local window = Api()
local prompt = Prompt(1.25)
ApplyStyle(prompt)
local supplies = Window("MannersSupplies", "BOTTOM", -170, 300, { protected = true })
local spot = Client.Frame("MannersPromptSpot", UIParent)                 -- Prompt/Move.lua PromptMove.Anchor
spot:SetPoint("CENTER", UIParent, "BOTTOMLEFT", 2560, 322)
local ask = Client.Frame("MannersMoveAsk", UIParent, { shown = false })    -- Prompt/MoveBar.lua Ask
ask:SetAllPoints(UIParent)
Client.Load(PATH)
assert(Listed(), "the bridge must register when Manners is loaded on Forever")
Client.Tick()
Expect(prompt, "BOTTOM>BOTTOM -1024.0,240.0", "the prompt must move to the game monitor at its own scale")
Expect(supplies, "BOTTOM>BOTTOM -1450.0,300.0", "the consumables button must move to the game monitor")
Expect(spot, "CENTER>BOTTOMLEFT 2560.0,322.0", "the prompt spot must be left alone")
Expect(ask, "TOPLEFT>TOPLEFT 0.0,0.0 | BOTTOMRIGHT>BOTTOMRIGHT 0.0,0.0", "the full-screen ask layer must be left alone")
assert(prompt.hooks.OnShow == nil, "the protected prompt must get no OnShow hook")
Diag("MannersAnchors=2/12", "diagnostics must count two moved frames")
Diag("MannersPromptMinimap=0/1 MannersPromptCentre=0/1", "the other prompt places hold nothing yet")

-- 5. A preset picked in the options: ApplyStyle anchors the prompt again, the tick fits it
ApplyStyle(prompt, { point = "TOPRIGHT", relPoint = "TOPRIGHT", x = -20, y = -220 })
Expect(prompt, "TOPRIGHT>TOPRIGHT -16.0,-176.0", "a re-anchored secure prompt waits for the tick")
Client.Tick()
Expect(prompt, "TOPRIGHT>TOPRIGHT -2064.0,-176.0", "the prompt under the minimap must move to the game monitor")
Diag("MannersPromptMinimap=1/1", "the minimap place must hold the prompt")
Diag("MannersAnchors=1/12", "the default place must no longer count the prompt")
ApplyStyle(prompt, { point = "CENTER", relPoint = "CENTER", x = 0, y = -140 })
Client.Tick()
Expect(prompt, "CENTER>CENTER -1024.0,-112.0", "the prompt in the middle must move to the game monitor")
Diag("MannersPromptMinimap=0/1 MannersPromptCentre=1/1", "the centre place must hold the prompt")

-- 6. Frames made later (windows on first open, the move bar and its toast) are picked up
local options = Window("MannersOptions", "CENTER", 0, 0)
local ledger = Window("MannersLedger", "LEFT", 40, 40)
local given = Window("MannersGivenBox", "TOP", 0, -88)
local seal = Window("MannersAuthorSeal", "CENTER", 0, 170)
local bug = Window("MannersBugReport", "TOP", 0, -40)
local links = Window("MannersLinks", "CENTER", 0, 0)
local bar = Window("MannersCombatPromptMover", "TOP", 0, -14)
bar.toast = Client.Frame(nil, bar, { shown = false })
bar.toast:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 36)
Client.Tick()
Expect(options, "CENTER>CENTER -1280.0,0.0", "the options window must move")
Expect(ledger, "LEFT>LEFT 40.0,40.0", "the ledger on the left edge is already on the left-hand game monitor")
Expect(given, "TOP>TOP -1280.0,-88.0", "the given box must move")
Expect(seal, "CENTER>CENTER -1280.0,170.0", "the seal must move")
Expect(bug, "TOP>TOP -1280.0,-40.0", "the bug report must move")
Expect(links, "CENTER>CENTER -1280.0,0.0", "the links window must move")
Expect(bar, "TOP>TOP -1280.0,-14.0", "the move bar must move")
Expect(bar.toast, "BOTTOM>BOTTOM -1280.0,36.0", "the move bar's toast must move")

-- 6a. Prompt/MoveBar.lua Mover.PlaceBar as a move opens: the bar at TOP 0,-14 or BOTTOM 0,14, the
-- toast back at BOTTOM 0,36 on UIParent or hung on the bar at the foot. Fitted at once.
local function PlaceBar(foot)
    bar:ClearAllPoints()
    bar:SetPoint(foot and "BOTTOM" or "TOP", UIParent, foot and "BOTTOM" or "TOP", 0, foot and 14 or -14)
    bar.toast:ClearAllPoints()
    if foot then
        bar.toast:SetPoint("BOTTOM", bar, "TOP", 0, 8)
    else
        bar.toast:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 36)
    end
end
PlaceBar(true)
Expect(bar, "BOTTOM>BOTTOM -1280.0,14.0", "the move bar at the foot must move at once")
Expect(bar.toast, "BOTTOM>TOP@MannersCombatPromptMover 0.0,8.0", "the toast on the bar must be left alone")
PlaceBar(false)
Expect(bar, "TOP>TOP -1280.0,-14.0", "the move bar at the top must move at once")
Expect(bar.toast, "BOTTOM>BOTTOM -1280.0,36.0", "the toast put back on UIParent must move at once")

-- 6b. Options/Window/FirstSetup.lua: Build puts the window at CENTER 0,20; Size re-anchors it to
-- TOP 0,-16 for a small step and back. LedgerCopy.lua: CENTER 0,0.
local setup = Window("MannersFirstSetup", "CENTER", 0, 20)
local copy = Window("MannersLedgerCopy", "CENTER", 0, 0)
Client.Tick()
Expect(setup, "CENTER>CENTER -1280.0,20.0", "the first setup must move")
Expect(copy, "CENTER>CENTER -1280.0,0.0", "the ledger copy window must move")
local function Size(small)
    setup:ClearAllPoints()
    if small then setup:SetPoint("TOP", UIParent, "TOP", 0, -16) else setup:SetPoint("CENTER", UIParent, "CENTER", 0, 20) end
end
Size(true)
Expect(setup, "TOP>TOP -1280.0,-16.0", "the first setup's small step must move at once")
Size(false)
Expect(setup, "CENTER>CENTER -1280.0,20.0", "the first setup back in the middle must move at once")

-- 7. The right half: the ledger now moves by the game's left edge
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(ledger, "LEFT>LEFT 2600.0,40.0", "the ledger must follow the game to the right half")
Expect(prompt, "CENTER>CENTER 1024.0,-112.0", "the prompt must follow the game to the right half")
Expect(bar.toast, "BOTTOM>BOTTOM 1280.0,36.0", "the toast must follow the game to the right half")
-- Ledger defaults are stored in screen units, then divided by the live scale.
local db = MannersAPI:GetDB()
db.char = { ledger = {} }
ledger:SetScale(1.25)
ledger:ClearAllPoints()
ledger:SetPoint("LEFT", UIParent, "LEFT", 32, 32)
Client.Tick()
Expect(ledger, "LEFT>LEFT 2080.0,32.0", "scaled ledger follows the game edge")
Client.spanned = false
Client.Tick()
Expect(ledger, "LEFT>LEFT 32.0,32.0", "scaled ledger releases to provider units")
db.char.ledger.window = { point = "LEFT", relPoint = "LEFT", x = 40, y = 40 }
Client.spanned = true
Client.Tick()
Expect(ledger, "LEFT>LEFT 32.0,32.0", "saved ledger resembling the default is custom")
db.char.ledger.window = nil
ledger:ClearAllPoints()
ledger:SetPoint("LEFT", UIParent, "LEFT", 88, 44)
Client.Tick()
Expect(ledger, "LEFT>LEFT 88.0,44.0", "dragged ledger stays put")

Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 8. Combat: the secure prompt and button wait, the windows follow
Client.combat = true
local pointCount, measured = prompt.GetNumPoints, false
prompt.GetNumPoints = function(...) measured = true; return pointCount(...) end
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(prompt, "CENTER>CENTER -1024.0,-112.0", "the secure prompt must not move in combat")
Expect(supplies, "BOTTOM>BOTTOM -1450.0,300.0", "the secure consumables button must not move in combat")
Expect(options, "CENTER>CENTER 1280.0,0.0", "the options window follows in combat")
prompt.GetNumPoints = pointCount
assert(not measured, "the secured frame must not be measured during lockdown")
Client.combat = false
Client.Tick()
Expect(prompt, "CENTER>CENTER 1024.0,-112.0", "the prompt must follow after combat")
Expect(supplies, "BOTTOM>BOTTOM 1110.0,300.0", "the consumables button must follow after combat")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 9. A press of the options window's sizing grip stores its current anchor: the default goes back
Dropped(options, window)
assert(window.x == -1280 and window.y == 0, "the grip press must have stored the moved offsets")
Client.Tick()
assert(window.point == "CENTER" and window.x == 0 and window.y == 0, "the stored offsets must go back to 0,0")
Expect(options, "CENTER>CENTER -1280.0,0.0", "the options window must stay on the game monitor")

-- 10. A dragged options window and a prompt placed with the Move tools are left alone
options:ClearAllPoints()
options:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 300, 900)
Dropped(options, window)
ApplyStyle(prompt, { point = "CENTER", relPoint = "CENTER", x = 400, y = -60 })   -- Prompt/Move.lua SPEC.save
Client.Tick()
Expect(options, "TOPLEFT>BOTTOMLEFT 300.0,900.0", "a dragged options window must be left alone")
assert(window.point == "TOPLEFT" and window.x == 300 and window.y == 900, "the player's stored place must not be touched")
Expect(prompt, "CENTER>CENTER 320.0,-48.0", "a placed prompt must be left alone")
Diag("MannersPromptCentre=0/1", "the placed prompt must not count as held")

-- 11. Unspanned puts moved frames back
Client.spanned = false
Client.Tick()
Expect(supplies, "BOTTOM>BOTTOM -170.0,300.0", "unspanned, the consumables button must go back to its default")
Expect(given, "TOP>TOP 0.0,-88.0", "unspanned, the given box must go back to its default")
Expect(options, "TOPLEFT>BOTTOMLEFT 300.0,900.0", "unspanned, a dragged window must stay where the player put it")
Client.spanned = true
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 12. Without MannersAPI (or a malformed one) the saved accessors do nothing; a missing bar is fine
Client.Reset({ loaded = { Manners = true } })
Client.LoadOffhand()
_G.MannersAPI = nil
options = Window("MannersOptions", "CENTER", 0, 0)
Client.Load(PATH)
Client.Tick()
Expect(options, "CENTER>CENTER -1280.0,0.0", "the options window must move without the API")
_G.MannersAPI = { GetDB = function() return { global = "not a table" } end }
Client.Tick()
_G.MannersAPI = { GetDB = "not a function" }
Client.Tick()
local lone = Window("MannersCombatPromptMover", "TOP", 0, -14)
Client.Tick()
Expect(lone, "TOP>TOP -1280.0,-14.0", "a move bar without a toast must move")
Diag("MannersAnchors=2/12", "diagnostics must count the two moved windows")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")
_G.MannersAPI = nil

-- The aligned window is three monitors wide. The invisible third changes
-- sides. The prompt retains its original anchor even while clamped.
Client.Reset({ loaded = { Manners = true }, width = 7680 })
Client.LoadOffhand()
local api = Client.addon.API
local metrics = {isSpanned=true, topologyStatus="READY", paddedDualDisplay=true,
    controllerAimActive=true, screenWidth=7680, screenHeight=1440,
    gameLeft=2560, gameRight=5120, gameBottom=0, gameTop=1440,
    workspaceLeft=0, workspaceRight=2560, workspaceBottom=0, workspaceTop=1440}
api.GetViewportMetrics = function() return metrics end
api.IsEnabled = function() return true end
api.IsHUDEditing = function() return false end
Client.rect = {2560,0,5120,1440}
local placed = Prompt(1.25)
local profile = { prompt = { point="CENTER", relPoint="CENTER", x=1800, y=-200 } }
_G.MannersAPI = { GetProfile=function() return profile end }
local insets, changes = {0,0,0,0}, 0
function placed:GetClampRectInsets() assert(not Client.combat); return unpack(insets) end
function placed:SetClampRectInsets(...) assert(not Client.combat); changes=changes+1; insets={...} end
function placed:IsClampedToScreen() return true end
function placed:SetClampedToScreen() assert(not Client.combat) end
placed:SetSize(200,40)
ApplyStyle(placed,profile.prompt)
Client.Load(PATH)
Client.Tick()
assert(insets[1]==0 and insets[2]==(7680-4360-125)/1.25, "hidden right prompt projects to its ordinary span centre")
local count = changes
Client.Tick()
assert(changes==count and profile.prompt.x==1800, "stable fit must leave the profile alone")
Expect(placed,"CENTER>CENTER 1440.0,-160.0","the saved point is untouched")
Client.combat=true
metrics.workspaceLeft,metrics.workspaceRight=5120,7680
Client.Tick()
assert(changes==count,"no clamp change in combat")
Client.combat=false
Client.Tick()
assert(insets[2]==0,"visible custom prompt must be released after combat")
profile.prompt.x=-1800
ApplyStyle(placed,profile.prompt)
Client.Tick()
assert(insets[1]==-(3320-125)/1.25 and insets[2]==0,"mirror the correction on left padding")
placed:ClearAllPoints()
placed:SetPoint("CENTER",UIParent,"BOTTOMLEFT",400,400)
Client.Tick()
assert(insets[1]==0,"release when drag takes over")
ApplyStyle(placed,profile.prompt)
Client.Tick()
assert(insets[1]<0)
metrics.controllerAimActive=false
Client.Tick()
assert(insets[1]==0,"ordinary span releases padding")
metrics.controllerAimActive=true
Client.Tick()
insets={-20,0,0,0}
Client.Tick()
Client.Tick()
assert(insets[1]==-20,"do not take over another inset")
assert(next(Client.Errors())==nil)
_G.MannersAPI=nil


Client.Reset({ loaded = { Manners = true } })
Client.LoadOffhand()
local lazy = {}
function lazy:HandleSlash()
    local f = Client.Frame("MannersOptions", UIParent)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    local ledger = Client.Frame("MannersLedger", UIParent)
    ledger:SetPoint("LEFT", UIParent, "LEFT", 87, 20)
    local setup = Client.Frame("MannersFirstSetup", UIParent)           -- Commands.lua HandleSlash, FirstSetup.Open
    setup:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
end
LibStub = { GetLibrary = function() return { GetAddon = function() return lazy end } end }
Client.Load(PATH)
lazy:HandleSlash()
Expect(MannersOptions, "CENTER>CENTER -1280.0,0.0", "fit on first command before a tick")
Expect(MannersLedger, "LEFT>LEFT 87.0,20.0", "keep the custom ledger")
Expect(MannersFirstSetup, "CENTER>CENTER -1280.0,20.0", "fit the first setup on the first command before a tick")
assert(next(Client.Errors()) == nil)

print("PASS: Manners bridge (inert loads, prompt places and scale, windows fit, toast get, combat, options save, placed and dragged, ask layer and spot left alone, no API, unspanned, right half)")
