-- Forever Leveling BiS bridge (built into Offhand).
-- Forever Leveling BiS places its windows on UIParent's top, top right corner or centre. With
-- Offhand, UIParent spans every monitor, so those spots land on the seam between monitors or on
-- the far monitor instead of the game monitor:
-- - the main window ForeverLevelingBiSFrame (UI.lua: TOP -> UIParent TOP 0,-120 in screen units,
--   written as -120 / its Scale setting; also UI.ResetPosition),
-- - the wish list tracker ForeverLevelingBiSWishList (WishList.lua: TOPRIGHT -> UIParent TOPRIGHT
--   -90,-330, also divided by its own scale, while no position is saved),
-- - the What's new window ForeverLevelingBiSWhatsNew (WhatsNew.lua: CENTER 0,80),
-- - the tooltip editor ForeverLevelingBiSTooltipEditor (TooltipEditor.lua Create: TOP 0,-110),
-- - the wish toast ForeverLevelingBiSWishToast (WishToast.lua Create: TOP 0,-150; Step sets it
--   again on every frame at TOP 0,(rise - 150) / its scale while it pops in and fades up), so
--   that spot works the offsets out from the toast's own age, fade start and scale and has
--   refit = true: the fitter post-hooks its SetPoint and moves it again at once.
-- This file moves each of them to the same spot of the game rectangle while it still sits at the
-- addon's default (or where this file last put it). For the two scaled defaults the spot divides
-- the offsets by the frame's own scale, as the addon does.
-- The tooltip editor's dim layer (TooltipEditor.lua Create: SetAllPoints(UIParent), kept as
-- ForeverLevelingBiSTooltipEditor.dim) would shade every monitor; while spanned it is anchored
-- to the game rectangle instead, and gets SetAllPoints(UIParent) back when not spanned.
-- A window the player dragged is left alone; the addon then saves it as TOPLEFT (main window) or
-- by its nearer top corner (wish list), and holds a dragged tooltip editor as TOPLEFT. Not
-- handled here: the side panels' docking side and the item tooltip side, both picked against
-- UIParent's full width (UI.lua DockSides, SideDock.lua and the tooltip placement), the quest
-- tooltip side picked from the cursor against half of UIParent's width (QuestPanel.lua), the
-- unnamed confirm boxes and leaf animation layer (WeightsEditor.lua, Widgets.lua, WishList.lua),
-- which are kept in the addon's private tables, and the inspect panel's stand-alone anchor
-- (InspectPanel.lua: TOPLEFT 16,-116, used only when the Inspect window is parked by a UI addon
-- whose own window is not found), a file-local with no way to reach it.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("ForeverLevelingBiS") then return end

-- A default the addon divides by the frame's own scale (the factory offsets while it has none).
local function scaled(x, y)
    return function(frame)
        local scale = frame:GetScale()
        if type(scale) ~= "number" or scale <= 0 then return x, y end
        return x / scale, y / scale
    end
end

-- WishToast.lua Step: TOP 0,(rise - TOP) / scale, rise = RISE * (age - till) / OUT while fading,
-- with TOP = 150, RISE = 16 and OUT = 0.6. age and till are kept on the toast.
local function toastDefault(frame)
    local scale = frame:GetScale()
    if type(scale) ~= "number" or scale <= 0 then scale = 1 end
    local age, till, rise = frame.age, frame.till, 0
    if type(age) == "number" and type(till) == "number" and age >= till then
        rise = 16 * (age - till) / 0.6
    end
    return 0, (rise - 150) / scale
end

local fitter = Shared.NewAnchorFitter({
    ForeverLevelingBiSFrame = { "TOP", "TOP", 0, -120, default = scaled(0, -120) },                 -- UI.lua
    ForeverLevelingBiSWishList = { "TOPRIGHT", "TOPRIGHT", -90, -330, default = scaled(-90, -330) }, -- WishList.lua
    ForeverLevelingBiSWhatsNew = { "CENTER", "CENTER", 0, 80 },                                      -- WhatsNew.lua
    ForeverLevelingBiSTooltipEditor = { "TOP", "TOP", 0, -110 },                                     -- TooltipEditor.lua Create
    ForeverLevelingBiSWishToast = { "TOP", "TOP", 0, -150, default = toastDefault, refit = true },   -- WishToast.lua Create, Step
})

-- TooltipEditor.lua Create: the unnamed dim layer, frame.dim on the editor.
local rect = Shared.NewRectFitter({
    TooltipDim = { get = function()
        local editor = _G.ForeverLevelingBiSTooltipEditor
        local dim = type(editor) == "table" and editor.dim
        return type(dim) == "table" and dim or nil
    end },
}, "ForeverLevelingBiS")
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
    rect:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("ForeverLevelingBiSAnchors", fitter) .. " " .. rect:Describe("ForeverLevelingBiS")
end

Shared.Start("ForeverLevelingBiS", bridge, fitter)
