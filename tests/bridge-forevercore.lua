-- Bridges/ForeverCore/Bridge.lua: Forever Core UI's hub windows follow the game rectangle while they
-- are at the hub's default, dragged or resized windows are left alone, and the bridge is inert when
-- not active.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/ForeverCore/Bridge.lua"
local ID = "ForeverCore"
local FOLDER = "ForeverCore"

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

-- ForeverCore/ForeverHub.lua UI.Window / UI.MenuWindow: one SetPoint("CENTER").
local function Window(name, scale)
    local frame = Client.Frame(name, UIParent, { shown = false, scale = scale or 1 })
    frame:SetSize(600, 400)
    frame:SetPoint("CENTER")
    return frame
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when ForeverCore is not loaded
Inert({}, "ForeverCore not loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { [FOLDER] = true }, toc = 120107 }, "retail client")

-- 4. Active, game on the left half: CENTER delta -1280,0
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
local settings = Window("ForeverSettingsWindow", 0.8)        -- a scale saved by UI.MakeResizable
local conflicts = Window("ForeverHubConflicts")
local transfer = Window("ForeverCoreTransfer")
local profiles = Window("ForeverCoreProfiles")
local setup = Window("ForeverSetupWindow")
setup:SetPoint("CENTER", 0, 40)                               -- Setup.lua replaces the CENTER anchor
Client.Load(PATH)
assert(Registered(), "the bridge must register when ForeverCore is loaded on Forever")
local addons = Client.addon.Bridges:Get(ID).addons
assert(type(addons) == "table" and #addons == 3 and addons[1] == "ForeverSpellbook" and addons[2] == "ForeverChat"
    and addons[3] == "ForeverAlts", "the bridge must cover the suite folders whose windows it moves")
Client.Tick()
Expect(settings, "CENTER>CENTER -1600.0,0.0", "the settings window must move, scaled (k = 1.25)")
Expect(conflicts, "CENTER>CENTER -1280.0,0.0", "the conflicts window must move")
Expect(transfer, "CENTER>CENTER -1280.0,0.0", "the transfer window must move")
Expect(profiles, "CENTER>CENTER -1280.0,0.0", "the profiles window must move")
Expect(setup, "CENTER>CENTER -1280.0,40.0", "the setup window must move")

-- 5. Suite windows made after the bridge loaded are picked up by the next tick
local spellbook = Window("ForeverSpellbookFrame")
local copy = Window("ForeverChatCopy")
local alts = Window("ForeverAltsWindow")
Client.Tick()
Expect(spellbook, "CENTER>CENTER -1280.0,0.0", "the spellbook must move")
Expect(copy, "CENTER>CENTER -1280.0,0.0", "the chat copy box must move")
Expect(alts, "CENTER>CENTER -1280.0,0.0", "the alts window must move")

-- 6. A dragged or resized window is left alone (resizing pins it as TOPLEFT -> BOTTOMLEFT).
conflicts:ClearAllPoints()
conflicts:SetPoint("CENTER", UIParent, "CENTER", 250, 90)
profiles:ClearAllPoints()
profiles:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 980, 1020)
Client.Tick()
Expect(conflicts, "CENTER>CENTER 250.0,90.0", "a dragged window must be left alone")
Expect(profiles, "TOPLEFT>BOTTOMLEFT 980.0,1020.0", "a resized window must be left alone")
Client.spanned = false
Client.Tick()
Expect(settings, "CENTER>CENTER 0.0,0.0", "unspanned must put the settings window back")
Expect(setup, "CENTER>CENTER 0.0,40.0", "unspanned must put the setup window back")
Expect(conflicts, "CENTER>CENTER 250.0,90.0", "unspanned must leave the dragged window alone")

-- 7. The game on the right half: CENTER delta 1280,0
Client.spanned = true
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(settings, "CENTER>CENTER 1600.0,0.0", "the settings window must follow the game to the right half")
Expect(spellbook, "CENTER>CENTER 1280.0,0.0", "the spellbook must follow the game to the right half")

-- 9. Diagnostics and errors (moved: settings, transfer, setup, spellbook, copy, alts = 6 of 8)
local diag = Client.Diagnostics()
assert(type(diag) == "string" and diag:find("ForeverCoreAnchors=6/8", 1, true),
    "diagnostics must show ForeverCoreAnchors, got " .. tostring(diag))
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: ForeverCore bridge (inert load, hub window fit, suite windows, dragged/resized windows, right half)")
