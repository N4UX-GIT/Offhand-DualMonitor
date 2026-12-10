-- Narcissus bridge (built into Offhand).
-- Narcissus hides the interface and draws its character pane on parentless frames placed against
-- UIParent. With Offhand, UIParent spans every monitor, so:
-- - the reference frame Narci_GuideLineFrame (Narcissus.xml; sized by
--   Narci_GuideLineFrame_OnSizing in Main.lua) is a 16:9-wide strip anchored TOP and BOTTOM on
--   UIParent's centre whenever WorldFrame's aspect at sizing time is not 1.78, which is always the
--   case on a side-by-side span. The equipment slots, stats (Narci_Attribute), sticker container,
--   storyboard, quest item display and settings window all hang off it and its two virtual lines,
--   so the whole pane sits on the seam while the character model (anchored to WorldFrame) is drawn
--   on the game monitor;
-- - dialogs and corner widgets sit on UIParent's centre, top or bottom-left corner:
--   Narci_ExitConfirmationDialog (Modules/PhotoMode/ExitConfirmationDialog.xml),
--   Narci_MsgAlertContainer (Modules/MsgAlert/Alert.xml), NarciScreenshotToolbar
--   (Modules/ScreenshotTool/ScreenshotTool.xml, re-anchored by Toolbar.lua), NarciSharedStaticPopup
--   (Widgets/StaticPopup.lua), NarciDressingRoomTaintAlertFrame (Modules/DressingRoom/TaintPopup.lua),
--   the unnamed generic taint alert (Modules/AddOnError/AddOnError.lua), NarciOutfitShowcase
--   (Modules/Showcase/Showcase.xml) and NarciPhotoModeLightingPresetFrame
--   (Modules/PhotoModeNew/LightingPreset.xml);
-- - two purely visual layers fill the whole window: the vignette Narci_Vignette (Narcissus.xml)
--   and the black capture backdrop Narci_FullScreenAlphaChannel (Modules/PhotoMode/PhotoMode.xml).
-- This file moves the dialogs and widgets to the same spot of the game rectangle while they sit at
-- Narcissus's default (or where this file last put it), fits the two visual layers to the game
-- rectangle (Shared.NewRectFitter), and re-centres the guide strip on the game rectangle: its TOP
-- and BOTTOM anchors move to the game rectangle's top and bottom centre, after every sizing call
-- (a post-hook) and on refreshes, while it still has Narcissus's own TOP/BOTTOM 0,0 anchors (or
-- the ones this file gave it). The strip keeps the width Narcissus gave it: Narcissus places the
-- right virtual line from that width (Main.lua), so a width set from outside would put the
-- right-hand column out of step with it. Not moved in combat (secure slot buttons hang off it).
-- Left alone: the guide frame while it fills UIParent (a 16:9 WorldFrame at load); the photo mode
-- panel Narci_ModelSettings (Modules/PhotoMode/PhotoMode.xml, PlayerModel.lua: a CENTER anchor on a
-- guide line and a BOTTOM anchor on UIParent at once); NarciTextOverlayContainer and Narci_Character
-- (full-window frames that hold balloons, edit boxes and slot buttons); the letterbox bars and the
-- screen tint (Filters/Letterbox.xml, Filters/CameraEffect.lua, anchored to UIParent and sized from
-- the whole screen); the top message, AFK countdown, spell visual tutorial and wardrobe model
-- container (unnamed locals of Widgets/TopMessageFrame.lua, Modules/AFKScreen/AFKScreen.xml,
-- Modules/PhotoMode/SpellVisualBrowser_Tutorial.lua and PlayerModel.lua); and the screen sums
-- SettingsFrame.lua and Modules/PhotoMode/SpeechBalloon.lua take once at load into locals.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("Narcissus") then return end

local toolbarY = 0          -- the y Narcissus last gave the toolbar: 0 shown, -80 tucked away
local taintAlert            -- the unnamed generic taint alert, once it has been shown

-- frame name -> { point, relativePoint, x, y }: Narcissus's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    Narci_ExitConfirmationDialog = { "CENTER", "CENTER", 0, 15 },               -- Modules/PhotoMode/ExitConfirmationDialog.xml
    Narci_MsgAlertContainer = { "BOTTOMLEFT", "BOTTOMLEFT", 0, 0 },             -- Modules/MsgAlert/Alert.xml
    NarciScreenshotToolbar = { "BOTTOMLEFT", "BOTTOMLEFT", 0, 0, refit = true,  -- Modules/ScreenshotTool/Toolbar.lua UpdateAnchor, FadeIn, FadeOut
        default = function() return 0, toolbarY end },
    NarciSharedStaticPopup = { "TOP", "TOP", 0, -135, refit = true },           -- Widgets/StaticPopup.lua FindBestPosition
    NarciDressingRoomTaintAlertFrame = { "TOP", "TOP", 0, -135, refit = true }, -- Modules/DressingRoom/TaintPopup.lua ShowFrame
    NarciOutfitShowcase = { "CENTER", "CENTER", 0, 0 },                         -- Modules/Showcase/Showcase.xml
    NarciPhotoModeLightingPresetFrame = { "CENTER", "CENTER", 0, 0 },           -- Modules/PhotoModeNew/LightingPreset.xml
})
local bridge = {}

