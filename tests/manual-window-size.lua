-- Read-only window estimates, ManualWindowLayout seeding, and ManualDragGuide tests, simulated under Lua 5.1.
local addon = {db = {layoutPreset = "LANDSCAPE_DUAL", primaryPosition = "RIGHT"}}
assert(loadfile("Core/ManualCanvas.lua"))("Offhand", addon)
assert(loadfile("Core/Viewport.lua"))("Offhand", addon)
local manager = addon.ManualCanvas
OffhandDB = {}
local window, mode, combat = {x = 2114, y = 1353}, "WINDOWED", false
UIParent = {GetWidth = function() return window.x end, GetHeight = function() return window.y end}
local displays = {{x = 2560, y = 1440}, {x = 1440, y = 2560}}
addon.Onboarding = {GetWindowedState = function() return mode end}
InCombatLockdown = function() return combat end
GetMonitorCount = function() return #displays + 1 end
C_VideoOptions = {
    GetCurrentGameWindowSize = function() return window end,
    GetDefaultGameWindowSize = function(index) return displays[index] end,
}

local function layout(w, h)
    return {physicalWidth = w, physicalHeight = h, screenWidth = w, screenHeight = h,
        gamePixelLeft = w / 2, gamePixelBottom = 0, gamePixelWidth = w / 2, gamePixelHeight = h,
        workspacePixelLeft = 0, workspacePixelBottom = 0, workspacePixelWidth = w / 2, workspacePixelHeight = h}
end

-- Read-only display estimates
local est = manager:GetWindowEstimate()
assert(est.width == 2114 and est.height == 1353 and est.guessWidth == 4000 and est.guessHeight == 2560)
assert(est.mainIndex == 1 and est.offIndex == 2 and not next(OffhandDB), "estimates never mutate OffhandDB")
est = manager:GetWindowEstimate("STACKED")
assert(est.guessWidth == 2560 and est.guessHeight == 4000)
addon.db.primaryPosition = "BOTTOM"
assert(manager:GetWindowEstimate().arrangement == "STACKED")
addon.db.primaryPosition = "RIGHT"

-- Orientation matching picks the landscape monitor as Mainhand when the current window is landscape
displays = {{x = 1440, y = 2560}, {x = 2560, y = 1440}}
window = {x = 1920, y = 1080}
est = manager:GetWindowEstimate("SIDE_BY_SIDE")
assert(est.mainIndex == 2 and est.mainWidth == 2560 and est.offIndex == 1,
    "landscape window must pair with the landscape display as Mainhand")
window = {x = 1080, y = 1920}
est = manager:GetWindowEstimate("SIDE_BY_SIDE")
assert(est.mainIndex == 1 and est.mainWidth == 1440 and est.offIndex == 2,
    "portrait window must pair with the portrait display as Mainhand")

displays = {{x = 2560, y = 1440}, {x = 1440, y = 2560}, {x = 1280, y = 1024}}
window = {x = 2114, y = 1353}
assert(not manager:GetWindowEstimate().guessWidth, "do not guess which two of three displays to span")
est = manager:GetWindowEstimate("SIDE_BY_SIDE", 3, 2)
assert(est.mainIndex == 3 and est.mainWidth == 1280 and est.offIndex == 2)
assert(est.guessWidth == 2720 and est.guessHeight == 2560)
assert(not manager:GetWindowEstimate("STACKED", 2, 2).guessWidth)
displays[3] = nil

