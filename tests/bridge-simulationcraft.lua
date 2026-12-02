-- Bridges/Simulationcraft/Bridge.lua: inert loads, the export window moved from its default centre
-- onto the game rectangle, a saved or dragged window left alone, and the game on the right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/Simulationcraft/Bridge.lua"
local ID = "Simulationcraft"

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

-- core.lua GetMainFrame: SetPoint(point, relativeFrame, relativePoint, ofsx, ofsy) from the profile,
-- whose defaults are "CENTER", nil, "CENTER", 0, 0.
local function MainFrame(saved)
    saved = saved or { point = "CENTER", relativePoint = "CENTER", ofsx = 0, ofsy = 0 }
    local f = CreateFrame("Frame", "SimcFrame", UIParent, "DialogBoxFrame")
    f:ClearAllPoints()
    f:SetPoint(saved.point, saved.relativeFrame, saved.relativePoint, saved.ofsx, saved.ofsy)
    f:SetSize(750, 400)
    return f
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Simulationcraft is not loaded
Inert(nil, "without Simulationcraft")

-- 3. Inert on a non-Forever client
Inert({ loaded = { Simulationcraft = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active: the window at its default moves to the centre of the game rectangle (left half)
Client.Reset({ loaded = { Simulationcraft = true } })
Client.LoadOffhand()
local main = MainFrame()
Client.Load(PATH)
assert(Listed(), "the bridge must register when Simulationcraft is loaded on Forever")
Client.Tick()
Expect(main, "CENTER>CENTER -1280.0,0.0", "the export window must move to the game monitor")
Diag("SimulationcraftAnchors=1/1", "diagnostics must count the moved window")

-- 6. A mouse up saves the window's GetPoint() into the profile (core.lua OnMouseUp): while the
-- window is still where this file put it, the next refresh puts the factory default back.
local profile = { point = "CENTER", relativePoint = "CENTER", ofsx = 0, ofsy = 0 }
Simulationcraft = { db = { profile = { frame = profile } } }
local function MouseUp(frame)
    profile.point, profile.relativeFrame, profile.relativePoint, profile.ofsx, profile.ofsy = frame:GetPoint(1)
end
MouseUp(main)
assert(profile.ofsx == -1280, "the stand-in mouse up must save the moved offsets")
Client.Tick()
assert(profile.point == "CENTER" and profile.ofsx == 0 and profile.ofsy == 0,
    "a save of the moved window must leave the factory default in the profile")
Expect(main, "CENTER>CENTER -1280.0,0.0", "after the save the window must stay on the game monitor")

-- 7. The game on the right half: the moved window follows
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(main, "CENTER>CENTER 1280.0,0.0", "the export window must follow the game to the right half")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()
Expect(main, "CENTER>CENTER -1280.0,0.0", "the export window must follow the game back to the left half")

-- 6. Unspanned puts the moved window back; a dragged window is left alone
Client.spanned = false
Client.Tick()
Expect(main, "CENTER>CENTER 0.0,0.0", "unspanned, the export window must go back to its default")
Client.spanned = true
main:ClearAllPoints()
main:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 400, 1200)
Client.Tick()
Expect(main, "TOPLEFT>BOTTOMLEFT 400.0,1200.0", "a dragged window must be left alone")
MouseUp(main)
Client.Tick()
assert(profile.point == "TOPLEFT" and profile.ofsx == 400 and profile.ofsy == 1200,
    "the spot saved for a dragged window must be left alone")
Simulationcraft = nil
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 5. A window created after the bridge loaded (the first /simc) is picked up by the next tick
Client.Reset({ loaded = { Simulationcraft = true } })
Client.LoadOffhand()
Client.Load(PATH)
Diag("SimulationcraftAnchors=0/1", "diagnostics must count nothing before the window exists")
local late = MainFrame()
Client.Tick()
Expect(late, "CENTER>CENTER -1280.0,0.0", "a window created later must be moved by the next tick")

-- 8. A spot Simulationcraft saved on mouse up (CENTER with other offsets) is not the default
Client.Reset({ loaded = { Simulationcraft = true } })
Client.LoadOffhand()
local saved = MainFrame({ point = "CENTER", relativePoint = "CENTER", ofsx = -900, ofsy = 40 })
Client.Load(PATH)
Client.Tick()
Expect(saved, "CENTER>CENTER -900.0,40.0", "a saved spot must be left alone")

-- 7. The game on the right half from the start, at a smaller window scale
Client.Reset({ loaded = { Simulationcraft = true }, rect = { 2560, 0, 5120, 1440 } })
Client.LoadOffhand()
local right = MainFrame()
right:SetScale(0.8)
Client.Load(PATH)
Client.Tick()
Expect(right, "CENTER>CENTER 1600.0,0.0", "right half: the offset must be in the window's own units")

-- 9. Diagnostics and errors
Diag("SimulationcraftAnchors=1/1", "diagnostics must count the moved window")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: Simulationcraft bridge")
