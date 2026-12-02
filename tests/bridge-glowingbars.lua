-- Bridges/GlowingBars/Bridge.lua: inert loads, Glowing Bars' windows and the
-- shared wowkit notice moved from their default spots onto the game rectangle,
-- the notice moved again as Glowing Bars re-anchors it, and dragged windows.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/GlowingBars/Bridge.lua"
local ID = "GlowingBars"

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

-- Glowing Bars' windows, anchored as its source does.
local function Window(name)
    local f = Client.Frame(name, UIParent)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    return f
end

local WINDOWS = { "GlowingBarsOptions", "GlowingBarsAddedSpells", "GlowingBarsProfiles", "GlowingBarsLooks", "GlowingBarsMessage" }

-- notice.service.ts getSharedNotices: the unnamed shared frame in the global WowkitNotices.
local function Notices()
    local frame = Client.Frame(nil, UIParent)
    frame:SetPoint("TOP", UIParent, "TOP", 0, -180)
    WowkitNotices = { frame = frame, entries = {} }
    return frame
end

-- notice.service.ts applyLook, as each message comes.
local function Look(frame, scale, top)
    frame:SetScale(scale)
    frame:ClearAllPoints()
    frame:SetPoint("TOP", UIParent, "TOP", 0, -top / scale)
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Glowing Bars is not loaded
Inert(nil, "without Glowing Bars")

-- 3. Inert on a non-Forever client
Inert({ loaded = { GlowingBars = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active: every window and the notice move from their default spot (left half)
Client.Reset({ loaded = { GlowingBars = true } })
Client.LoadOffhand()
WowkitNotices = nil
local frames = {}
for _, name in ipairs(WINDOWS) do frames[name] = Window(name) end
local notice = Notices()
Client.Load(PATH)
assert(Listed(), "the bridge must register when Glowing Bars is loaded on Forever")
Client.Tick()
for _, name in ipairs(WINDOWS) do
    Expect(frames[name], "CENTER>CENTER -1280.0,0.0", name .. " must move to the game monitor")
end
Expect(notice, "TOP>TOP -1280.0,-180.0", "the notice must move to the game monitor's top")
Diag("GlowingBarsAnchors=6/6", "diagnostics must count six moved frames")
Diag("GlowingBarsNotice=0", "the notice hook must be in place with no refit yet")

-- 8. A new message re-anchors the notice to the default: the SetPoint hook moves it at once
Look(notice, 1, 180)
Expect(notice, "TOP>TOP -1280.0,-180.0", "a new message must stay on the game monitor without a tick")
Diag("GlowingBarsNotice=1", "diagnostics must count one refit")
Client.Tick()
Client.Tick("layout")
Look(notice, 1, 180)
Diag("GlowingBarsNotice=2", "repeated refreshes must not hook the notice twice")

-- 8. Must not touch: a notice placed by the Message Position or Size settings
Look(notice, 1.5, 180)
Expect(notice, "TOP>TOP 0.0,-120.0", "a notice at a size other than the default must be left alone")
Client.Tick()
Expect(notice, "TOP>TOP 0.0,-120.0", "a tick must leave a notice at another size alone too")
Look(notice, 1, 250)
Expect(notice, "TOP>TOP 0.0,-250.0", "a notice at another position must be left alone")
Look(notice, 1, 180)
Expect(notice, "TOP>TOP -1280.0,-180.0", "back at the default settings the notice must move again")

-- 7. The game on the right half: the moved frames follow
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(frames.GlowingBarsOptions, "CENTER>CENTER 1280.0,0.0", "the settings window must follow the game to the right half")
Expect(notice, "TOP>TOP 1280.0,-180.0", "the notice must follow the game to the right half")
Look(notice, 1, 180)
Expect(notice, "TOP>TOP 1280.0,-180.0", "a new message must land on the right half")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 6. A dragged window is left alone; unspanned puts moved frames back
local looks = frames.GlowingBarsLooks
looks:ClearAllPoints()
looks:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 200, 1000)
Client.Tick()
Expect(looks, "TOPLEFT>BOTTOMLEFT 200.0,1000.0", "a dragged window must be left alone")
Client.spanned = false
Client.Tick()
Expect(frames.GlowingBarsOptions, "CENTER>CENTER 0.0,0.0", "unspanned, the settings window must go back to its default")
Expect(notice, "TOP>TOP 0.0,-180.0", "unspanned, the notice must go back to its default")
Look(notice, 1, 180)
Expect(notice, "TOP>TOP 0.0,-180.0", "unspanned, a new message must stay at Glowing Bars' default")
Expect(looks, "TOPLEFT>BOTTOMLEFT 200.0,1000.0", "unspanned, a dragged window must stay where the player put it")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 5. Frames created after the bridge loaded are picked up by the next tick
Client.Reset({ loaded = { GlowingBars = true } })
Client.LoadOffhand()
WowkitNotices = nil
Client.Load(PATH)
Diag("GlowingBarsNotice=-", "without a notice frame there is no hook")
local message = Window("GlowingBarsMessage")
local later = Notices()
Client.Tick()
Expect(message, "CENTER>CENTER -1280.0,0.0", "a window created later must be moved by the next tick")
Expect(later, "TOP>TOP -1280.0,-180.0", "a notice created later must be moved by the next tick")
Look(later, 1, 180)
Expect(later, "TOP>TOP -1280.0,-180.0", "the hook must be installed on a notice created later")

-- 7. The game on the right half from the start
Client.Reset({ loaded = { GlowingBars = true }, rect = { 2560, 0, 5120, 1440 } })
Client.LoadOffhand()
WowkitNotices = nil
local options, profiles = Window("GlowingBarsOptions"), Window("GlowingBarsProfiles")
Client.Load(PATH)
Client.Tick()
Expect(options, "CENTER>CENTER 1280.0,0.0", "right half: the settings window must move to the game monitor")
Expect(profiles, "CENTER>CENTER 1280.0,0.0", "right half: the profiles window must move to the game monitor")

-- 9. Diagnostics and errors
Diag("GlowingBarsAnchors=2/6", "diagnostics must count two moved windows")
Diag("GlowingBarsNotice=-", "diagnostics must show no notice hook without a notice")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")
WowkitNotices = nil

print("PASS: Glowing Bars bridge")
