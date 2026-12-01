-- Bridges/BigWigs/Bridge.lua: inert loads, the one search for BigWigs' unnamed
-- plugin anchors when BigWigs_Plugins loads (never from a tick), the anchors
-- moved from their default spots onto the game rectangle, dragged anchors,
-- anchors on a custom parent, look-alike frames and the unspanned release.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/BigWigs/Bridge.lua"
local ID = "BigWigs"
local FOLDER = "BigWigs"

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

local function Level(f, level)
    f.GetFrameLevel = function() return level end
    return f
end

-- BigWigs_Plugins' anchors, made and placed as the plugins' files do.
local function Plugins()
    local p = {}
    p.barsNormal = Level(CreateFrame("Frame", nil, UIParent), 10)          -- Bars.lua createAnchor
    p.barsNormal.bars, p.barsNormal.RefixPosition = {}, function() end
    p.barsNormal:SetPoint("CENTER", "UIParent", "CENTER", 450, 200)
    p.barsEmph = Level(CreateFrame("Frame", nil, UIParent), 15)
    p.barsEmph.bars, p.barsEmph.RefixPosition = {}, function() end
    p.barsEmph:SetPoint("CENTER", "UIParent", "CENTER", 0, -100)
    p.msgNormal = Level(CreateFrame("Frame", nil, UIParent), 5)            -- Messages.lua createAnchor
    p.msgNormal.position, p.msgNormal.RefixPosition = "normalPosition", function() end
    p.msgNormal:SetPoint("BOTTOM", UIParent, "TOP", 0, -262)
    p.msgEmph = Level(CreateFrame("Frame", nil, UIParent), 5)
    p.msgEmph.position, p.msgEmph.RefixPosition = "emphPosition", function() end
    p.msgEmph:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    p.countdown = Level(CreateFrame("Frame", nil, UIParent), 20)           -- Countdown.lua countdownAnchor
    p.countdown.RefixPosition = function() end
    p.countdown:SetPoint("TOP", UIParent, "TOP", 0, -300)
    p.countdownFrame = Level(CreateFrame("Frame", nil, UIParent), 20)      -- Countdown.lua countdownFrame
    p.countdownFrame:SetPoint("CENTER", p.countdown, "CENTER")
    p.infoBox = Level(CreateFrame("Frame", nil, UIParent), 130)            -- InfoBox.lua display
    p.infoBox.display2, p.infoBox.headerFrame, p.infoBox.text = {}, {}, {}
    p.infoBox:SetPoint("CENTER", UIParent, "CENTER", -450, -40)
    -- look-alikes that must not be taken
    p.otherBars = Level(CreateFrame("Frame", nil, UIParent), 12)
    p.otherBars.bars, p.otherBars.RefixPosition = {}, function() end
    p.otherBars:SetPoint("CENTER", UIParent, "CENTER", 450, 200)
    p.named = Level(CreateFrame("Frame", "SomeAddonAnchor", UIParent), 20)
    p.named.RefixPosition = function() end
    p.named:SetPoint("TOP", UIParent, "TOP", 0, -300)
    return p
end

local LEFT = {
    barsNormal = "CENTER>CENTER -830.0,200.0", barsEmph = "CENTER>CENTER -1280.0,-100.0",
    msgNormal = "BOTTOM>TOP -1280.0,-262.0", msgEmph = "CENTER>CENTER -1280.0,0.0",
    countdown = "TOP>TOP -1280.0,-300.0", infoBox = "CENTER>CENTER -1730.0,-40.0",
}

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when BigWigs is not loaded
Inert(nil, "without BigWigs")

