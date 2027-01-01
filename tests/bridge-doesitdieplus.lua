-- Bridges/DoesItDiePlus/Bridge.lua: inert loads (keyed on the UsefulPlatesAndTooltips folder),
-- the settings window, confirmation box, colour dialog, tick viewer and preset picker moved from their default
-- spots onto the game rectangle, boxes on their full-screen click catchers (left full-screen),
-- the tick viewer re-anchored before each open, a saved settings spot, dragged, unspanned and
-- right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/DoesItDiePlus/Bridge.lua"
local ID = "DoesItDiePlus"
local FOLDER = "UsefulPlatesAndTooltips"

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

-- Core/Settings.lua createWindow and applyWindowPoint: the saved point, else SetPoint("CENTER").
local function Settings(saved)
    local f = Client.Frame("UsefulPlatesAndTooltipsSettings", UIParent, { shown = false })
    f:ClearAllPoints()
    if saved then
        f:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
    else
        f:SetPoint("CENTER")
    end
    return f
end

-- Core/UI.lua UI.Confirm and Core/Looks.lua openCustomColorDialog: a hidden catcher that fills
-- UIParent, and the box on it, anchored to UIParent's CENTER 0,30.
local function Dialog(name)
    local catcher = Client.Frame(nil, UIParent, { kind = "Button", shown = false })
    catcher:SetAllPoints(UIParent)
    local box = Client.Frame(name, catcher)
    box:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
    return box, catcher
end

-- Core/UI.lua UI.NativeWindow: hidden, no anchor until toggleTickViewer places it.
local function TickViewer()
    return Client.Frame("UsefulPlatesAndTooltipsTickViewer", UIParent, { shown = false })
end

local function Toggle(viewer)                        -- Modules/DoTInfo/TickViewer.lua ns.toggleTickViewer
    if viewer:IsShown() then return viewer:Hide() end
    viewer:ClearAllPoints()
    viewer:SetPoint("CENTER")
    viewer:Show()
end

-- Core/Presets.lua createPicker: on UIParent, SetPoint("CENTER") once, then shown by openPicker.
local function PresetPicker()
    local f = Client.Frame("UsefulPlatesAndTooltipsPresetPicker", UIParent)
    f:SetPoint("CENTER")
    return f
end

local FULL ="TOPLEFT>TOPLEFT 0.0,0.0 | BOTTOMRIGHT>BOTTOMRIGHT 0.0,0.0"

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when the addon folder is not loaded, also when only a folder named after the bridge id is
Inert(nil, "without UsefulPlatesAndTooltips")
Inert({ loaded = { DoesItDiePlus = true } }, "with only DoesItDiePlus loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { [FOLDER] = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active, game on the left half: CENTER delta -1280,0
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
local settings = Settings()
Client.Load(PATH)
assert(Listed(), "the bridge must register when UsefulPlatesAndTooltips is loaded on Forever")
Client.Tick()
Expect(settings, "CENTER>CENTER -1280.0,0.0", "the settings window must move to the game monitor")
Diag("DoesItDiePlusAnchors=1/5", "diagnostics must count one moved window")

-- 5. Dialogs created after the bridge loaded are picked up by the next tick; their catchers stay full-screen
local confirm, confirmCatcher = Dialog("UsefulPlatesAndTooltipsConfirm")
local picker, pickerCatcher = Dialog("UsefulPlatesAndTooltipsColorPicker")
Client.Tick()
Expect(confirm, "CENTER>CENTER -1280.0,30.0", "the confirmation box must move to the game monitor")
Expect(picker, "CENTER>CENTER -1280.0,30.0", "the colour dialog must move to the game monitor")
Expect(confirmCatcher, FULL, "the confirmation catcher must keep filling UIParent")
Expect(pickerCatcher, FULL, "the colour dialog catcher must keep filling UIParent")
confirmCatcher:Show()
Expect(confirm, "CENTER>CENTER -1280.0,30.0", "the confirmation box must stay on the game monitor when shown")

-- 6. The tick viewer, created later and re-anchored to its default on every open, is fitted at once
local viewer = TickViewer()
Toggle(viewer)
Client.Tick()
Expect(viewer, "CENTER>CENTER -1280.0,0.0", "the tick viewer created later must move to the game monitor")
Toggle(viewer)
Toggle(viewer)
Expect(viewer, "CENTER>CENTER -1280.0,0.0", "the tick viewer re-anchored on open must be fitted at once")
Diag("DoesItDiePlusAnchors=4/5", "diagnostics must count four moved windows")

-- 6b. The preset picker, made on first open (Core/Presets.lua createPicker: SetPoint("CENTER") once)
local presets = PresetPicker()
Client.Tick()
Expect(presets, "CENTER>CENTER -1280.0,0.0", "the preset picker must move to the game monitor")
presets:Hide()
presets:Show()
Expect(presets, "CENTER>CENTER -1280.0,0.0", "the preset picker must stay on the game monitor when opened again")
Diag("DoesItDiePlusAnchors=5/5", "diagnostics must count five moved windows")

-- 7. The game on the right half: CENTER delta 1280,0
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(settings, "CENTER>CENTER 1280.0,0.0", "the settings window must follow the game to the right half")
Expect(confirm, "CENTER>CENTER 1280.0,30.0", "the confirmation box must follow the game to the right half")
Expect(viewer, "CENTER>CENTER 1280.0,0.0", "the tick viewer must follow the game to the right half")
Expect(presets, "CENTER>CENTER 1280.0,0.0", "the preset picker must follow the game to the right half")
Expect(confirmCatcher, FULL, "on the right half the confirmation catcher must keep filling UIParent")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 8. A dragged window is left alone; unspanned puts moved windows back
picker:ClearAllPoints()
picker:SetPoint("CENTER", UIParent, "CENTER", 400, 80)
Client.Tick()
Expect(picker, "CENTER>CENTER 400.0,80.0", "a dragged colour dialog must be left alone")
Client.spanned = false
Client.Tick()
Expect(settings, "CENTER>CENTER 0.0,0.0", "unspanned, the settings window must go back to its default")
Expect(confirm, "CENTER>CENTER 0.0,30.0", "unspanned, the confirmation box must go back to its default")
Expect(viewer, "CENTER>CENTER 0.0,0.0", "unspanned, the tick viewer must go back to its default")
Expect(presets, "CENTER>CENTER 0.0,0.0", "unspanned, the preset picker must go back to its default")
Expect(picker, "CENTER>CENTER 400.0,80.0", "unspanned, a dragged colour dialog must stay where the player put it")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 9. A settings window restored from its saved point (a drag the player saved) is not touched
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
settings = Settings({ "TOPLEFT", "TOPLEFT", 220, -140 })
Client.Load(PATH)
Client.Tick()
Expect(settings, "TOPLEFT>TOPLEFT 220.0,-140.0", "a saved settings window spot must be left alone")

-- 10. Diagnostics and errors
Diag("DoesItDiePlusAnchors=0/5", "diagnostics must count no moved windows")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: DoesItDiePlus bridge (inert loads, windows and dialogs fit, catchers kept, re-anchored on open, saved spot, dragged, unspanned, right half)")
