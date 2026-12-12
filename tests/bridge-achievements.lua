-- Bridges/Achievements/Bridge.lua: inert loads, the debug log and update sources window moved
-- from their default spots onto the game rectangle, the tracker list's fallback spot refitted
-- as the addon re-anchors it, the tracker list under a tracker left alone, dragged, unspanned
-- and right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/Achievements/Bridge.lua"
local ID = "Achievements"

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

local function DebugLog()                            -- Achievements.lua
    local f = Client.Frame("AchievementsDebugLogFrame", UIParent, { shown = false })
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    return f
end

local function Sources()                             -- AchievementsUpdate.lua CreateSourceFrame
    local f = Client.Frame("AchievementsUpdateSourcesFrame", UIParent, { shown = false })
    f:SetPoint("CENTER")
    return f
end

local function Watch()                               -- AchievementsWatchFrame.lua EnsureAchievementWatchFrame
    local f = Client.Frame("AchievementsWatchFrame", UIParent, { shown = false })
    return f
end

-- AchievementsWatchFrame.lua AnchorAchievementWatchFrame: under the first shown tracker, else the
-- top-right corner of UIParent.
local function Anchor(frame, tracker)
    frame:ClearAllPoints()
    if tracker then
        frame:SetPoint("TOPRIGHT", tracker, "BOTTOMRIGHT", -8, -8)
        return
    end
    frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -80, -260)
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Achievements is not loaded
Inert(nil, "without Achievements")

-- 3. Inert on a non-Forever client
Inert({ loaded = { Achievements = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active, game on the left half: CENTER delta -1280,0; TOPRIGHT delta -2560,0
Client.Reset({ loaded = { Achievements = true } })
Client.LoadOffhand()
local debugLog, watch = DebugLog(), Watch()
Anchor(watch)
Client.Load(PATH)
assert(Listed(), "the bridge must register when Achievements is loaded on Forever")
Client.Tick()
Expect(debugLog, "CENTER>CENTER -1280.0,0.0", "the debug log must move to the game monitor")
Expect(watch, "TOPRIGHT>TOPRIGHT -2640.0,-260.0", "the fallback tracker list must move to the game's top-right")
Diag("AchievementsAnchors=2/3", "diagnostics must count two moved frames")

-- 5. A window built on first use is picked up by the next tick
local sources = Sources()
Client.Tick()
Expect(sources, "CENTER>CENTER -1280.0,0.0", "the update sources window created later must move")

-- 6. The addon re-anchors the tracker list on every update: refitted at once, without a tick
Anchor(watch)
Expect(watch, "TOPRIGHT>TOPRIGHT -2640.0,-260.0", "a re-anchored fallback list must stay on the game monitor")
watch:Show()
Anchor(watch)
Expect(watch, "TOPRIGHT>TOPRIGHT -2640.0,-260.0", "a shown, re-anchored list must stay on the game monitor")

-- 7. Under a shown tracker the list is left alone, and refitted again when it falls back
local tracker = Client.Frame("ObjectiveTrackerFrame", UIParent)
Anchor(watch, tracker)
Expect(watch, "TOPRIGHT>BOTTOMRIGHT@ObjectiveTrackerFrame -8.0,-8.0", "a list under the tracker must be left alone")
Client.Tick()
Expect(watch, "TOPRIGHT>BOTTOMRIGHT@ObjectiveTrackerFrame -8.0,-8.0", "a tick must leave the list under the tracker")
Anchor(watch)
Expect(watch, "TOPRIGHT>TOPRIGHT -2640.0,-260.0", "a list falling back again must move at once")

-- 8. The game on the right half: CENTER delta 1280,0; TOPRIGHT delta 0,0
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(debugLog, "CENTER>CENTER 1280.0,0.0", "the debug log must follow the game to the right half")
Expect(sources, "CENTER>CENTER 1280.0,0.0", "the update window must follow the game to the right half")
Expect(watch, "TOPRIGHT>TOPRIGHT -80.0,-260.0", "on the right half the game's top-right is the screen's")
Anchor(watch)
Expect(watch, "TOPRIGHT>TOPRIGHT -80.0,-260.0", "a re-anchored list on the right half must stay at its default")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()
Expect(watch, "TOPRIGHT>TOPRIGHT -2640.0,-260.0", "back on the left half the list must move again")

-- 9. A dragged window is left alone; unspanned puts moved frames back
debugLog:ClearAllPoints()
debugLog:SetPoint("CENTER", UIParent, "CENTER", 400, 80)
Client.Tick()
Expect(debugLog, "CENTER>CENTER 400.0,80.0", "a dragged debug log must be left alone")
Client.spanned = false
Client.Tick()
Expect(sources, "CENTER>CENTER 0.0,0.0", "unspanned, the update window must go back to its default")
Expect(watch, "TOPRIGHT>TOPRIGHT -80.0,-260.0", "unspanned, the list must go back to its default")
Anchor(watch)
Expect(watch, "TOPRIGHT>TOPRIGHT -80.0,-260.0", "unspanned, a re-anchored list must stay at its default")
Expect(debugLog, "CENTER>CENTER 400.0,80.0", "unspanned, a dragged window must stay where the player put it")

-- 10. Diagnostics and errors
Diag("AchievementsAnchors=0/3", "diagnostics must count no moved frames")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: Achievements bridge (inert loads, windows fit, tracker list refit, dragged, unspanned, right half)")
