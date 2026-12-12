-- Bridges/Guidelime/Bridge.lua: inert loads, the guide window, the arrow and the movable ongoing
-- steps window moved from their default spots onto the game rectangle, the ongoing window
-- refitted when the addon re-anchors it, the floored and raw saved offsets of a click put back,
-- combat, the pinned ongoing window, dragged and saved spots left alone, the saved variable
-- absent, unspanned and right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/Guidelime/Bridge.lua"
local ID = "Guidelime"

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

local function Near(a, b) return type(a) == "number" and math.abs(a - b) < 0.01 end

-- Guidelime.lua defaultOptionsChar.
local function Data()
    _G.GuidelimeDataChar = { mainFrameX = 0, mainFrameY = 0, mainFrameRelative = "RIGHT",
        arrowX = 0, arrowY = -20, arrowRelative = "TOP", pinOngoingSteps = "ABOVE" }
    return _G.GuidelimeDataChar
end

-- MainWindow.lua MW.showMainFrame: unnamed frame published as _G.GuidelimeWindow, anchored from
-- the saved values. It holds secure buttons (ActionButtons.lua), so it is protected.
local function Window(d, scale)
    local f = Client.Frame(nil, UIParent, { protected = true, scale = scale or 1 })
    _G.GuidelimeWindow = f
    f:SetPoint(d.mainFrameRelative, UIParent, d.mainFrameRelative, d.mainFrameX, d.mainFrameY)
    return f
end

-- MainWindow.lua: created hidden; MW.updateMainFrame anchors it by pinOngoingSteps.
local function Ongoing()
    local f = Client.Frame(nil, UIParent, { shown = false })
    _G.GuidelimeOngoingWindow = f
    return f
end

local function Update(f, d, main)
    f:ClearAllPoints()
    if d.pinOngoingSteps == "ABOVE" then
        f:SetPoint("BOTTOMLEFT", main, "TOPLEFT")
    else
        f:SetPoint(d.ongoingFrameRelative, UIParent, d.ongoingFrameRelative, d.ongoingFrameX, d.ongoingFrameY)
    end
    f:Show()
end

-- Map.lua: the arrow, created with the first waypoint.
local function Arrow(d)
    local f = Client.Frame(nil, UIParent)
    _G.GuidelimeArrow = f
    f:SetPoint(d.arrowRelative, UIParent, d.arrowRelative, d.arrowX, d.arrowY)
    return f
end

-- MainWindow.lua saveFramePosition, from onMouseUp (a plain left click included).
local function Click(f, d, main)
    local _, _, rel, x, y = f:GetPoint()
    x, y = math.floor(x), math.floor(y)
    if f == main then
        if rel ~= d.mainFrameRelative or x ~= d.mainFrameX or y ~= d.mainFrameY then
            d.mainFrameRelative, d.mainFrameX, d.mainFrameY = rel, x, y
        end
    elseif d.pinOngoingSteps == "MOVABLE" then
        d.ongoingFrameX, d.ongoingFrameY, d.ongoingFrameRelative = x, y, rel
    end
end

-- Map.lua arrow OnMouseUp: the raw offsets.
local function ArrowUp(f, d)
    local _
    _, _, d.arrowRelative, d.arrowX, d.arrowY = f:GetPoint()
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Guidelime is not loaded
Inert(nil, "without Guidelime")

