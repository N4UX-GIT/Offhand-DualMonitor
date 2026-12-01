-- Bridges/ForeverAuras/Bridge.lua: the display parent and the client-saving notice follow the game
-- rectangle while spanned and get ForeverAuras' own full-screen anchors back when not, the options
-- window leaves the seam while at its computed default, the profiling windows are fitted, frames
-- someone else moved are left alone, and the bridge is inert when not active.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/ForeverAuras/Bridge.lua"
local ID = "ForeverAuras"
local FOLDER = "ForeverAuras"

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

local function Diag(token, message)
    local diag = Client.Diagnostics() or ""
    assert(diag:find(token, 1, true), message .. ", got " .. diag)
end

local SCREEN = "TOPLEFT>TOPLEFT 0.0,0.0 | BOTTOMRIGHT>BOTTOMRIGHT 0.0,0.0"
local LEFT_HALF = "BOTTOMLEFT>BOTTOMLEFT 0.0,0.0 | TOPRIGHT>BOTTOMLEFT 2560.0,1440.0"
local RIGHT_HALF = "BOTTOMLEFT>BOTTOMLEFT 2560.0,0.0 | TOPRIGHT>BOTTOMLEFT 5120.0,1440.0"

-- ForeverAuras.lua: the display parent, filled with UIParent at file load.
local function RegionParent(options)
    local frame = Client.Frame("WeakAurasFrame", UIParent, options)
    frame:SetAllPoints(UIParent)
    return frame
end

-- ClientSaveWarning.lua: the notice overlay fills UIParent, its panel sits at the overlay's centre.
local function Notice()
    local overlay = Client.Frame("ForeverAurasClientSaveNotice", UIParent)
    overlay:SetAllPoints(UIParent)
    local panel = Client.Frame(nil, overlay)
    panel:SetSize(560, 370)
    panel:SetPoint("CENTER")
    return overlay, panel
end

-- OptionsFrame.lua: TOP -> UIParent BOTTOMLEFT at GetScreenWidth() / 2, GetScreenHeight() - 665 / 2.
local function Options()
    local frame = Client.Frame("ForeverAurasOptions", UIParent, { shown = false })
    frame:SetSize(830, 665)
    frame:SetPoint("TOP", UIParent, "BOTTOMLEFT", UIParent:GetWidth() / 2, UIParent:GetHeight() - 665 / 2)
    return frame
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when ForeverAuras is not loaded
Inert({}, "ForeverAuras not loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { [FOLDER] = true }, toc = 120107 }, "retail client")

-- 4. Active, game on the left half: CENTER delta -1280,0; the options window's TOP at x 2560 - 1280.
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
local region = RegionParent()
local aura = Client.Frame(nil, region)
aura:SetPoint("CENTER", region, "CENTER", 0, -200)
local profiling = Client.Frame("WeakAurasProfilingFrame", UIParent, { shown = false })
profiling:SetPoint("CENTER")
Client.Load(PATH)
assert(Registered(), "the bridge must register when ForeverAuras is loaded on Forever")
Expect(region, LEFT_HALF, "the display parent must fill the game rectangle at load")
Client.Tick()
Expect(region, LEFT_HALF, "the display parent must stay on the game rectangle")
Expect(aura, "CENTER>CENTER@WeakAurasFrame 0.0,-200.0", "a display keeps its own anchor on the display parent")
Expect(profiling, "CENTER>CENTER -1280.0,0.0", "the profiling window must move to the centre of the game rectangle")
Diag("ForeverAurasRegion=game", "diagnostics must show the display parent on the game")
Diag("ForeverAurasFills=1 ", "a steady tick must not rewrite the display parent")

-- 5. Frames created after the bridge loaded are picked up by the next tick
local report = Client.Frame("WeakAurasProfilingReport", UIParent, { shown = false })
report:SetPoint("CENTER")
local notice, panel = Notice()
local options = Options()
Client.Tick()
Expect(report, "CENTER>CENTER -1280.0,0.0", "the profiling report must move to the centre of the game rectangle")
Expect(notice, LEFT_HALF, "the notice must fill the game rectangle")
Expect(panel, "CENTER>CENTER@ForeverAurasClientSaveNotice 0.0,0.0", "the notice panel keeps its anchor on the overlay")
Expect(options, "TOP>BOTTOMLEFT 1280.0,1107.5", "the options window must move to the top centre of the game rectangle")
Diag("ForeverAurasOptions=game/1", "diagnostics must show the options window moved")

-- The options window re-anchored at its default as it shows is moved at once.
options:ClearAllPoints()
options:SetPoint("TOP", UIParent, "BOTTOMLEFT", 2560, 1107.5)
options:Show()
Expect(options, "TOP>BOTTOMLEFT 1280.0,1107.5", "the options window must move on Show()")

-- The report parented to the open profiling window is not touched.
report:SetParent(profiling)
report:ClearAllPoints()
report:SetPoint("TOPLEFT", profiling, "TOPRIGHT", 5, 0)
Client.Tick()
Expect(report, "TOPLEFT>TOPRIGHT@WeakAurasProfilingFrame 5.0,0.0", "the report beside the profiling window must be left alone")
report:SetParent(UIParent)
report:ClearAllPoints()
report:SetPoint("CENTER")
Client.Tick()

-- 6. Dragged frames are left alone; unspanned puts moved frames back
options:ClearAllPoints()
options:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 300, 1200)
profiling:ClearAllPoints()
profiling:SetPoint("CENTER", UIParent, "CENTER", 200, 50)
Client.Tick()
Expect(options, "TOPLEFT>BOTTOMLEFT 300.0,1200.0", "a dragged options window must be left alone")
Expect(profiling, "CENTER>CENTER 200.0,50.0", "a dragged profiling window must be left alone")
options:ClearAllPoints()
options:SetPoint("TOP", UIParent, "BOTTOMLEFT", 2560, 1107.5)
Client.Tick()
Expect(options, "TOP>BOTTOMLEFT 1280.0,1107.5", "the options window back at its default must move again")
Client.spanned = false
Client.Tick()
Expect(region, SCREEN, "unspanned must give the display parent ForeverAuras' own anchors back")
Expect(notice, SCREEN, "unspanned must give the notice ForeverAuras' own anchors back")
Expect(report, "CENTER>CENTER 0.0,0.0", "unspanned must put the report back at its default")
Expect(options, "TOP>BOTTOMLEFT 2560.0,1107.5", "unspanned must put the options window back at its default")
Expect(profiling, "CENTER>CENTER 200.0,50.0", "unspanned must leave the dragged profiling window alone")
Diag("ForeverAurasRegion=screen", "diagnostics must show the display parent on the screen")
Diag("ForeverAurasOptions=-/", "diagnostics must show the options window at its default")

