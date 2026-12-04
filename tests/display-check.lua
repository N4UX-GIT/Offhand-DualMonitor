-- Synthetic render, window and topology readings from Forever 1.60.1.71139.
-- A test cannot observe the desktop compositor or supply the player's answer.
local rootWidth, rootHeight = 2731, 768
local reportedWidth, reportedHeight = 1920, 1080
local window = {x = 1920, y = 1080}
local mode, setup = "OTHER", "COMPANION"
local function forbidden() error("The display check changed a native setting") end
StaticPopupDialogs, SlashCmdList = {}, {}
GetBuildInfo = function() return "1.60.1", "71139", "", 16001 end
CreateFrame = function() return {RegisterEvent = function() end, SetScript = function() end} end
UIParent = {GetWidth = function() return rootWidth end, GetHeight = function() return rootHeight end,
    GetEffectiveScale = function() return 1 end, SetScale = forbidden}
SetCVar, C_CVar, UpdateWindow, RestartGx = forbidden, {SetCVar = forbidden}, forbidden, forbidden
GetPhysicalScreenSize = function() return reportedWidth, reportedHeight end
C_VideoOptions = {GetCurrentGameWindowSize = function() return window end}
local addon = {}
assert(loadfile("Core/Init.lua"))("Offhand", addon)
assert(loadfile("Core/Viewport.lua"))("Offhand", addon)
addon.db = {enabled = true, layoutPreset = "LANDSCAPE_DUAL", primaryPosition = "LEFT", hudScale = 0.873}
addon.GetOnboardingSetupMethod = function() return setup end
addon.Onboarding = {GetWindowedState = function() return mode end}
OffhandCompanionTopology = {schema = 1, mode = "DUAL_DISPLAY", physicalWidth = 3840, physicalHeight = 1080,
    game = {x = 0, y = 0, width = 1920, height = 1080},
    workspace = {x = 1920, y = 0, width = 1920, height = 1080}}
