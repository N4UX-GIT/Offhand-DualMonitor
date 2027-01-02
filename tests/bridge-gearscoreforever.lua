-- Bridges/GearscoreForever/Bridge.lua: inert loads, the options window (matched against its own
-- frame.home at the window's 0.8 scale), the talents window and the bug card moved from their
-- default spots onto the game rectangle, refitted when the addon re-applies home or undocks the
-- talents window, docked and dragged windows left alone, unspanned and right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/GearscoreForever/Bridge.lua"
local ID = "GearscoreForever"
local FOLDER = "Gearscore_Forever"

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

-- Core/Skin.lua restoreHome: ClearAllPoints, then SetPoint from frame.home.
local function RestoreHome(f)
    local h = f.home
    f:ClearAllPoints()
    f:SetPoint(h[1], h[2], h[3], h[4], h[5])
end

-- Core/Skin.lua movable: home = TOP on UIParent's TOP 0,-130, restoreHome; then
-- Modules/Options.lua CreatePanel sets baseScale 0.8 and S.FitScreen scales the window and its
-- home offsets by old/new before restoreHome again.
local function Options()
    local f = Client.Frame("GearscoreForeverOptions", UIParent, { shown = false })
    f.home = { "TOP", UIParent, "TOP", 0, -130 }
    RestoreHome(f)
    local old, scale = f:GetScale(), 0.8
    f:SetScale(scale)
    f.home[4], f.home[5] = f.home[4] * old / scale, f.home[5] * old / scale
    RestoreHome(f)
    return f
end

-- Core/Skin.lua animateOpen / S.Close: each tween frame re-anchors at home y minus an offset.
local function TweenStep(f, dy)
    local h = f.home
    f:ClearAllPoints()
    f:SetPoint(h[1], h[2], h[3], h[4], h[5] - dy)
end

-- Core/Skin.lua movable OnDragStop: home becomes TOPLEFT on BOTTOMLEFT at the frame's left/top.
local function DragStop(f, left, top)
    f.home = { "TOPLEFT", UIParent, "BOTTOMLEFT", left, top }
    RestoreHome(f)
end

local function Talents()                          -- Modules/Talents.lua CreateWindow
    local f = Client.Frame("GearscoreForeverTalents", UIParent, { shown = false })
    f:SetPoint("TOP", UIParent, "TOP", 0, -104)
    return f
end

-- Modules/Talents.lua Open: docked beside InspectFrame, or back on the default when it leaves it.
local function OpenTalents(f, docked)
    f:ClearAllPoints()
    if docked then
        f:SetPoint("TOPLEFT", InspectFrame, "TOPRIGHT", 2, 0)
    else
        f:SetPoint("TOP", UIParent, "TOP", 0, -104)
    end
    f:Show()
end

local function Bug()                              -- Modules/Bug.lua CreateCard
    local f = Client.Frame("GearscoreForeverBug", UIParent, { shown = false })
    f:SetPoint("CENTER", 0, 120)
    return f
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when GearScore Forever is not loaded
Inert(nil, "without GearScore Forever")

-- 3. Inert when only an addon named like the bridge id is loaded
Inert({ loaded = { GearscoreForever = true } }, "with the bridge id as addon name")

-- 4. Inert on a non-Forever client
Inert({ loaded = { [FOLDER] = true }, toc = 120107 }, "on a non-Forever client")

-- 5. Active, game on the left half: TOP and CENTER delta -1280,0 (options window at 0.8: -1600)
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
local inspect = Client.Frame("InspectFrame", UIParent)
inspect:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 100, -100)
local talents = Talents()
local bug = Bug()
Client.Load(PATH)
assert(Listed(), "the bridge must register when GearScore Forever is loaded on Forever")
Client.Tick()
Expect(talents, "TOP>TOP -1280.0,-104.0", "the talents window must move to the game monitor")
Expect(bug, "CENTER>CENTER -1280.0,120.0", "the bug card must move to the game monitor")
Diag("GearscoreForeverAnchors=2/3", "diagnostics must count the moved talents window and bug card")

