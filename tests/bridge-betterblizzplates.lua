-- Bridges/BetterBlizzPlates/Bridge.lua: BetterBlizzPlates' intro and option windows follow the game
-- rectangle while they are at its defaults; the intro pair, the news window and dragged windows are
-- left alone; the bridge is inert when not active.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/BetterBlizzPlates/Bridge.lua"
local ID = "BetterBlizzPlates"

local OPTION_WINDOWS = {
    "NPC_EditFrame", "BBPSmallPetsOptionsFrame", "BBPLevelTextOptionsFrame", "BBPLevelEliteIconOptionsFrame",
    "BBPThreatColorRoleFrame", "BBPCastBarTextOptionsFrame", "BBPAuraTimerColorOptionsFrame", "ClassOptionsFrame",
    "BBPGuildNameOptionsFrame", "BBPNpcTitleOptionsFrame", "BBPFriendIndicatorOptionsFrame",
    "BBPNameplateShadowOptionsFrame",
}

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

-- forever/gui.lua: CreateFrame(..., UIParent, "DefaultPanelFlatTemplate") then SetPoint("CENTER").
local function OptionWindow(name)
    local f = Client.Frame(name, UIParent, { shown = false })
    f:SetSize(200, 200)
    f:SetPoint("CENTER")
    return f
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when BetterBlizzPlates is not loaded
Inert({}, "BetterBlizzPlates not loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { BetterBlizzPlates = true }, toc = 120107 }, "retail client")

-- 4. Active, game on the left half: CENTER delta -1280,0
Client.Reset({ loaded = { BetterBlizzPlates = true } })
Client.LoadOffhand()
local intro = Client.Frame("BBPIntro", UIParent)
intro:SetSize(470, 550)
intro:SetPoint("CENTER", UIParent, "CENTER", 0, 45)
local windows = {}
for i = 1, 6 do windows[i] = OptionWindow(OPTION_WINDOWS[i]) end
local news = Client.Frame("BBPUpdate", UIParent)   -- forever/BetterBlizzPlates.lua: 20% of 1440 below the top
news:SetPoint("TOP", UIParent, "TOP", 0, -288)
Client.Load(PATH)
assert(Registered(), "the bridge must register when BetterBlizzPlates is loaded on Forever")
Client.Tick()
Expect(intro, "CENTER>CENTER -1280.0,45.0", "the intro window must move to the game rectangle")
for i = 1, 6 do
    Expect(windows[i], "CENTER>CENTER -1280.0,0.0", OPTION_WINDOWS[i] .. " must move to the game rectangle")
end
Expect(news, "TOP>TOP 0.0,-288.0", "the news window must be left alone")

-- 5. Windows created after the bridge loaded are picked up by the next tick
for i = 7, #OPTION_WINDOWS do windows[i] = OptionWindow(OPTION_WINDOWS[i]) end
Client.Tick()
for i = 7, #OPTION_WINDOWS do
    Expect(windows[i], "CENTER>CENTER -1280.0,0.0", OPTION_WINDOWS[i] .. " created later must move on the next tick")
end
assert(Client.Diagnostics():find("BetterBlizzPlatesAnchors=13/13", 1, true),
    "diagnostics must count every moved window, got " .. tostring(Client.Diagnostics()))

-- 8. The intro re-opened next to BetterBlizzFrames' intro (CENTER 240,45) is left alone, and
-- moves again once it is back at its own default.
intro:ClearAllPoints()
intro:SetPoint("CENTER", UIParent, "CENTER", 240, 45)
Client.Tick()
Expect(intro, "CENTER>CENTER 240.0,45.0", "the intro beside BetterBlizzFrames' intro must be left alone")
intro:Hide()
intro:ClearAllPoints()
intro:SetPoint("CENTER", UIParent, "CENTER", 0, 45)
intro:Show()
Expect(intro, "CENTER>CENTER -1280.0,45.0", "the intro back at its default must move as it shows")

-- 6. Dragged windows are left alone; unspanned puts moved windows back
windows[1]:ClearAllPoints()
windows[1]:SetPoint("CENTER", UIParent, "CENTER", -500, 120)
Client.Tick()
Expect(windows[1], "CENTER>CENTER -500.0,120.0", "a window the player dragged must be left alone")
Client.spanned = false
Client.Tick()
Expect(intro, "CENTER>CENTER 0.0,45.0", "unspanned must put the intro back")
Expect(windows[2], "CENTER>CENTER 0.0,0.0", "unspanned must put an option window back")
Expect(windows[1], "CENTER>CENTER -500.0,120.0", "unspanned must leave the dragged window alone")

-- 7. The game on the right half: CENTER delta 1280,0
Client.spanned = true
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(intro, "CENTER>CENTER 1280.0,45.0", "the intro must follow the game to the right half")
Expect(windows[12], "CENTER>CENTER 1280.0,0.0", "an option window must follow the game to the right half")
Expect(news, "TOP>TOP 0.0,-288.0", "the news window must still be left alone")

-- 9. Diagnostics and errors
local diag = Client.Diagnostics()
assert(type(diag) == "string" and diag:find("BetterBlizzPlatesAnchors=12/13", 1, true),
    "diagnostics must show BetterBlizzPlatesAnchors=12/13, got " .. tostring(diag))
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: BetterBlizzPlates bridge (inert load, intro and option windows fit, late windows, intro pair, dragged, unspanned, right half)")
