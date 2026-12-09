-- Bridges/MountRoutePlanner/Bridge.lua: inert loads, the unnamed windows reached through
-- MRP_API.Frames and the named update window moved from their default spots onto the game
-- rectangle, a missing or malformed MRP_API, a dragged and a restored alert popup, unspanned
-- and right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/MountRoutePlanner/Bridge.lua"
local ID = "MountRoutePlanner"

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

-- The frames MRP builds at file load, kept in MRP.Frames, which MRP_API.Frames is (MRP_API.lua).
local function Frames()
    local frames = {}
    local main = Client.Frame(nil, UIParent, { shown = false })        -- MRP_UI.lua
    main:SetPoint("CENTER")
    frames.MainFrame = main
    local warning = Client.Frame(nil, UIParent, { shown = false })     -- MRP_UI.lua
    warning:SetPoint("TOP", UIParent, "TOP", 0, -150)
    frames.WarningFrame = warning
    local alert = Client.Frame(nil, UIParent, { shown = false })       -- MRP_Alert.lua
    alert:SetPoint("TOP", UIParent, "TOP", 0, -80)
    frames.AlertFrame = alert
    MRP_API = { Frames = frames }
    return frames
end

local function Changelog(frames)                     -- MRP_Changelog.lua CreateChangelogFrame
    local f = Client.Frame(nil, UIParent, { shown = false })
    f:SetPoint("CENTER")
    frames.ChangelogFrame = f
    return f
end

local function Sources()                             -- MRP_Update.lua createSourceFrame
    local f = Client.Frame("MRPUpdateSourcesFrame", UIParent, { shown = false })
    f:SetPoint("CENTER")
    return f
end

-- MRP_Alert.lua Alert:ApplySavedPosition with MRP_Settings.alertPopup* (or the defaults).
local function ApplySaved(alert, point, relativePoint, x, y)
    alert:ClearAllPoints()
    alert:SetPoint(point, UIParent, relativePoint, x, y)
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Mount Route Planner is not loaded
MRP_API = nil
Inert(nil, "without MountRoutePlanner")

-- 3. Inert on a non-Forever client
Inert({ loaded = { MountRoutePlanner = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Without MRP_API, or with a malformed one, the get spots find nothing and raise nothing
Client.Reset({ loaded = { MountRoutePlanner = true } })
Client.LoadOffhand()
MRP_API = nil
Client.Load(PATH)
assert(Listed(), "the bridge must register when MountRoutePlanner is loaded on Forever")
Client.Tick()
Diag("MountRoutePlannerAnchors=0/5", "without MRP_API nothing is moved")
MRP_API = { Frames = "not a table" }
Client.Tick()
MRP_API = { Frames = { MainFrame = "not a frame" } }
Client.Tick()
MRP_API = "not a table"
Client.Tick()
Diag("MountRoutePlannerAnchors=0/5", "a malformed MRP_API moves nothing")
assert(next(Client.Errors()) == nil, "a missing or malformed MRP_API must raise no error")

-- 5. Active, game on the left half: CENTER and TOP delta -1280,0
local frames = Frames()
Client.Tick()
Expect(frames.MainFrame, "CENTER>CENTER -1280.0,0.0", "the route window must move to the game monitor")
Expect(frames.WarningFrame, "TOP>TOP -1280.0,-150.0", "the difficulty warning must move to the game monitor")
Expect(frames.AlertFrame, "TOP>TOP -1280.0,-80.0", "the alert popup must move to the game monitor")
Diag("MountRoutePlannerAnchors=3/5", "diagnostics must count three moved frames")

-- 6. Windows built on first use are picked up by the next tick
local changelog, sources = Changelog(frames), Sources()
Client.Tick()
Expect(changelog, "CENTER>CENTER -1280.0,0.0", "the changelog window created later must move")
Expect(sources, "CENTER>CENTER -1280.0,0.0", "the update sources window created later must move")
Diag("MountRoutePlannerAnchors=5/5", "diagnostics must count five moved frames")

-- 7. The game on the right half: CENTER and TOP delta 1280,0
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(frames.MainFrame, "CENTER>CENTER 1280.0,0.0", "the route window must follow the game to the right half")
Expect(frames.WarningFrame, "TOP>TOP 1280.0,-150.0", "the warning must follow the game to the right half")
Expect(changelog, "CENTER>CENTER 1280.0,0.0", "the changelog must follow the game to the right half")
Expect(sources, "CENTER>CENTER 1280.0,0.0", "the update window must follow the game to the right half")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 8. The alert popup put back on its defaults (Alert:Enable, the reset button) moves again;
--    a dragged one is left alone
ApplySaved(frames.AlertFrame, "TOP", "TOP", 0, -80)
Client.Tick()
Expect(frames.AlertFrame, "TOP>TOP -1280.0,-80.0", "an alert popup reset to its defaults must move again")
ApplySaved(frames.AlertFrame, "TOPLEFT", "BOTTOMLEFT", 700, 1200)
Client.Tick()
Expect(frames.AlertFrame, "TOPLEFT>BOTTOMLEFT 700.0,1200.0", "a dragged alert popup must be left alone")

-- 9. A dragged window is left alone; unspanned puts moved frames back
frames.MainFrame:ClearAllPoints()
frames.MainFrame:SetPoint("CENTER", UIParent, "CENTER", 400, 80)
Client.Tick()
Expect(frames.MainFrame, "CENTER>CENTER 400.0,80.0", "a dragged route window must be left alone")
Client.spanned = false
Client.Tick()
Expect(frames.WarningFrame, "TOP>TOP 0.0,-150.0", "unspanned, the warning must go back to its default")
Expect(changelog, "CENTER>CENTER 0.0,0.0", "unspanned, the changelog must go back to its default")
Expect(sources, "CENTER>CENTER 0.0,0.0", "unspanned, the update window must go back to its default")
Expect(frames.MainFrame, "CENTER>CENTER 400.0,80.0", "unspanned, a dragged window must stay where the player put it")
Expect(frames.AlertFrame, "TOPLEFT>BOTTOMLEFT 700.0,1200.0", "unspanned, a dragged alert popup must stay")

-- 10. The table going away after frames were moved raises nothing
Client.spanned = true
Client.Tick()
MRP_API = nil
Client.Tick()
Diag("MountRoutePlannerAnchors=1/5", "only the named update window is still seen without MRP_API")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")
MRP_API = nil

print("PASS: MountRoutePlanner bridge (inert loads, get spots, missing MRP_API, alert popup, dragged, unspanned, right half)")