-- 6. The options window, created on first open after the bridge loaded, is picked up by the next tick
local options = Options()
Expect(options, "TOP>TOP 0.0,-162.5", "the options window must start at its rescaled home")
options:Show()
Client.Tick()
Expect(options, "TOP>TOP -1600.0,-162.5", "the options window must move to the game monitor")
assert(options.home[4] == 0 and options.home[5] == -162.5, "the bridge must not change the addon's home")
Diag("GearscoreForeverAnchors=3/3", "diagnostics must count three moved windows")

-- 7. The close tween runs from home (left on the seam), then OnHide restores home: refitted at once
TweenStep(options, 2.5)
Expect(options, "TOP>TOP 0.0,-165.0", "a tween frame off home is not the default and is left alone")
TweenStep(options, 5)
options:Hide()
RestoreHome(options)
Expect(options, "TOP>TOP -1600.0,-162.5", "the options window must be refitted when OnHide restores home")

-- 8. The open tween's last frame is home itself: refitted at once
options:Show()
TweenStep(options, 8)
TweenStep(options, 0)
Expect(options, "TOP>TOP -1600.0,-162.5", "the options window must be refitted when the open tween ends")

-- 9. OnDragStart restores home (refitted, no jump), OnDragStop replaces home: left alone from then on
RestoreHome(options)
Expect(options, "TOP>TOP -1600.0,-162.5", "OnDragStart's restoreHome must keep the fitted spot")
DragStop(options, 700, 1200)
Expect(options, "TOPLEFT>BOTTOMLEFT 700.0,1200.0", "a dragged options window must be left alone")
Client.Tick()
Expect(options, "TOPLEFT>BOTTOMLEFT 700.0,1200.0", "a dragged options window must not be pulled back by a tick")
RestoreHome(options)
Expect(options, "TOPLEFT>BOTTOMLEFT 700.0,1200.0", "a dragged options window must stay after restoreHome")

-- 10. Docked beside InspectFrame the talents window is left alone; undocked it is refitted at once
OpenTalents(talents, true)
Expect(talents, "TOPLEFT>TOPRIGHT@InspectFrame 2.0,0.0", "a docked talents window must stay beside the inspect window")
Client.Tick()
Expect(talents, "TOPLEFT>TOPRIGHT@InspectFrame 2.0,0.0", "a docked talents window must not be pulled back by a tick")
OpenTalents(talents, false)
Expect(talents, "TOP>TOP -1280.0,-104.0", "an undocked talents window must be refitted to the game monitor")

-- 11. The game on the right half: delta 1280,0
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(talents, "TOP>TOP 1280.0,-104.0", "the talents window must follow the game to the right half")
Expect(bug, "CENTER>CENTER 1280.0,120.0", "the bug card must follow the game to the right half")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 12. A dragged talents window is left alone; unspanned puts moved windows back
talents:ClearAllPoints()
talents:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 400, 900)
Client.Tick()
Expect(talents, "TOPLEFT>BOTTOMLEFT 400.0,900.0", "a dragged talents window must be left alone")
Client.spanned = false
Client.Tick()
Expect(bug, "CENTER>CENTER 0.0,120.0", "unspanned, the bug card must go back to its default")
Expect(talents, "TOPLEFT>BOTTOMLEFT 400.0,900.0", "unspanned, a dragged talents window must stay where the player put it")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 13. Unspanned, a fitted options window goes back to its home
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
options = Options()
Client.Load(PATH)
Client.Tick()
Expect(options, "TOP>TOP -1600.0,-162.5", "the options window must move to the game monitor")
Client.spanned = false
Client.Tick()
Expect(options, "TOP>TOP 0.0,-162.5", "unspanned, the options window must go back to its home")

-- 14. Diagnostics and errors
Diag("GearscoreForeverAnchors=0/3", "diagnostics must count no moved windows")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: GearscoreForever bridge (inert loads, windows fit, home refit, docked, dragged, unspanned, right half)")
