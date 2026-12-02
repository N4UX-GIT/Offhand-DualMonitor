-- Bridges/Plater/Bridge.lua: Plater's exporting alert, profiling panel and colour palette follow
-- the game rectangle while they are at Plater's defaults, dragged frames are left alone, and the
-- bridge is inert when not active.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/Plater/Bridge.lua"
local ID = "Plater"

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

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Plater is not loaded
Inert({}, "Plater not loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { Plater = true }, toc = 120107 }, "retail client")

-- 4. Active, game on the left half: CENTER delta -1280,0; TOPLEFT delta 0,0.
Client.Reset({ loaded = { Plater = true } })
Client.LoadOffhand()
local alert = Client.Frame("PlaterExportingProfileAlert", UIParent)   -- Plater_OptionsPanel.lua
alert:SetSize(340, 75)
alert:SetPoint("CENTER")   -- Plater writes "center"; the client reports points upper-case
local palette = Client.Frame("PlaterColorPreview", UIParent)          -- Plater_ColorFrame.lua
palette:SetSize(1400, 910)
palette:SetPoint("TOPLEFT", UIParent, "TOPLEFT")
Client.Load(PATH)
assert(Registered(), "the bridge must register when Plater is loaded on Forever")
Client.Tick()
Expect(alert, "CENTER>CENTER -1280.0,0.0", "the exporting alert must move to the centre of the game rectangle")
Expect(palette, "TOPLEFT>TOPLEFT 0.0,0.0", "the palette already at the game's top left corner must stay")

-- 5. A frame created after the bridge loaded is picked up by the next tick (scale 0.8: k = 1.25)
local panel = Client.Frame("PlaterPerformanceProfilingResultPanel", UIParent, { scale = 0.8 })   -- Plater_Profiling.lua
panel:SetSize(900, 700)
panel:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
Client.Tick()
Expect(panel, "CENTER>CENTER -1600.0,0.0", "a profiling panel created later must be moved by the next tick")

-- The alert is re-shown at its default: it moves as it shows.
alert:Hide()
alert:ClearAllPoints()
alert:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
alert:Show()
Expect(alert, "CENTER>CENTER -1280.0,0.0", "the alert must move as it shows")

-- 6. Dragged frames are left alone; unspanned puts moved frames back
panel:ClearAllPoints()
panel:SetPoint("CENTER", UIParent, "CENTER", 300, 40)
Client.Tick()
Expect(panel, "CENTER>CENTER 300.0,40.0", "a panel the player dragged must be left alone")
Client.spanned = false
Client.Tick()
Expect(alert, "CENTER>CENTER 0.0,0.0", "unspanned must put the alert back at Plater's default")
Expect(panel, "CENTER>CENTER 300.0,40.0", "unspanned must leave the dragged panel alone")
Expect(palette, "TOPLEFT>TOPLEFT 0.0,0.0", "unspanned must leave the palette at Plater's default")

-- 7. The game on the right half: CENTER delta 1280,0; TOPLEFT delta 2560,0
Client.spanned = true
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(alert, "CENTER>CENTER 1280.0,0.0", "the alert must follow the game to the right half")
Expect(palette, "TOPLEFT>TOPLEFT 2560.0,0.0", "the palette must follow the game to the right half")
Client.spanned = false
Client.Geometry()
Expect(palette, "TOPLEFT>TOPLEFT 0.0,0.0", "a geometry change back to one display must put the palette back")
Client.spanned = true

-- 8. Nothing else: a Plater frame on a nameplate is not touched
local plate = Client.Frame("NamePlate1", UIParent)
local resource = Client.Frame("PlaterNameplatesResourceFrame", plate)   -- Plater_Resources.lua
resource:SetPoint("BOTTOM", plate, "TOP", 0, 2)
Client.Tick()
Expect(resource, "BOTTOM>TOP@NamePlate1 0.0,2.0", "the resource frame on a nameplate must be left alone")

-- 9. Diagnostics and errors
Client.Tick()
local diag = Client.Diagnostics()
assert(type(diag) == "string" and diag:find("PlaterAnchors=2/3", 1, true),
    "diagnostics must show PlaterAnchors=2/3, got " .. tostring(diag))
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: Plater bridge (inert load, alert/panel/palette fit, late frame, dragged panel, unspanned, right half)")