-- ManualDragGuide corner arrow indicator tests
local createdFrames = {}
function CreateFrame(kind, name, parent, template)
    local f = {kind = kind, name = name, parent = parent, template = template,
        shown = false, points = {}, scripts = {}, events = {}, textures = {}, children = {}, mouse = true}
    createdFrames[#createdFrames + 1] = f
    function f:SetSize(w, h) self.width, self.height = w, h end
    function f:GetSize() return self.width, self.height end
    function f:SetWidth(w) self.width = w end
    function f:SetHeight(h) self.height = h end
    function f:GetWidth() return self.width or 0 end
    function f:GetHeight() return self.height or 0 end
    function f:SetFrameStrata(s) self.strata = s end
    function f:EnableMouse(v) self.mouse = v end
    function f:SetBackdrop(b) self.backdrop = b end
    function f:SetBackdropColor(r, g, b, a) self.bgColor = {r, g, b, a} end
    function f:SetBackdropBorderColor(r, g, b, a) self.borderColor = {r, g, b, a} end
    function f:SetScale(s) self.scale = s end
    function f:GetScale() return self.scale or 1 end
    function f:ClearAllPoints() self.points = {} end
    function f:SetPoint(pt, rel, relPt, x, y) self.points[pt] = {pt = pt, rel = rel, relPt = relPt, x = x, y = y} end
    function f:GetPoint() local k, v = next(self.points); if v then return v.pt, v.rel, v.relPt, v.x, v.y end end
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false; if self.scripts.OnHide then self.scripts.OnHide(self) end end
    function f:IsShown() return self.shown end
    function f:RegisterEvent(e) self.events[e] = true end
    function f:SetScript(ev, fn) self.scripts[ev] = fn end
    function f:CreateTexture(_, layer)
        local t = {layer = layer, points = {}}
        function t:SetColorTexture(r, g, b, a) self.color = {r, g, b, a} end
        function t:SetTexture(r, g, b, a) self.texture = {r, g, b, a} end
        function t:ClearAllPoints() self.points = {} end
        function t:SetPoint(pt, rel, relPt, x, y) self.points[pt] = {pt = pt, rel = rel, relPt = relPt, x = x, y = y} end
        function t:SetSize(w, h) self.width, self.height = w, h end
        f.textures[#f.textures + 1] = t
        return t
    end
    function f:CreateFontString(_, _, font)
        local fs = {font = font, points = {}, shown = true}
        function fs:SetJustifyH() end
        function fs:SetWordWrap() end
        function fs:SetTextColor(r, g, b, a) self.textColor = {r, g, b, a} end
        function fs:SetText(t) self.text = t end
        function fs:GetText() return self.text end
        function fs:SetWidth(w) self.width = w end
        function fs:SetHeight(h) self.height = h end
        function fs:ClearAllPoints() self.points = {} end
        function fs:SetPoint(pt, rel, relPt, x, y) self.points[pt] = {pt = pt, rel = rel, relPt = relPt, x = x, y = y} end
        function fs:Show() self.shown = true end
        function fs:Hide() self.shown = false end
        function fs:IsShown() return self.shown end
        return fs
    end
    return f
end
assert(loadfile("Locales/enUS.lua"))("Offhand", addon)
assert(loadfile("UI/Themes.lua"))("Offhand", addon)
assert(loadfile("UI/Controls.lua"))("Offhand", addon)
assert(loadfile("UI/ManualDragGuide.lua"))("Offhand", addon)

local guide = addon.ManualDragGuide
local owner = {}
local estRight = {width = 2114, height = 1353, guessWidth = 4000, guessHeight = 2560}
assert(guide:Show(owner, "RIGHT", estRight))
assert(guide.frame:IsShown() and guide.frame.mouse == false and guide.hintFrame.mouse == false,
    "drag guide and opposite-corner hint must be click-through")
assert(guide.frame.points.BOTTOMRIGHT and guide.frame.arrow.direction == "RIGHT",
    "Offhand RIGHT anchors golden arrow at bottom-right pointing right")
assert(guide.hintFrame:IsShown() and guide.hintFrame.points.TOPLEFT
    and guide.hintFrame.arrow.direction == "LEFT" and guide.hintFrame.arrow.baseAnchor == "LEFT",
    "Offhand RIGHT shows opposite-corner Mainhand anchor hint at top-left with left-pointing arrow")
assert(guide.frame.tipText:IsShown() and guide.frame.scripts.OnUpdate,
    "while unspanned, show title-bar tip and animate arrow pulse")
guide.frame.scripts.OnUpdate(guide.frame, 0.225)
local _, _, _, ax = guide.frame.arrow:GetPoint()
local _, _, _, haxRight = guide.hintFrame.arrow:GetPoint()
assert(ax > guide.frame.arrow.baseX, "arrow animation pulses outward along drag axis")
assert(haxRight < guide.hintFrame.arrow.baseX, "anchor hint arrow pulses outward toward far Mainhand edge (RIGHT -> LEFT)")

assert(guide:Show(owner, "LEFT", estRight))
assert(guide.frame.points.BOTTOMLEFT and guide.frame.arrow.direction == "LEFT")
assert(guide.hintFrame:IsShown() and guide.hintFrame.points.TOPRIGHT
    and guide.hintFrame.arrow.direction == "RIGHT" and guide.hintFrame.arrow.baseAnchor == "RIGHT",
    "Offhand LEFT shows opposite-corner anchor hint at top-right with right-pointing arrow")
guide.frame.scripts.OnUpdate(guide.frame, 0.225)
local _, _, _, haxLeft = guide.hintFrame.arrow:GetPoint()
assert(haxLeft > guide.hintFrame.arrow.baseX, "anchor hint arrow pulses outward toward far Mainhand edge (LEFT -> RIGHT)")

assert(guide:Show(owner, "TOP", {width = 2114, height = 1353, guessWidth = 2560, guessHeight = 4000}))
assert(guide.frame.points.TOP and guide.frame.arrow.direction == "UP")
assert(not guide.hintFrame:IsShown(), "stacked layouts omit horizontal corner anchor hint")

assert(guide:Show(owner, "BOTTOM", {width = 2114, height = 1353, guessWidth = 2560, guessHeight = 4000}))
assert(guide.frame.points.BOTTOM and guide.frame.arrow.direction == "DOWN")
assert(not guide.hintFrame:IsShown())

-- Settling within 3% of the 2-display estimate switches to green ready state,
-- including bordered Windows spans (e.g. 3999x2480 with titlebar/taskbar chrome vs 4000x2560).
assert(guide:Show(owner, "RIGHT", {width = 3990, height = 2555, guessWidth = 4000, guessHeight = 2560}))
assert(guide.ready and guide.frame.title:GetText() == addon.L.MANUAL_DRAG_READY_TITLE)
assert(not guide.frame.tipText:IsShown() and not guide.hintFrame:IsShown() and not guide.frame.scripts.OnUpdate,
    "ready state hides tips, stops animation, and leaves guide steady")
assert(guide:Show(owner, "LEFT", {width = 3999, height = 2480, guessWidth = 4000, guessHeight = 2560}))
assert(guide.ready, "bordered full-span Windows height must satisfy manual drag ready threshold")

-- Without a 2-display estimate, 15% growth along the drag axis marks ready
guide:ResetSession()
assert(guide:Show(owner, "RIGHT", {width = 1920, height = 1080}))
assert(not guide.ready)
assert(guide:Show(owner, "RIGHT", {width = 2050, height = 1080}))
assert(not guide.ready, "small window growth (<15%) stays in dragging state")
assert(guide:Show(owner, "RIGHT", {width = 2300, height = 1080}))
assert(guide.ready, "15%+ horizontal growth marks ready when no 2-display estimate exists")
guide:ResetSession()
assert(guide:Show(owner, "TOP", {width = 1920, height = 1080}))
assert(not guide.ready)
assert(guide:Show(owner, "TOP", {width = 1920, height = 1300}))
assert(guide.ready, "15%+ vertical growth marks ready when stacked without estimate")

-- ULTRAWIDE, combat, and world-leave hide the drag guide
assert(not guide:Show(owner, "ULTRAWIDE", estRight) and not guide.frame:IsShown() and not guide.hintFrame:IsShown())
assert(guide:Show(owner, "RIGHT", estRight))
combat = true
assert(not guide:Show(owner, "RIGHT", estRight) and not guide.frame:IsShown())
combat = false
assert(guide:Show(owner, "RIGHT", estRight))
guide.frame.scripts.OnEvent(guide.frame, "PLAYER_REGEN_DISABLED")
assert(not guide.frame:IsShown() and not guide.hintFrame:IsShown())

-- First-run wizard selection and its deliberate reload.
window = {x = 2114, y = 1353}
displays = {{x = 2560, y = 1440}, {x = 1440, y = 2560}}
UIParent = {GetWidth = function() return window.x end, GetHeight = function() return window.y end}
GetPhysicalScreenSize = function() return window.x, window.y end
local function reload()
    local a = {}
    for _, file in ipairs({"Config", "ManualCanvas", "ManualWindowLayout", "Viewport", "SetupPlacement"}) do
        assert(loadfile("Core/" .. file .. ".lua"))("Offhand", a)
    end
    a.db = OffhandDB.profiles.Test
    a.Onboarding = {GetWindowedState = function() return mode end}
    return a
end
local function fresh()
    OffhandCharDB = {}
    OffhandDB = {onboarding = {setupMethod = "MANUAL"}, profiles = {Test = {enabled = false}},
        manualCanvasSchema = 1, manualCanvases = {}, preferredGeometrySource = "MANUAL"}
    return reload()
end
local a = fresh()
local horizontal = a.ManualCanvas:GetWindowEstimate("SIDE_BY_SIDE", 1, 2)
assert(horizontal.canSeedLayout and a.ManualCanvas:StageWindowLayout(horizontal, "LEFT"))
assert(not a.Viewport:GetManualPreviewMetrics(true).manualWindowLayout, "single-monitor clamp cannot seed the split")
assert(a.SetupPlacement:AcknowledgeSpan() and a.SetupPlacement:RequestReload())
assert(not OffhandCharDB.manualWindowLayoutDraft)
a.ManualCanvas:StageWindowLayout(nil)
assert(not a.db.layoutPreset and not next(OffhandDB.manualCanvases), "cancelling never applies a seed")
assert(a.ManualCanvas:StageWindowLayout(horizontal, "LEFT"))
window = {x = 4000, y = 2560}
local preview = a.Viewport:GetManualPreviewMetrics(true)
assert(preview.gamePixelLeft == 0 and preview.gamePixelWidth == 2560 and preview.gamePixelHeight == 1440
    and preview.workspacePixelLeft == 2560 and preview.workspacePixelWidth == 1440)
assert(not a.Viewport:GetManualPreviewMetrics().manualWindowLayout and not a.db.layoutPreset)
assert(a.SetupPlacement:AcknowledgeSpan() and a.SetupPlacement:RequestReload())
assert(OffhandCharDB.manualWindowLayoutDraft and not a.db.layoutPreset)
a = reload()
assert(a.SetupPlacement:GetStage() == "CONFIRM")
preview = a.Viewport:GetManualPreviewMetrics(true)
assert(preview.manualWindowLayout and preview.gamePixelWidth == 2560)
assert(a.ManualCanvas:RememberFromMetrics(preview, nil, "MANUAL"))
assert(a.db.primaryPosition == "LEFT" and a.db.deckWidthRatio == .36 and a.db.gameHeightRatio == .5625
    and not OffhandCharDB.manualWindowLayoutDraft and a.Viewport:GetMetrics().gamePixelWidth == 2560)
assert(not a.ManualCanvas:StageWindowLayout(horizontal, "RIGHT"), "an existing manual canvas retains ownership")

local function checkRoleSwap(addon, newMain, oldMain)
    local original = addon.Viewport:GetMetrics()
    local function equalRect(m, role, referenceRole)
        for _, dimension in ipairs({"Left", "Bottom", "Width", "Height"}) do
            assert(m[role .. "Pixel" .. dimension] == original[referenceRole .. "Pixel" .. dimension],
                role .. dimension .. " must agree with the calibrated physical " .. referenceRole .. " rectangle")
        end
    end
    addon.ManualCanvas:SelectLayout(addon.db.layoutPreset, newMain)
    addon = reload()
    local swapped = addon.Viewport:GetMetrics()
    equalRect(swapped, "game", "workspace")
    equalRect(swapped, "workspace", "game")
    addon.ManualCanvas:SelectLayout(addon.db.layoutPreset, oldMain)
    local restored = reload().Viewport:GetMetrics()
    equalRect(restored, "game", "game")
    equalRect(restored, "workspace", "workspace")
end
a.db.deckWidthRatio, a.db.gameBottomPixels, a.db.aspectRatioMode = .38, 17, "16_9"
checkRoleSwap(a, "RIGHT", "LEFT")
assert(a.db.aspectRatioMode == "16_9", "returning the game to its screen preserves its aspect setting")

a = fresh()
window = {x = 2560, y = 4000}
local stacked = a.ManualCanvas:GetWindowEstimate("STACKED", 1, 2)
assert(a.ManualCanvas:StageWindowLayout(stacked, "BOTTOM"))
preview = a.Viewport:GetManualPreviewMetrics(true)
assert(preview.gamePixelHeight == 1440 and preview.workspacePixelBottom == 1440
    and preview.workspacePixelWidth == 1440 and preview.workspacePixelLeft == 1120)
assert(a.ManualCanvas:RememberFromMetrics(preview, nil, "MANUAL"))
assert(a.db.layoutPreset == "STACKED_VERTICAL" and a.db.primaryPosition == "BOTTOM" and a.db.deckWidthRatio == .64)
local active = reload().Viewport:GetMetrics()
assert(active.workspacePixelLeft == 1120 and active.workspacePixelWidth == 1440)
checkRoleSwap(a, "TOP", "BOTTOM")
a.db.gameLeftPixels, a.db.deckWidthRatio = 40, .61
checkRoleSwap(a, "TOP", "BOTTOM")
a = fresh()
a.db.deckWidthRatio = .451
assert(not a.ManualCanvas:GetWindowEstimate().canSeedLayout and not a.ManualCanvas:StageWindowLayout(stacked, "TOP"))
assert(a.db.deckWidthRatio == .451 and not a.db.layoutPreset)

-- Bordered Windows mixed-height manual span (e.g. 3995x2480 across 2560x1440 + 1440x2560)
-- must cap Mainhand height for taskbar/titlebar chrome so top HUD elements do not enter the void.
do
    local oldWindow, oldDisplays = window, displays
    displays = {{x = 2560, y = 1440}, {x = 1440, y = 2560}}
    window = {x = 3995, y = 2480}
    UIParent = {GetWidth = function() return window.x end, GetHeight = function() return window.y end}
    GetPhysicalScreenSize = function() return window.x, window.y end
    a = fresh()
    a.db.enabled = true
    a.db.layoutPreset = "PORTRAIT_LEFT_LANDSCAPE_RIGHT"
    a.db.primaryPosition = "RIGHT"
    a.db.deckWidthRatio = 0.36
    a.db.gameBottomPixels = 0
    a.db.aspectRatioMode = "16_9"
    local m169 = a.Viewport:GetMetrics(true)
    assert(m169.gamePixelWidth == 2557 and m169.gamePixelHeight == 1390,
        "16:9 bordered mixed-height span must cap height to 1390 (observed: " .. tostring(m169.gamePixelHeight) .. ")")
    a.db.aspectRatioMode = "21_9"
    local m219 = a.Viewport:GetMetrics(true)
    assert(m219.gamePixelHeight == 1096, "21:9 remains shorter than cap and keeps exact aspect height")
    a.db.aspectRatioMode = "FILL"
    a.db.gameHeightRatio = 1
    local mFill = a.Viewport:GetMetrics(true)
    assert(mFill.gamePixelHeight == 2480, "explicit full Fill Height must remain uncapped")
    a.db.gameHeightRatio = 0.5625
    local mSeed = a.Viewport:GetMetrics(true)
    assert(mSeed.gamePixelHeight == 1390, "seeded 16:9 gameHeightRatio on bordered mixed-height caps to 1390")
    -- When Mainhand is the taller portrait side (width ~ 1440), height stays uncapped.
    a.db.primaryPosition = "LEFT"
    a.db.deckWidthRatio = 0.64 -- Mainhand = portrait left (1438px wide), height should not be capped at 1390
    a.db.aspectRatioMode = "FILL"
    a.db.gameHeightRatio = 1
    local mPortrait = a.Viewport:GetMetrics(true)
    assert(mPortrait.gamePixelHeight == 2480)
    a.db.aspectRatioMode = "CUSTOM"
    a.db.customAspectRatio = 1438 / 2000
    local mPortraitCustom = a.Viewport:GetMetrics(true)
    assert(mPortraitCustom.gamePixelHeight == 2000,
        "tall portrait Mainhand height must not be capped by landscape display height")
    -- Borderless exact span (4000x2560, chromeY=0) must remain 1440 untouched.
    window = {x = 4000, y = 2560}
    a.db.primaryPosition = "RIGHT"
    a.db.deckWidthRatio = 0.36
    a.db.aspectRatioMode = "16_9"
    local mBorderless = a.Viewport:GetMetrics(true)
    assert(mBorderless.gamePixelHeight == 1440, "borderless mixed-height span must stay 1440")
    window, displays = oldWindow, oldDisplays
end
print("PASS: read-only window estimates, ManualDragGuide corner arrow indicator, and manual layout seeding")
