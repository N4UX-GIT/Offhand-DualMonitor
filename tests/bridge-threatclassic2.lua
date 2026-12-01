-- Bridges/ThreatClassic2/Bridge.lua: the threat meter follows the game rectangle while it is at
-- ThreatClassic2's default, the warning flash and its texture fill the game rectangle instead of
-- the whole span, dragged frames are left alone, and the bridge is inert when not active.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/ThreatClassic2/Bridge.lua"
local ID = "ThreatClassic2"
local LOADED = { loaded = { ThreatClassic2 = true } }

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

local function Diag(want, message)
    local diag = Client.Diagnostics() or ""
    assert(diag:find(want, 1, true), message .. ", got " .. diag)
end

-- core.lua: the meter, parented to UIParent, at the config.lua default TOPLEFT 50,-200.
local function Meter()
    local meter = Client.Frame("ThreatClassic2BarFrame", UIParent)
    meter:SetSize(219, 161)
    meter:SetPoint("TOPLEFT", "UIParent", "TOPLEFT", 50, -200)
    return meter
end

-- core.lua FlashScreen: a parentless frame and its texture, both SetAllPoints(UIParent).
local function Flash()
    local flasher = Client.Frame("Tc2FlashFrame", nil, { shown = false })
    flasher:SetAllPoints(UIParent)
    flasher.texture = Client.Frame(nil, flasher)
    flasher.texture:SetAllPoints(UIParent)
    flasher:SetScript("OnShow", function(self) self.elapsed = 0 end)
    return flasher
end

local FILL = "TOPLEFT>TOPLEFT 0.0,0.0 | BOTTOMRIGHT>BOTTOMRIGHT 0.0,0.0"
local ON_FLASH = "TOPLEFT>TOPLEFT@Tc2FlashFrame 0.0,0.0 | BOTTOMRIGHT>BOTTOMRIGHT@Tc2FlashFrame 0.0,0.0"
local LEFT_HALF = "BOTTOMLEFT>BOTTOMLEFT 0.0,0.0 | TOPRIGHT>BOTTOMLEFT 2560.0,1440.0"
local RIGHT_HALF = "BOTTOMLEFT>BOTTOMLEFT 2560.0,0.0 | TOPRIGHT>BOTTOMLEFT 5120.0,1440.0"

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when ThreatClassic2 is not loaded
Inert({}, "ThreatClassic2 not loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { ThreatClassic2 = true }, toc = 120107 }, "retail client")

-- 4. Active, game on the left half: the TOPLEFT delta is 0,0, so the meter stays.
Client.Reset(LOADED)
Client.LoadOffhand()
local meter = Meter()
Client.Load(PATH)
assert(Registered(), "the bridge must register when ThreatClassic2 is loaded on Forever")
Client.Tick()
Expect(meter, "TOPLEFT>TOPLEFT 50.0,-200.0", "the meter is already in the game rectangle's top-left corner")
Diag("ThreatClassic2Anchors=0/1 ThreatClassic2Flash=none ThreatClassic2FlashFits=0", "nothing is moved yet")

-- 5. The flash, made after the bridge loaded, is fitted by the next tick; its texture follows it.
local flasher = Flash()
Client.Tick()
Expect(flasher, LEFT_HALF, "the flash must fill the game rectangle")
Expect(flasher.texture, ON_FLASH, "the flash texture must fill the flash frame")
Diag("ThreatClassic2Flash=fitted ThreatClassic2FlashFits=1", "the fitted flash must be reported")
Client.Tick()
Diag("ThreatClassic2FlashFits=1", "a fitted flash must not be written again on a tick")

-- 6. Unspanned gives the flash ThreatClassic2's own anchors back; it is fitted again as it shows.
Client.spanned = false
Client.Tick()
Expect(flasher, FILL, "unspanned must give the flash SetAllPoints(UIParent) back")
Expect(flasher.texture, FILL, "unspanned must give the texture SetAllPoints(UIParent) back")
Diag("ThreatClassic2Flash=default", "the restored flash must be reported")
Client.spanned = true
flasher:Show()
Expect(flasher, LEFT_HALF, "the flash must be fitted as it shows")
Expect(flasher.texture, ON_FLASH, "the texture must follow as the flash shows")
flasher:Hide()

-- 7. The game on the right half: TOPLEFT delta 2560,0.
Client.rect = { 2560, 0, 5120, 1440 }
Client.Geometry()
Expect(meter, "TOPLEFT>TOPLEFT 2610.0,-200.0", "the meter must follow the game to the right half")
Expect(flasher, RIGHT_HALF, "the flash must follow the game to the right half")
Expect(flasher.texture, ON_FLASH, "the texture stays on the flash frame")
Diag("ThreatClassic2Anchors=1/1", "the moved meter must be counted")

-- A game rectangle lower than the screen top: TOPLEFT delta 0,-200.
Client.rect = { 0, 200, 2560, 1240 }
Client.Tick()
Expect(meter, "TOPLEFT>TOPLEFT 50.0,-400.0", "the meter must follow the top of the game rectangle")
Expect(flasher, "BOTTOMLEFT>BOTTOMLEFT 0.0,200.0 | TOPRIGHT>BOTTOMLEFT 2560.0,1240.0",
    "the flash must fill a game rectangle that is lower than the screen")

-- A dragged meter is left alone (ThreatClassic2 saves TOPLEFT x,y from GetPoint).
meter:ClearAllPoints()
meter:SetPoint("TOPLEFT", "UIParent", "TOPLEFT", 400, -300)
Client.Tick()
Expect(meter, "TOPLEFT>TOPLEFT 400.0,-300.0", "a meter the player dragged must be left alone")

-- UpdateFrame puts the default back (profile reset); the next tick moves it again.
meter:ClearAllPoints()
meter:SetPoint("TOPLEFT", "UIParent", "TOPLEFT", 50, -200)
Client.Tick()
Expect(meter, "TOPLEFT>TOPLEFT 50.0,-400.0", "a meter put back at the default must move again")
Client.spanned = false
Client.Tick()
Expect(meter, "TOPLEFT>TOPLEFT 50.0,-200.0", "unspanned must put the meter back at ThreatClassic2's default")
Expect(flasher, FILL, "unspanned must put the flash back again")

-- 8. A flash anchored some other way is not touched.
Client.Reset(LOADED)
Client.LoadOffhand()
flasher = Flash()
flasher:ClearAllPoints()
flasher:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
Client.Load(PATH)
Client.Tick()
Expect(flasher, "CENTER>CENTER 0.0,0.0", "a flash that does not fill UIParent must not be touched")
Expect(flasher.texture, FILL, "the texture of an untouched flash must not be touched")
Diag("ThreatClassic2Flash=default ThreatClassic2FlashFits=0", "an untouched flash must be reported as default")

-- 9. Diagnostics and errors
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: ThreatClassic2 bridge (inert load, meter fit, flash fit and restore, OnShow, right half, lower rectangle, dragged meter)")
