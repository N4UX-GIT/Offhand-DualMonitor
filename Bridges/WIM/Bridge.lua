-- WIM (WoW Instant Messenger) bridge (built into Offhand).
-- WIM opens its history viewer, WIM3_HistoryFrame (Modules/History.lua), and
-- its filter editor, WIM3_FilterFrame (Modules/Filters.lua), with one anchor
-- on UIParent's centre until the player moves them (Sources/EditMode.lua keeps
-- the stock centred spot while the saved position is unset). With Offhand
-- spanning UIParent across monitors, that centre is the seam between them.
-- This file moves each of them to the centre of the game rectangle while it
-- still sits at WIM's default (or where this file last put it). Both are built
-- on first open, so the next refresh picks them up. A dragged window is saved
-- by WIM as an absolute spot and is left alone.
-- WIM's "expose" border (Modules/Expose.lua), a dark frame drawn around the
-- screen's edges while WIM hides its windows in combat, fills UIParent and so
-- runs around every monitor. While Offhand is spanned this file anchors it to
-- the game rectangle instead (Shared.NewRectFitter), and gives it back WIM's
-- own SetAllPoints() when not spanned. It is purely visual and takes no mouse
-- input; it is not touched while something else has re-anchored it.
-- Left alone: the message windows. WIM places them from an absolute spot
-- measured from the left edge of its full-screen container WIM_UIParent
-- (Sources/WindowHandler.lua winLoc, default 217,664), saved the same way when
-- the player moves them, which is not a default anchor this file can follow.
-- Also left alone: the menus that open toward the screen centre
-- (Sources/ContextMenu.lua) and the minimap button.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("WIM") then return end

-- frame name -> { point, relativePoint, x, y }: WIM's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    WIM3_HistoryFrame = { "CENTER", "CENTER", 0, 0 },   -- Modules/History.lua (historyLoc unset)
    WIM3_FilterFrame = { "CENTER", "CENTER", 0, 0 },    -- Modules/Filters.lua (filterLoc unset)
})
local bridge = {}

-- Modules/Expose.lua: the expose border fills UIParent (SetAllPoints()).
local rect = Shared.NewRectFitter({
    Expose = "WIM_UIParent_Expose",
}, "WIM")

function bridge:Refresh(reason)
    fitter:Refresh()
    rect:Refresh()
end

function bridge:GetDiagnostics()
    local state = rect:State("Expose")
    if state == "wait" or state == "error" then state = "-" end   -- not fitted this time
    return Shared.Describe("WIMAnchors", fitter) .. " WIMExpose=" .. state .. "/" .. tostring(rect.fits)
end

if Shared.Register("WIM", bridge, fitter) then bridge:Refresh("load") end
