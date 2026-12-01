-- Bridges/MiniAuras/Bridge.lua: MiniAuras' named windows and healer warning follow the game
-- rectangle at their defaults; its displays named with a running number are found among UIParent's
-- children (never from a tick) at their factory anchors and follow too; other frames, displays on
-- unit frames and dragged displays are left alone; the bridge is inert when not active.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/MiniAuras/Bridge.lua"
local ID = "MiniAuras"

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

local function Diag(want, message)
    local diag = Client.Diagnostics() or ""
    assert(diag:find(want, 1, true), message .. ": expected " .. want .. ", got " .. diag)
end

-- A display placed the way MiniAuras places it: SetPoint(Point, UIParent, RelativePoint, X, Y).
local function Display(name, point, relPoint, x, y, options)
    local f = Client.Frame(name, UIParent, options)
    f:SetSize(200, 40)
    f:SetPoint(point, UIParent, relPoint, x, y)
    return f
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when MiniAuras is not loaded
Inert({}, "MiniAuras not loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { MiniAuras = true }, toc = 120107 }, "retail client")

-- 4. Active, game on the left half: CENTER and TOP delta -1280,0
Client.Reset({ loaded = { MiniAuras = true } })
Client.LoadOffhand()
-- Modules/HealerCrowdControl/Display.lua: no parent, ignores parent scale (scale 0.8: k = 1.25).
local healer = Client.Frame("MiniAurasHealerContainer", nil, { scale = 0.8, ignoreParentScale = true, shown = false })
healer:SetPoint("CENTER", UIParent, "TOP", 0, -220)
local alerts = Display("MiniAuras_Container_3", "CENTER", "TOP", 0, -150)
local kicks = Display("MiniAuras_Container_9", "CENTER", "CENTER", 0, -200)
local partyFrame = Client.Frame("CompactPartyFrameMember1", UIParent)
local onUnit = Client.Frame("MiniAuras_Container_5", UIParent)
onUnit:SetPoint("CENTER", partyFrame, "CENTER", 0, 0)
local elsewhere = Display("MiniAuras_Container_6", "CENTER", "CENTER", 40, -200)
local stranger = Display("SomeAddonBar", "CENTER", "TOP", 0, -150)
local testFrame = Display("MiniAurasTestFrame1", "CENTER", "CENTER", 0, -200)
Client.Load(PATH)
assert(Registered(), "the bridge must register when MiniAuras is loaded on Forever")
Client.Tick()
Expect(healer, "CENTER>TOP -1600.0,-220.0", "the healer warning must move to the top of the game rectangle")
Expect(alerts, "CENTER>TOP -1280.0,-150.0", "the alerts bar must move to the top of the game rectangle")
Expect(kicks, "CENTER>CENTER -1280.0,-200.0", "the enemy kick bar must move to the game rectangle")
Expect(onUnit, "CENTER>CENTER@CompactPartyFrameMember1 0.0,0.0", "a display on a unit frame must be left alone")
Expect(elsewhere, "CENTER>CENTER 40.0,-200.0", "a display away from every default must be left alone")
Expect(stranger, "CENTER>TOP 0.0,-150.0", "another addon's frame must be left alone")
Expect(testFrame, "CENTER>CENTER 0.0,-200.0", "a MiniAuras frame of another kind must be left alone")
Diag("MiniAurasAnchors=3/9 MiniAurasDisplays=2", "the two displays at defaults must be found")

-- 5. Named windows made later are picked up by the next tick; displays made later are not looked
-- for on a tick, but after a loading screen.
local config = Client.Frame("MiniAurasConfigFrame", UIParent)
config:SetSize(1000, 690)
config:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
local group = Display("MiniAurasPersonalAurag3", "CENTER", "CENTER", 0, 220, { ignoreParentScale = true })
Client.Tick()
Expect(config, "CENTER>CENTER -1280.0,0.0", "the options window made later must move on the next tick")
Expect(group, "CENTER>CENTER 0.0,220.0", "a tick must not look for new displays")
Client.Fire("PLAYER_ENTERING_WORLD")
Client.RunTimers()
Expect(group, "CENTER>CENTER -1280.0,220.0", "a personal aura group must move after a loading screen")
Diag("MiniAurasDisplays=3", "the group must be counted")

-- 8a. A starter group appearing while the options window is open is found once the window closes.
local starter = Display("MiniAurasPersonalAurag1", "CENTER", "CENTER", 0, 80)
for _ = 1, 3 do Client.Tick() end
Expect(starter, "CENTER>CENTER 0.0,80.0", "no search may run from a tick")
config:Hide()
Client.RunTimers()
Expect(starter, "CENTER>CENTER -1280.0,80.0", "a starter group must move once the options window closes")

-- 8b. Split bars: MiniAuras puts the alerts bar back at the defensives default; a refresh that is
-- not a tick takes the new default.
alerts:ClearAllPoints()
alerts:SetPoint("CENTER", UIParent, "TOP", -220, -150)
Client.Tick()
Expect(alerts, "CENTER>TOP -220.0,-150.0", "a tick alone must not follow a new default")
Client.Tick("layout")
Expect(alerts, "CENTER>TOP -1500.0,-150.0", "the alerts bar must follow its new default")
Diag("MiniAurasDisplays=4", "a display found again must not be counted twice")

-- 8c. The options window re-anchored by MiniAuras as it shows moves as it shows.
config:ClearAllPoints()
config:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
config:Show()
Expect(config, "CENTER>CENTER -1280.0,0.0", "the options window must move as it shows")

-- 6. A display dragged in test mode is left alone; unspanned puts moved frames back
group:ClearAllPoints()
group:SetPoint("CENTER", UIParent, "BOTTOMLEFT", 900, 500)
Client.Tick("layout")
Expect(group, "CENTER>BOTTOMLEFT 900.0,500.0", "a dragged personal aura group must be left alone")
Client.spanned = false
Client.Tick()
Expect(healer, "CENTER>TOP 0.0,-220.0", "unspanned must put the healer warning back")
Expect(alerts, "CENTER>TOP -220.0,-150.0", "unspanned must put the alerts bar back")
Expect(kicks, "CENTER>CENTER 0.0,-200.0", "unspanned must put the kick bar back")
Expect(group, "CENTER>BOTTOMLEFT 900.0,500.0", "unspanned must leave the dragged group alone")

-- 7. The game on the right half: CENTER and TOP delta 1280,0
Client.spanned = true
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(healer, "CENTER>TOP 1600.0,-220.0", "the healer warning must follow the game to the right half")
Expect(alerts, "CENTER>TOP 1060.0,-150.0", "the alerts bar must follow the game to the right half")
Expect(starter, "CENTER>CENTER 1280.0,80.0", "the starter group must follow the game to the right half")

-- 9. Diagnostics and errors
Diag("MiniAurasAnchors=5/11 MiniAurasDisplays=4", "diagnostics must count moved frames and displays")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: MiniAuras bridge (inert load, named windows, healer warning, display search, split bars, dragged, unspanned, right half)")