-- 3. Inert on a non-Forever client
Inert({ loaded = { [FOLDER] = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active, plugins not loaded yet: the bridge waits for BigWigs_Plugins
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
Client.Load(PATH)
assert(Listed(), "the bridge must register when BigWigs is loaded on Forever")
local addons = Client.addon.Bridges:Get(ID).addons
assert(type(addons) == "table" and #addons == 1 and addons[1] == "BigWigs_Plugins", "the bridge must cover the BigWigs_Plugins folder")
Diag("BigWigsFound=-", "nothing is searched before the plugins load")

-- 5. Anchors made after the bridge loaded: never searched from a tick, found once the plugins load
local p = Plugins()
Client.loaded.BigWigs_Plugins = true
Client.Tick()
Client.Tick("layout")
Expect(p.barsNormal, "CENTER>CENTER 450.0,200.0", "a tick must not search UIParent's children")
Diag("BigWigsFound=-", "no search from a refresh")
Client.Fire("ADDON_LOADED", "SomeOtherAddon")
Client.RunTimers()
Diag("BigWigsFound=-", "another addon's ADDON_LOADED must not start the search")
Client.Fire("ADDON_LOADED", "BigWigs_Plugins")
Client.RunTimers()
for key, want in pairs(LEFT) do
    Expect(p[key], want, key .. " must move to the game monitor")
end
Diag("BigWigsAnchors=6/6", "diagnostics must count six moved anchors")
Diag("BigWigsFound=6", "diagnostics must count six found anchors")

-- 8. Look-alikes are left alone; the countdown numbers hang on their anchor
Expect(p.otherBars, "CENTER>CENTER 450.0,200.0", "a frame with bars at another level must be left alone")
Expect(p.named, "TOP>TOP 0.0,-300.0", "a named frame must be left alone")
Expect(p.countdownFrame, "CENTER>CENTER@unnamed 0.0,0.0", "the countdown numbers must stay on their anchor")

-- 5. An anchor BigWigs puts back at its default (RefixPosition) is refitted by the next tick
p.msgEmph:ClearAllPoints()
p.msgEmph:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
Client.Tick()
Expect(p.msgEmph, LEFT.msgEmph, "an anchor reset to its default must be refitted by the next tick")

-- 6. A dragged anchor and an anchor on a custom parent are left alone
p.barsNormal:ClearAllPoints()
p.barsNormal:SetPoint("CENTER", UIParent, "CENTER", 100, 100)
local custom = Client.Frame("MyBarHolder", UIParent)
p.barsEmph:ClearAllPoints()
p.barsEmph:SetPoint("CENTER", "MyBarHolder", "CENTER", 0, -100)
Client.Tick()
Expect(p.barsNormal, "CENTER>CENTER 100.0,100.0", "a dragged bar anchor must be left alone")
Expect(p.barsEmph, "CENTER>CENTER@MyBarHolder 0.0,-100.0", "an anchor on a custom parent must be left alone")
assert(custom:GetNumPoints() == 0, "the custom parent must not be touched")

-- 6. Unspanned: moved anchors go back to BigWigs' defaults
Client.spanned = false
Client.Tick()
Expect(p.msgNormal, "BOTTOM>TOP 0.0,-262.0", "unspanned, the message anchor must return to its default")
Expect(p.countdown, "TOP>TOP 0.0,-300.0", "unspanned, the countdown anchor must return to its default")
Expect(p.infoBox, "CENTER>CENTER -450.0,-40.0", "unspanned, the info box must return to its default")
Expect(p.barsNormal, "CENTER>CENTER 100.0,100.0", "unspanned, the dragged anchor stays where the player put it")
Client.spanned = true
Client.Tick()
Expect(p.infoBox, LEFT.infoBox, "spanned again, the info box must move again")

-- 7. Game on the right half, plugins already loaded when the bridge loads (searched at once)
Client.Reset({ loaded = { [FOLDER] = true, BigWigs_Plugins = true }, rect = { 2560, 0, 5120, 1440 } })
Client.LoadOffhand()
local r = Plugins()
Client.Load(PATH)
Diag("BigWigsFound=6", "with the plugins loaded the bridge must search at load")
Expect(r.barsNormal, "CENTER>CENTER 1730.0,200.0", "right half: the normal bar anchor must move right")
Expect(r.msgNormal, "BOTTOM>TOP 1280.0,-262.0", "right half: the message anchor must move right")
Expect(r.infoBox, "CENTER>CENTER 830.0,-40.0", "right half: the info box must move right")
Client.Fire("ADDON_LOADED", "BigWigs_Plugins")
Client.RunTimers()
Diag("BigWigsFound=6", "a search already done is not repeated")

-- 9. Diagnostics and errors
Diag("BigWigsAnchors=6/6", "right half: six anchors moved")
assert(next(Client.Errors()) == nil, "the bridge must not record an error")

print("PASS: BigWigs bridge (inert, one search on plugin load, anchors, look-alikes, dragged, custom parent, unspanned, right half)")
