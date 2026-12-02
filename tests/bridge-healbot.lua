-- Bridges/HealBot/Bridge.lua: the options window follows the game rectangle while it is at
-- HealBot's default, a dragged window is left alone, and the bridge is inert when not active.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/HealBot/Bridge.lua"
local ID = "HealBot"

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

-- HealBot_Options.xml: a hidden, movable 800x600 window, CENTER on UIParent.
local function Options(hidden)
    local frame = Client.Frame("HealBot_Options", UIParent, { shown = not hidden })
    frame:SetSize(800, 600)
    frame:SetPoint("CENTER")
    return frame
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when HealBot is not loaded
Inert({}, "HealBot not loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { HealBot = true }, toc = 120107 }, "retail client")

-- 4. Active, game on the left half: CENTER delta -1280,0.
Client.Reset({ loaded = { HealBot = true } })
Client.LoadOffhand()
local options = Options(true)
Client.Load(PATH)
assert(Registered(), "the bridge must register when HealBot is loaded on Forever")
Client.Tick()
Expect(options, "CENTER>CENTER -1280.0,0.0", "the options window must move to the centre of the game rectangle")
assert(Client.Diagnostics():find("HealBotAnchors=1/1", 1, true),
    "diagnostics must count the moved window, got " .. tostring(Client.Diagnostics()))

-- A window put back at the default moves as it shows.
options:ClearAllPoints()
options:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
options:Show()
Expect(options, "CENTER>CENTER -1280.0,0.0", "the options window must move on Show()")

-- 6. A dragged window is left alone; unspanned puts a moved window back.
options:ClearAllPoints()
options:SetPoint("CENTER", UIParent, "CENTER", 300, 40)
Client.Tick()
Expect(options, "CENTER>CENTER 300.0,40.0", "a window the player dragged must be left alone")
options:ClearAllPoints()
options:SetPoint("CENTER")
Client.Tick()
Expect(options, "CENTER>CENTER -1280.0,0.0", "a window back at the default must move again")
Client.spanned = false
Client.Tick()
Expect(options, "CENTER>CENTER 0.0,0.0", "unspanned must put the window back at HealBot's default")

-- 7. The game on the right half: CENTER delta 1280,0, also through a geometry change.
Client.spanned = true
Client.rect = { 2560, 0, 5120, 1440 }
Client.Geometry()
Expect(options, "CENTER>CENTER 1280.0,0.0", "the window must follow the game to the right half")

-- A scaled window gets its offsets in its own units (k = 1 / 0.8 = 1.25).
options:SetScale(0.8)
options:ClearAllPoints()
options:SetPoint("CENTER")
Client.Tick()
Expect(options, "CENTER>CENTER 1600.0,0.0", "a scaled window must get offsets in its own units")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 5. A window created after the bridge loaded is picked up by the next tick.
Client.Reset({ loaded = { HealBot = true } })
Client.LoadOffhand()
Client.Load(PATH)
Client.Tick()
assert(Client.Diagnostics():find("HealBotAnchors=0/1", 1, true),
    "a missing window must be counted as not moved, got " .. tostring(Client.Diagnostics()))
options = Options()
Client.Tick()
Expect(options, "CENTER>CENTER -1280.0,0.0", "a window created later must be moved by the next tick")

-- 9. Diagnostics and errors
local diag = Client.Diagnostics()
assert(type(diag) == "string" and diag:find("HealBotAnchors=1/1", 1, true),
    "diagnostics must show HealBotAnchors, got " .. tostring(diag))
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: HealBot bridge (inert load, options window fit, OnShow, dragged window, unspanned, right half, scale, late window)")