-- 7. The game on the right half
Client.spanned = true
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(region, RIGHT_HALF, "the display parent must follow the game to the right half")
Expect(notice, RIGHT_HALF, "the notice must follow the game to the right half")
Expect(report, "CENTER>CENTER 1280.0,0.0", "the report must follow the game to the right half")
Expect(options, "TOP>BOTTOMLEFT 3840.0,1107.5", "the options window must follow the game to the right half")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()
Expect(region, LEFT_HALF, "the display parent must follow the game back to the left half")
Expect(options, "TOP>BOTTOMLEFT 1280.0,1107.5", "the options window must follow the game back to the left half")

-- 8a. A display parent someone else re-anchored is left alone, spanned or not
region:ClearAllPoints()
region:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
Client.Tick()
Expect(region, "CENTER>CENTER 0.0,0.0", "a re-anchored display parent must be left alone")
Diag("ForeverAurasRegion=other", "diagnostics must show the display parent as re-anchored")
Client.spanned = false
Client.Tick()
Expect(region, "CENTER>CENTER 0.0,0.0", "a re-anchored display parent must be left alone unspanned")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 8b. A display parent made protected by a secure display waits for combat to end
Client.Reset({ loaded = { [FOLDER] = true }, combat = true })
Client.LoadOffhand()
region = RegionParent({ protected = true })
Client.Load(PATH)
Expect(region, SCREEN, "a protected display parent must not move in combat")
Diag("ForeverAurasRegion=wait", "diagnostics must show the wait")
Client.combat = false
Client.Tick()
Expect(region, LEFT_HALF, "the protected display parent must move after combat")

-- 8c. A scaled display parent gets offsets in its own units (k = 1 / 0.8 = 1.25)
Client.Reset({ loaded = { [FOLDER] = true }, rect = { 2560, 0, 5120, 1440 } })
Client.LoadOffhand()
region = RegionParent({ scale = 0.8 })
Client.Load(PATH)
Expect(region, "BOTTOMLEFT>BOTTOMLEFT 3200.0,0.0 | TOPRIGHT>BOTTOMLEFT 6400.0,1800.0",
    "a scaled display parent must be anchored in its own units")
Client.spanned = false
Client.Tick()
Expect(region, SCREEN, "the scaled display parent must get its own anchors back")

-- 9. Diagnostics and errors
local diag = Client.Diagnostics()
assert(type(diag) == "string" and diag:find("ForeverAurasAnchors=0/2", 1, true)
    and diag:find("ForeverAurasNotice=-", 1, true),
    "diagnostics must show ForeverAurasAnchors and the missing notice, got " .. tostring(diag))
assert(not diag:find("\n", 1, true), "diagnostics must be one line")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: ForeverAuras bridge (inert load, display parent and notice on the game rectangle, options window, profiling windows, re-anchored and protected frames, right half)")