-- 3. Inert on a non-Forever client
Inert({ loaded = { Guidelime = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active, game on the left half: RIGHT delta -2560 (at scale 0.9 -2844.4), TOP and CENTER -1280
Client.Reset({ loaded = { Guidelime = true } })
Client.LoadOffhand()
local d = Data()
local main = Window(d, 0.9)
local ongoing = Ongoing()
Client.Load(PATH)
assert(Listed(), "the bridge must register when Guidelime is loaded on Forever")
Client.Tick()
Expect(main, "RIGHT>RIGHT -2844.4,0.0", "the guide window must move to the game monitor")
assert(main.hooks.OnShow == nil, "the protected guide window must get no OnShow hook")
Diag("GuidelimeAnchors=1/3", "diagnostics must count the moved guide window")

-- 5. The arrow, created after load with the first waypoint, is picked up by the next tick
local arrow = Arrow(d)
Client.Tick()
Expect(arrow, "TOP>TOP -1280.0,-20.0", "the arrow created later must move to the game monitor")

-- 6. The ongoing window pinned above the guide window is left alone
Update(ongoing, d, main)
Client.Tick()
Expect(ongoing, "BOTTOMLEFT>TOPLEFT@unnamed 0.0,0.0", "the pinned ongoing window must be left alone")

-- 7. Movable mode (Options.lua: CENTER 0,0): refitted at once on every update
d.pinOngoingSteps = "MOVABLE"
d.ongoingFrameRelative, d.ongoingFrameX, d.ongoingFrameY = "CENTER", 0, 0
Update(ongoing, d, main)
Expect(ongoing, "CENTER>CENTER -1280.0,0.0", "the movable ongoing window must be refitted as soon as it is anchored")
Diag("GuidelimeAnchors=3/3", "diagnostics must count three moved windows")

-- 8. A click stores floor(offsets) of the moved guide window: the next refresh puts the default back
Click(main, d, main)
assert(d.mainFrameX == math.floor(-2560 / 0.9), "the click must have stored the floored moved offsets")
Client.Tick()
assert(d.mainFrameX == 0 and d.mainFrameY == 0 and d.mainFrameRelative == "RIGHT",
    "the guide window's saved offsets must go back to the default 0,0")
Expect(main, "RIGHT>RIGHT -2844.4,0.0", "the guide window must stay on the game monitor after the click")

-- 9. The arrow's mouse-up stores the raw moved offsets: put back to 0,-20
ArrowUp(arrow, d)
assert(Near(d.arrowX, -1280), "the mouse-up must have stored the moved arrow offsets")
Client.Tick()
assert(d.arrowX == 0 and d.arrowY == -20 and d.arrowRelative == "TOP", "the arrow's saved offsets must go back to 0,-20")
Expect(arrow, "TOP>TOP -1280.0,-20.0", "the arrow must stay on the game monitor after the mouse-up")

-- 10. A click on the movable ongoing window: put back, and the next update is refitted at once
Click(ongoing, d, main)
assert(d.ongoingFrameX == -1280, "the click must have stored the moved ongoing offsets")
Client.Tick()
assert(d.ongoingFrameX == 0 and d.ongoingFrameY == 0, "the ongoing window's saved offsets must go back to 0,0")
Update(ongoing, d, main)
Expect(ongoing, "CENTER>CENTER -1280.0,0.0", "the ongoing window must be refitted after an update from the saved default")

-- 11. In combat the protected guide window waits; the others follow at once
Client.combat = true
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(main, "RIGHT>RIGHT -2844.4,0.0", "the protected guide window must not move in combat")
Expect(arrow, "TOP>TOP 1280.0,-20.0", "the arrow must follow the game to the right half")
Expect(ongoing, "CENTER>CENTER 1280.0,0.0", "the ongoing window must follow the game to the right half")
Client.combat = false
Client.Tick()
Expect(main, "RIGHT>RIGHT 0.0,0.0", "on the right half the guide window is at the addon's own spot after combat")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()
Expect(main, "RIGHT>RIGHT -2844.4,0.0", "the guide window must follow the game back to the left half")

-- 12. Unspanned puts moved windows back
Client.spanned = false
Client.Tick()
Expect(main, "RIGHT>RIGHT 0.0,0.0", "unspanned, the guide window must go back to its default")
Expect(arrow, "TOP>TOP 0.0,-20.0", "unspanned, the arrow must go back to its default")
Expect(ongoing, "CENTER>CENTER 0.0,0.0", "unspanned, the ongoing window must go back to its default")
Client.spanned = true
Client.Tick()

-- 13. A dragged arrow and its saved offsets are left alone
arrow:ClearAllPoints()
arrow:SetPoint("TOP", UIParent, "TOP", -900, -300)
ArrowUp(arrow, d)
Client.Tick()
Expect(arrow, "TOP>TOP -900.0,-300.0", "a dragged arrow must be left alone")
assert(d.arrowX == -900 and d.arrowY == -300, "the player's arrow offsets must not be touched")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 14. A guide window restored from saved offsets is not touched
Client.Reset({ loaded = { Guidelime = true } })
Client.LoadOffhand()
d = Data()
d.mainFrameRelative, d.mainFrameX, d.mainFrameY = "TOPLEFT", 300, -200
main = Window(d)
Client.Load(PATH)
Client.Tick()
Click(main, d, main)
Client.Tick()
Expect(main, "TOPLEFT>TOPLEFT 300.0,-200.0", "a saved guide window spot must be left alone")
assert(d.mainFrameX == 300 and d.mainFrameY == -200, "saved offsets must not be touched")
Diag("GuidelimeAnchors=0/3", "diagnostics must count no moved windows")

-- 15. Without GuidelimeDataChar the saved accessors do nothing and raise nothing
Client.Reset({ loaded = { Guidelime = true } })
Client.LoadOffhand()
d = Data()
main = Window(d)
_G.GuidelimeDataChar = nil
Client.Load(PATH)
Client.Tick()
Expect(main, "RIGHT>RIGHT -2560.0,0.0", "without the saved variable the guide window must still move")
_G.GuidelimeDataChar = "not a table"
Client.Tick()
Expect(main, "RIGHT>RIGHT -2560.0,0.0", "a malformed saved variable must not disturb the guide window")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")
_G.GuidelimeDataChar = nil

-- 16. On a bottom-aligned span, a late-created guide may extend above the game
-- before the first bridge tick. Popup recovery must leave its RIGHT anchor intact.
Client.Reset({ loaded = { Guidelime = true }, width = 4000, height = 2560, rect = {1440, 0, 4000, 1440} })
Client.LoadOffhand()
Client.Load("Core/HUDCompatibility.lua")
_G.GuidelimeWindow = nil
Client.Load(PATH)
local preserve = Client.addon.HUDCompatibility.ShouldPreservePopupPosition
local guide = Client.Frame(nil, UIParent)
guide:SetSize(420, 500)
guide:SetPoint("RIGHT", UIParent, "RIGHT", 0, 0)
assert(not preserve(guide, nil, true), "unrelated anonymous windows must remain eligible for popup recovery")
_G.GuidelimeWindow = guide
assert(preserve(guide, nil, true), "popup recovery must yield to the published Guidelime window before the bridge tick")
d = Data()
arrow = Arrow(d)
assert(preserve(arrow, nil, true), "popup recovery must leave the newly created TOP arrow to Guidelime")
Client.Tick()
Expect(guide, "RIGHT>RIGHT 0.0,-560.0", "the guide must stay at the right edge on a bottom-aligned span")
Expect(arrow, "TOP>TOP 720.0,-1140.0", "the arrow must remain at the top of Mainhand")
assert(d.arrowRelative == "TOP" and d.arrowX == 0 and d.arrowY == -20, "arrow offsets must remain unchanged")
_G.GuidelimeArrow = nil
assert(not preserve(arrow, nil, true), "the rule must release an obsolete arrow")
_G.GuidelimeWindow = nil
assert(not preserve(guide, nil, true), "the rule must release an obsolete guide window")

print("PASS: Guidelime bridge (inert loads, windows fit, refit, floored and raw saves, combat, pinned, dragged, saved spot, no saved variable, unspanned, right half, popup recovery)")