-- Modules/AddOnError/AddOnError.lua: made on the first blocked action from a template whose mixin
-- is the global NarciGenericTaintAlertFrameMixin; ShowFrame anchors it TOP 0,-135 (or under
-- StaticPopup1) before every show.
local TAINT = "NarciGenericTaintAlert"
local TAINT_SPOT = { "TOP", "TOP", 0, -135, refit = true,
    get = function() return type(taintAlert) == "table" and taintAlert or nil end }

local function onTaintShown(frame)
    if type(frame) ~= "table" or type(frame.GetPoint) ~= "function" then return end
    taintAlert = frame
    if not fitter:Add(TAINT, TAINT_SPOT) then fitter:Fit(TAINT) end
end

-- Toolbar.lua calls SetPoint("BOTTOMLEFT", 0, y); the fitter calls SetPoint(point, UIParent, ...).
-- Hooked ahead of the fitter's own SetPoint hook, so the default is current when that one fits.
local function noteToolbarY(_, point, x, y)
    if point == "BOTTOMLEFT" and type(x) == "number" and type(y) == "number" then toolbarY = y end
end

-- Narcissus.xml, Modules/PhotoMode/PhotoMode.xml: purely visual, no mouse, nothing anchored inside.
local rect = Shared.NewRectFitter({
    Vignette = "Narci_Vignette",
    AlphaChannel = "Narci_FullScreenAlphaChannel",
})

-- ---------------------------------------------------------------------
-- The guide strip
-- ---------------------------------------------------------------------

local GUIDE = "Narci_GuideLineFrame"
local guideGiven            -- { x, yTop, yBottom } this file last wrote, nil while at 0,0
local guideState, guideFits, guideBusy = "-", 0, false

-- The TOP and BOTTOM anchors as { x, y }, or nil and the frame's shape.
local function stripOf(f)
    if f:GetNumPoints() ~= 2 then return nil, nil, "other" end
    local got = {}
    for i = 1, 2 do
        local point, rel, relPoint, x, y = f:GetPoint(i)
        if point ~= relPoint or (rel ~= nil and rel ~= UIParent) then return nil, nil, "other" end
        got[point] = { x, y }
    end
    if got.TOP and got.BOTTOM then return got.TOP, got.BOTTOM end
    return nil, nil, (got.TOPLEFT and got.BOTTOMRIGHT) and "fill" or "other"
end

local function fitGuide()
    local f = _G[GUIDE]
    if type(f) ~= "table" or type(f.GetPoint) ~= "function" then return "-" end
    if f.IsForbidden and f:IsForbidden() then return "-" end
    if InCombatLockdown() then return "wait" end   -- secure slot buttons use the guide
    local top, bottom, shape = stripOf(f)
    if not top then
        guideGiven = nil
        return shape
    end
    local g, Near = guideGiven, Shared.Near
    local own = Near(top[1], 0) and Near(top[2], 0) and Near(bottom[1], 0) and Near(bottom[2], 0)
    local ours = g ~= nil and Near(top[1], g[1]) and Near(top[2], g[2]) and Near(bottom[1], g[1]) and Near(bottom[2], g[3])
    if not (own or ours) then
        guideGiven = nil
        return "other"
    end
    local scale, base = f:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if type(scale) ~= "number" or scale <= 0 or type(base) ~= "number" or base <= 0 then return "-" end
    local k = base / scale                           -- SetPoint offsets are in the frame's own units
    local dx, dyTop = Shared.PointDelta("TOP")
    local _, dyBottom = Shared.PointDelta("BOTTOM")
    local x, yTop, yBottom = dx * k, dyTop * k, dyBottom * k
    if not (Near(top[1], x) and Near(top[2], yTop) and Near(bottom[1], x) and Near(bottom[2], yBottom)) then
        f:ClearAllPoints()                             -- the width Narcissus set stays
        f:SetPoint("TOP", UIParent, "TOP", x, yTop)
        f:SetPoint("BOTTOM", UIParent, "BOTTOM", x, yBottom)
        guideFits = guideFits + 1
    end
    if Near(x, 0) and Near(yTop, 0) and Near(yBottom, 0) then
        guideGiven = nil                             -- back at Narcissus's own anchors
        return "screen"
    end
    guideGiven = { x, yTop, yBottom }
    return "game"
end

-- Never re-entered: a call made while a fit is writing the anchors is dropped.
local function refitGuide()
    if guideBusy then return end
    guideBusy = true
    local ok, state = pcall(fitGuide)
    guideBusy = false
    guideState = ok and state or "error"
end

-- ---------------------------------------------------------------------
-- Bridge
-- ---------------------------------------------------------------------

function bridge:Refresh(reason)
    Shared.HookOnce(_G.NarciScreenshotToolbar, "SetPoint", "Narcissus", noteToolbarY)
    Shared.HookOnce(_G.NarciGenericTaintAlertFrameMixin, "ShowFrame", "Narcissus", onTaintShown)
    -- Main.lua: SetUltraWideFrameOffset and the Baseline Offset slider call the global by name.
    Shared.HookOnce(nil, "Narci_GuideLineFrame_OnSizing", "Narcissus", refitGuide)
    fitter:Refresh()
    rect:Refresh()
    refitGuide()
end

function bridge:GetDiagnostics()
    return Shared.Describe("NarcissusAnchors", fitter) .. " " .. rect:Describe("Narcissus")
        .. " NarcissusGuide=" .. guideState .. "/" .. tostring(guideFits)
end

if Shared.Register("Narcissus", bridge, fitter) then bridge:Refresh("load") end
