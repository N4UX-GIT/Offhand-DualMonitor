-- Bridges/MinimapButtonButton/Bridge.lua: the collector button follows the game rectangle while it
-- is at MinimapButtonButton's default, a dragged button is left alone, and the bridge is inert when
-- not active.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/MinimapButtonButton/Bridge.lua"
local ID = "MinimapButtonButton"
local FOLDER = "MinimapButtonButton"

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

-- Logic/Main.lua initMainButton + setDefaultPosition; options.scale 8 gives SetScale(0.8).
local function Button(scale)
    local button = Client.Frame("MinimapButtonButtonButton", UIParent, { scale = scale or 1 })
    button:SetSize(32, 32)
    button:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    return button
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when MinimapButtonButton is not loaded
Inert({}, "MinimapButtonButton not loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { [FOLDER] = true }, toc = 120107 }, "retail client")

-- 4. Active, game on the left half: CENTER delta -1280,0; at scale 0.8 k = 1.25, so -1600.
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
local button = Button(0.8)
Client.Load(PATH)
assert(Registered(), "the bridge must register when MinimapButtonButton is loaded on Forever")
Client.Tick()
Expect(button, "CENTER>CENTER -1600.0,0.0", "the button must move to the centre of the game rectangle")
assert(Client.Diagnostics():find("MinimapButtonButtonAnchors=1/1", 1, true),
    "diagnostics must count the moved button, got " .. tostring(Client.Diagnostics()))

-- "/mbb reset" (Logic/Main.lua resetPosition) puts it back at the default; the next tick refits it.
button:ClearAllPoints()
button:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
Client.Tick()
Expect(button, "CENTER>CENTER -1600.0,0.0", "a reset button must be moved again by the next tick")

-- 5. A button created after the bridge loaded is picked up by the next tick
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
Client.Load(PATH)
Client.Tick()
button = Button()
Client.Tick()
Expect(button, "CENTER>CENTER -1280.0,0.0", "a button created later must be moved by the next tick")

-- 6. A dragged button is left alone; unspanned puts a moved button back
button:ClearAllPoints()
button:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 400, 900)   -- StartMoving/StopMovingOrSizing
Client.Tick()
Expect(button, "TOPLEFT>BOTTOMLEFT 400.0,900.0", "a dragged button must be left alone")
button:ClearAllPoints()
button:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
Client.Tick()
Expect(button, "CENTER>CENTER -1280.0,0.0", "a reset button must be moved again")
Client.spanned = false
Client.Tick()
Expect(button, "CENTER>CENTER 0.0,0.0", "unspanned must put the button back at MinimapButtonButton's default")

-- 7. The game on the right half: CENTER delta 1280,0
Client.spanned = true
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(button, "CENTER>CENTER 1280.0,0.0", "the button must follow the game to the right half")

-- 9. Diagnostics and errors
local diag = Client.Diagnostics()
assert(type(diag) == "string" and diag:find("MinimapButtonButtonAnchors=1/1", 1, true),
    "diagnostics must show MinimapButtonButtonAnchors, got " .. tostring(diag))
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: MinimapButtonButton bridge (inert load, button fit, reset, late button, dragged button, right half)")
