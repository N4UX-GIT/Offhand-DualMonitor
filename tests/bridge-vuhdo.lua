-- Bridges/VuhDo/Bridge.lua: VuhDo's centred windows, the buff watch and the standard-position
-- tooltip follow the game rectangle while they are at VuhDo's defaults, the buff watch is not
-- touched in combat, dragged frames and frames centred on the options window are left alone, and
-- the bridge is inert when not active.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/VuhDo/Bridge.lua"
local ID = "VuhDo"
local LOADED = { loaded = { VuhDo = true } }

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

local function Centred(name, parent, hidden)
    local frame = Client.Frame(name, parent, { shown = not hidden })
    frame:SetSize(300, 200)
    frame:SetPoint("CENTER", "UIParent", "CENTER", 0, 0)
    return frame
end

-- VuhDoTooltip.lua, standard position: BOTTOMRIGHT -CONTAINER_OFFSET_X - 13, CONTAINER_OFFSET_Y.
local function PlaceTooltip(tooltip)
    tooltip:ClearAllPoints()
    tooltip:SetPoint("BOTTOMRIGHT", "UIParent", "BOTTOMRIGHT", -CONTAINER_OFFSET_X - 13, CONTAINER_OFFSET_Y)
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when VuhDo is not loaded
Inert({}, "VuhDo not loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { VuhDo = true }, toc = 120107 }, "retail client")

-- 4. Active, game on the left half: CENTER delta -1280,0; TOPLEFT delta 0,0;
-- BOTTOMRIGHT delta -2560,0.
Client.Reset(LOADED)
Client.LoadOffhand()
CONTAINER_OFFSET_X, CONTAINER_OFFSET_Y = 0, 70
local options = Centred("VuhDoNewOptionsTabbedFrame", UIParent)
local profiling = Centred("VuhDoProfilingFrame", UIParent, true)       -- 3.223 and earlier
local debugOutput = Centred("VuhDoDebugOutputFrame", UIParent, true)   -- 3.225 and later
local buffWatch = Client.Frame("VuhDoBuffWatchMainFrame", UIParent)
buffWatch:SetPoint("TOPLEFT", "UIParent", "TOPLEFT", 130, -130)
local tooltip = Client.Frame("VuhDoTooltip", UIParent, { shown = false })
PlaceTooltip(tooltip)
Client.Load(PATH)
assert(Registered(), "the bridge must register when VuhDo is loaded on Forever")
Client.Tick()
Expect(options, "CENTER>CENTER -1280.0,0.0", "the options window must move to the centre of the game rectangle")
Expect(profiling, "CENTER>CENTER -1280.0,0.0", "the profiling window must move")
Expect(debugOutput, "CENTER>CENTER -1280.0,0.0", "the debug output window must move")
Expect(buffWatch, "TOPLEFT>TOPLEFT 130.0,-130.0", "the buff watch is already in the game rectangle's corner")
Expect(tooltip, "BOTTOMRIGHT>BOTTOMRIGHT -2573.0,70.0", "the tooltip must move to the game rectangle's corner")
Diag("VuhDoAnchors=4/8", "diagnostics must count the moved frames")

-- The options window re-centred by VuhDo at init moves again; it moves as it shows too.
options:Hide()
options:ClearAllPoints()
options:SetPoint("CENTER", "UIParent", "CENTER", 0, 0)
options:Show()
Expect(options, "CENTER>CENTER -1280.0,0.0", "the options window must move on Show()")

-- 8a. Dialogs centred on the shown options window follow it and are not touched; alone they move.
local picker = Client.Frame("VuhDoNewColorPicker", UIParent, { shown = false })
picker:SetPoint("CENTER", options, "CENTER", 0, 0)
picker:Show()
Client.Tick()
Expect(picker, "CENTER>CENTER@VuhDoNewOptionsTabbedFrame 0.0,0.0", "a picker on the options window must be left alone")
picker:Hide()
picker:ClearAllPoints()
picker:SetPoint("CENTER", "UIParent", "CENTER", 0, 0)
picker:Show()
Expect(picker, "CENTER>CENTER -1280.0,0.0", "a picker opened alone must move as it shows")

-- 5. Dialogs made after the bridge loaded (VuhDoOptions loads on demand) are picked up by the next tick.
local share = Centred("VuhDoLnfShareDialog", UIParent)
local font = Centred("VuhDoLnfIconTextDialog", nil)
Client.Tick()
Expect(share, "CENTER>CENTER -1280.0,0.0", "the share dialog made later must be moved")
Expect(font, "CENTER>CENTER -1280.0,0.0", "the parentless font dialog made later must be moved")

-- 8b. The tooltip's default follows CONTAINER_OFFSET_X / Y as VuhDo reads them.
CONTAINER_OFFSET_X, CONTAINER_OFFSET_Y = 200, 90
PlaceTooltip(tooltip)
Client.Tick()
Expect(tooltip, "BOTTOMRIGHT>BOTTOMRIGHT -2773.0,90.0", "the tooltip default must use the live container offsets")
tooltip:ClearAllPoints()
tooltip:SetPoint("TOPLEFT", "UIParent", "TOPLEFT", 100, -100)
Client.Tick()
Expect(tooltip, "TOPLEFT>TOPLEFT 100.0,-100.0", "a tooltip at the custom position must be left alone")
PlaceTooltip(tooltip)

-- 7. The game on the right half: CENTER delta 1280,0; TOPLEFT delta 2560,0; BOTTOMRIGHT delta 0,0.
Client.rect = { 2560, 0, 5120, 1440 }
Client.Geometry()
Expect(options, "CENTER>CENTER 1280.0,0.0", "the options window must follow the game to the right half")
Expect(debugOutput, "CENTER>CENTER 1280.0,0.0", "the debug output window must follow the game to the right half")
Expect(buffWatch, "TOPLEFT>TOPLEFT 2690.0,-130.0", "the buff watch must follow the game to the right half")
Expect(tooltip, "BOTTOMRIGHT>BOTTOMRIGHT -213.0,90.0", "the tooltip stays at the right half's corner")

-- 8c. The buff watch holds secure buttons: it is not touched in combat.
Client.rect = { 0, 0, 2560, 1440 }
Client.combat = true
Client.Tick()
Expect(buffWatch, "TOPLEFT>TOPLEFT 2690.0,-130.0", "the buff watch must not move in combat")
Expect(options, "CENTER>CENTER -1280.0,0.0", "the options window may move in combat")
Client.combat = false
Client.Tick()
Expect(buffWatch, "TOPLEFT>TOPLEFT 130.0,-130.0", "the buff watch must move after combat")

-- 6. A dragged buff watch is left alone; unspanned puts moved frames back.
buffWatch:ClearAllPoints()
buffWatch:SetPoint("TOPLEFT", "UIParent", "TOPLEFT", 400, -220)
Client.Tick()
Expect(buffWatch, "TOPLEFT>TOPLEFT 400.0,-220.0", "a buff watch the player dragged must be left alone")
Client.spanned = false
Client.Tick()
Expect(options, "CENTER>CENTER 0.0,0.0", "unspanned must put the options window back")
Expect(share, "CENTER>CENTER 0.0,0.0", "unspanned must put the share dialog back")
Expect(debugOutput, "CENTER>CENTER 0.0,0.0", "unspanned must put the debug output window back")
Expect(tooltip, "BOTTOMRIGHT>BOTTOMRIGHT -213.0,90.0", "unspanned must put the tooltip back at VuhDo's default")
Expect(buffWatch, "TOPLEFT>TOPLEFT 400.0,-220.0", "unspanned must leave the dragged buff watch alone")

-- 9. Diagnostics and errors
Diag("VuhDoAnchors=0/8", "nothing is held moved when not spanned")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")
CONTAINER_OFFSET_X, CONTAINER_OFFSET_Y = nil, nil

print("PASS: VuhDo bridge (inert load, windows, buff watch, standard tooltip, combat, dialogs on the options window, right half)")
