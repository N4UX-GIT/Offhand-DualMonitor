-- Bridges/CooldownManagerCentered/Bridge.lua: the custom trackers and buff containers follow the
-- game rectangle while they are at the addon's defaults; dragged or anchored ones are left alone, a
-- secure tracker waits for combat to end, and the bridge is inert when not active.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/CooldownManagerCentered/Bridge.lua"
local ID = "CooldownManagerCentered"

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

-- core/uiCore.lua ApplyFramePosition: SetPoint(config.point, UIParent, config.point, config.x, config.y).
local function Viewer(name, y, options)
    local f = Client.Frame(name, UIParent, options)
    f:SetSize(40, 40)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, y)
    return f
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Cooldown Manager Centered is not loaded
Inert({}, "Cooldown Manager Centered not loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { CooldownManagerCentered = true }, toc = 120107 }, "retail client")

-- 4. Active, game on the left half: CENTER delta -1280,0
Client.Reset({ loaded = { CooldownManagerCentered = true } })
Client.LoadOffhand()
local tracker1 = Viewer("CMCTracker1", 200)
local buffs1 = Viewer("CMCBuffContainer1", -150)
local scaled = Viewer("CMCBuffContainer10", -150, { scale = 0.5 })   -- config.scale 0.5: k = 2
Client.Load(PATH)
assert(Registered(), "the bridge must register when Cooldown Manager Centered is loaded on Forever")
Client.Tick()
Expect(tracker1, "CENTER>CENTER -1280.0,200.0", "the first tracker must move to the game rectangle")
Expect(buffs1, "CENTER>CENTER -1280.0,-150.0", "the first buff container must move to the game rectangle")
Expect(scaled, "CENTER>CENTER -2560.0,-150.0", "a scaled buff container must move in its own units")

-- 5. A tracker created after the bridge loaded is picked up by the next tick
local tracker2 = Viewer("CMCTracker2", 200)
Client.Tick()
Expect(tracker2, "CENTER>CENTER -1280.0,200.0", "a tracker created later must move on the next tick")

-- 8a. A secure tracker waits for combat to end and gets no OnShow hook
local secure = Viewer("CMCTracker10", 200, { protected = true })
Client.combat = true
Client.Tick()
Expect(secure, "CENTER>CENTER 0.0,200.0", "a secure tracker must not move in combat")
Client.combat = false
Client.Tick()
Expect(secure, "CENTER>CENTER -1280.0,200.0", "a secure tracker must move after combat")
assert(secure.hooks.OnShow == nil, "a secure tracker must get no OnShow hook")

-- 8b. A container tied to another frame (the addon's anchoring) is left alone
local essential = Client.Frame("EssentialCooldownViewer", UIParent)
local buffs2 = Client.Frame("CMCBuffContainer2", UIParent)
buffs2:SetPoint("TOP", essential, "BOTTOM", 0, -4)
Client.Tick()
Expect(buffs2, "TOP>BOTTOM@EssentialCooldownViewer 0.0,-4.0", "an anchored container must be left alone")

-- 8c. Edit Mode's layout callback puts a tracker back at its saved default: it moves as it shows.
tracker1:Hide()
tracker1:ClearAllPoints()
tracker1:SetPoint("CENTER", UIParent, "CENTER", 0, 200)
tracker1:Show()
Expect(tracker1, "CENTER>CENTER -1280.0,200.0", "a re-placed tracker must move as it shows")

-- 6. Dragged frames are left alone; unspanned puts moved frames back
tracker2:ClearAllPoints()
tracker2:SetPoint("CENTER", UIParent, "CENTER", 0, -320)   -- dragged with lock horizontal: x = 0
Client.Tick()
Expect(tracker2, "CENTER>CENTER 0.0,-320.0", "a dragged tracker must be left alone")
Client.spanned = false
Client.Tick()
Expect(tracker1, "CENTER>CENTER 0.0,200.0", "unspanned must put the tracker back")
Expect(buffs1, "CENTER>CENTER 0.0,-150.0", "unspanned must put the buff container back")
Expect(scaled, "CENTER>CENTER 0.0,-150.0", "unspanned must put the scaled container back")
Expect(tracker2, "CENTER>CENTER 0.0,-320.0", "unspanned must leave the dragged tracker alone")

-- 7. The game on the right half: CENTER delta 1280,0
Client.spanned = true
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(tracker1, "CENTER>CENTER 1280.0,200.0", "the tracker must follow the game to the right half")
Expect(buffs1, "CENTER>CENTER 1280.0,-150.0", "the buff container must follow the game to the right half")
Expect(secure, "CENTER>CENTER 1280.0,200.0", "the secure tracker must follow the game to the right half")

-- 9. Diagnostics and errors
local diag = Client.Diagnostics()
assert(type(diag) == "string" and diag:find("CooldownManagerCenteredAnchors=4/20", 1, true),
    "diagnostics must show CooldownManagerCenteredAnchors=4/20, got " .. tostring(diag))
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: CooldownManagerCentered bridge (inert load, trackers and buff containers, scale, combat, anchored, dragged, unspanned, right half)")