local function read() return addon.Viewport:GetDisplayCheckMeasurements() end
do
    GetMonitorCount = function() return 4 end
    C_VideoOptions.GetDefaultGameWindowSize = function(index)
        if index == 1 then return {x = 2560, y = 1440} end
        if index == 3 then return {x = 1440, y = 2560} end
        error("display unavailable")
    end
    local w, h, displays = addon.Viewport:GetSetupDisplaySizes()
    assert(w == 1920 and h == 1080 and #displays == 2)
    assert(displays[1].index == 1 and displays[1].width == 2560 and displays[1].height == 1440)
    assert(displays[2].index == 3 and displays[2].height == 2560)
    GetMonitorCount, C_VideoOptions.GetDefaultGameWindowSize = nil, nil
    w, h, displays = addon.Viewport:GetSetupDisplaySizes()
    assert(w == 1920 and h == 1080 and #displays == 0, "no fabricated monitor inventory")
end
local function near(observed, expected)
    assert(type(observed) == "number" and math.abs(observed - expected) < .001,
        string.format("Expected %.4f, got %s", expected, tostring(observed)))
end

-- The photographed half-width WoW report can coexist with an accepted span.
-- Keep each dimension with its source, including after restoring the window.
local m = read()
assert(m.layout == "COMPANION" and m.windowModeRisk)
assert(m.reportedWidth == 1920 and m.reportedHeight == 1080 and m.windowWidth == 1920 and m.windowHeight == 1080)
assert(m.planWidth == 3840 and m.planHeight == 1080 and m.canvasWidth == 2731 and m.canvasHeight == 768)
near(m.mainCenterX, rootWidth / 4)
near(m.mainCenterY, rootHeight / 2)
near(m.unitPerPixel, rootHeight / 1080)
addon.db.enabled = false
m = read()
assert(m.layout == "SINGLE" and not m.planWidth and not m.windowModeRisk)
addon.db.enabled = true

-- At two root scales, keep the same physical sample in the offset Mainhand.
mode = "WINDOWED"
OffhandCompanionTopology = {schema = 1, mode = "DUAL_DISPLAY", physicalWidth = 4000, physicalHeight = 2560,
    game = {x = 1440, y = 200, width = 2560, height = 1440},
    workspace = {x = 0, y = 0, width = 1440, height = 2560}}
reportedWidth, reportedHeight = 4000, 2560
window.x, window.y = 4000, 2560
for _, unit in ipairs({1, .5}) do
    rootWidth, rootHeight = 4000 * unit, 2560 * unit
    m = read()
    assert(m.layout == "COMPANION" and not m.windowModeRisk)
    near(m.mainCenterX, 2720 * unit)
    near(m.mainCenterY, 920 * unit)
    near(m.unitPerPixel, unit)
end

-- The local fullscreen reproduction instead retained a one-monitor UI aspect
-- and went into single-window recovery while Windows enlarged the client.
-- A dialog centered on the entire surface was clipped by the portrait/landscape
-- layout. The recorded Mainhand sat 6 desktop pixels above the span's bottom.
mode = "OTHER"
OffhandCompanionTopology.game.y = 6
reportedWidth, reportedHeight = 2560, 1440
window.x, window.y = 2560, 1440
for _, unit in ipairs({1, 1200 / 1440}) do
    rootWidth, rootHeight = 2560 * unit, 1440 * unit
    m = read()
    assert(m.layout == "SINGLE" and m.windowModeRisk and not m.planWidth and not m.planHeight)
    assert(m.windowWidth == 2560 and m.windowHeight == 1440 and m.reportedWidth == 2560 and m.reportedHeight == 1440)
    near(m.mainWidth, 1638.4 * unit)
    near(m.mainHeight, 810 * unit)
    near(m.mainCenterX, 1740.8 * unit)
    near(m.mainCenterY, 408.375 * unit)
    near(m.unitPerPixel, unit)
end

local function checkCenteredWindow()
    local current = read()
    assert(current.layout == "SINGLE" and not current.windowModeRisk and not current.planWidth and not current.planHeight)
    near(current.mainCenterX, rootWidth / 2)
    near(current.mainCenterY, rootHeight / 2)
    near(current.mainWidth, rootWidth)
    near(current.mainHeight, rootHeight)
    return current
end
-- Identical readings without a confirmed fullscreen/monitor mismatch must
-- keep ordinary window placement. Invalid bridge coordinates cannot guide UI.
for _, otherMode in ipairs({"WINDOWED", "UNKNOWN"}) do
    mode = otherMode
    checkCenteredWindow()
end
mode = "OTHER"
OffhandCompanionTopology.game.x = 1500
checkCenteredWindow()
OffhandCompanionTopology.game.x = 1440
setup = "MANUAL"
checkCenteredWindow()
setup = "COMPANION"

mode = "WINDOWED"
reportedWidth, reportedHeight = 1904, 993
rootWidth, rootHeight = 1904, 993
window.x, window.y = 1904, 993
m = checkCenteredWindow()
near(m.unitPerPixel, 1)
window.x, window.y = 3840, 1080
near(read().unitPerPixel, 1)
reportedWidth, reportedHeight = 2560, 1440
assert(not read().unitPerPixel, "stale window and physical aspects cannot establish the restored pixel pitch")

-- A manual placement proposal can put the test on Mainhand during first-time
-- setup. Seeing the pattern must not mark the proposed placement as accepted.
do
    local bridge = OffhandCompanionTopology
    OffhandCompanionTopology, addon.db.enabled = nil, false
    local guide = {page = 4, placementPhase = 1, placementWindowWidth = 1920,
        placementWindowHeight = 1080, placementWindowAspect = 1920 / 1080}
    for _, method in ipairs({"MANUAL", "FANCYZONES"}) do
        setup, mode = method, "WINDOWED"
        reportedWidth, reportedHeight, window.x, window.y = 1920, 1080, 1920, 1080
        rootWidth, rootHeight = 1920, 1080
        m = addon.Viewport:GetDisplayCheckMeasurements(guide)
        near(m.mainCenterX, 960)
        rootWidth, reportedWidth, window.x = 3840, 3840, 3840
        m = addon.Viewport:GetDisplayCheckMeasurements(guide)
        assert(m.layout == "SINGLE" and not m.planWidth and not m.windowModeRisk)
        near(m.mainCenterX, 960)
        near(m.mainWidth, 1920)
        near(m.unitPerPixel, 1)
        near(read().mainCenterX, 1920)
        reportedWidth, window.x = 1920, 1920
        m = addon.Viewport:GetDisplayCheckMeasurements(guide)
        near(m.mainWidth, 1920)
        assert(m.layout == "SINGLE" and not m.unitPerPixel,
            "an unchanged one-monitor report can position the guide without establishing a pixel pitch")
    end
    OffhandCompanionTopology, addon.db.enabled = bridge, true
end

-- A deliberately remembered manual canvas owns its measurements even when
-- Companion still has a valid plan for the same overall width and height.
setup, mode = "MANUAL", "OTHER"
rootWidth, rootHeight = 2000, 1280
reportedWidth, reportedHeight = 4000, 2560
assert(loadfile("Core/ManualCanvas.lua"))("Offhand", addon)
addon.ManualCanvas.GetGeometryPreference = function() return "MANUAL" end
addon.ManualCanvas.Match = function()
    return {state = "MATCH", id = "screen", record = {referenceWidth = 4000, referenceHeight = 2560}}
end
m = read()
assert(m.layout == "MANUAL" and not m.windowModeRisk and not m.planWidth and not m.planHeight)

local secret = {}
issecretvalue = function(value) return value == secret end
for _, getter in ipairs({function() error("unavailable") end, function() return secret end,
        function() return {x = secret, y = 1080} end, function() return {x = 1920, y = 0} end}) do
    C_VideoOptions.GetCurrentGameWindowSize = getter
    m = read()
    assert(not m.windowWidth and not m.windowHeight and m.reportedWidth == reportedWidth,
        "An unreadable window size must stay unknown while other readings remain usable")
end
C_VideoOptions = nil
assert(not read().windowWidth and addon.db.hudScale == .873)
addon.legacyPhysicalSizeSource = "UI"
m = read()
assert(not m.reportedWidth and not m.reportedHeight and not m.unitPerPixel,
    "An estimated legacy screen size must not be presented as a source of native pixels")
addon.legacyPhysicalSizeSource = nil
reportedWidth = secret
m = read()
assert(m.layout == "SINGLE" and not m.reportedWidth and not m.unitPerPixel)
print("PASS: display-check measurements distinguish active layouts, WoW window and UI units")
