-- Guidelime bridge (built into Offhand).
-- Guidelime creates its windows without names but publishes three of them as globals itself, and
-- places them on UIParent, which with Offhand spans every monitor:
-- - the guide window GuidelimeWindow (MainWindow.lua MW.showMainFrame: RIGHT on UIParent's
--   RIGHT at mainFrameX, mainFrameY, 0,0 by default in Guidelime.lua; Options.lua reset), on
--   the right edge of the rightmost monitor,
-- - the waypoint arrow GuidelimeArrow (Map.lua: TOP at arrowX, arrowY, 0,-20 by default;
--   Options.lua reset), on the seam,
-- - the ongoing steps window GuidelimeOngoingWindow in "movable" mode (MainWindow.lua
--   MW.updateMainFrame: CENTER at ongoingFrameX, ongoingFrameY on every update; Options.lua
--   sets 0,0 when the player picks that mode), on the seam.
-- This file moves each of them to the same spot of the game rectangle while it still sits at
-- the addon's default (or where this file last put it), and fits the ongoing steps window again
-- at once after the addon re-anchors it.
-- Both windows store their current anchor on every left mouse-up, a plain click on a step
-- included (MainWindow.lua saveFramePosition, from onMouseUp, which stores math.floor of the
-- offsets), and the arrow on every mouse-up (Map.lua OnMouseUp). For a frame this file moved,
-- those are its offsets, not the player's; while it still holds the frame and the stored values
-- are exactly the ones its offsets give, this file writes the default back to GuidelimeDataChar.
-- Left alone: frames the player dragged and their saved spots; the ongoing steps window pinned
-- above or below the guide window (anchored to it); the guides list, the editor and the message
-- popups (unnamed, held only in the addon's private tables: Guides.lua, Editor.lua, Frames.lua);
-- the target and item buttons (secure children of the guide window: ActionButtons.lua); menus
-- (Bridges/LibUIDropDownMenu), map pins, options pages and the minimap button. The guide window
-- holds secure buttons, so the shared fitter never moves it in combat.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("Guidelime") then return end

-- GuidelimeDataChar: the per-character saved variable (Guidelime-Camelot.toc).
local function data()
    local d = _G.GuidelimeDataChar
    return type(d) == "table" and d or nil
end

-- saveFramePosition (MainWindow.lua) stores the relative point and math.floor of the offsets. The
-- stored values are the fitter's when they are the floor of the frame's current offsets: those
-- offsets are then returned, so the helper compares the fitter's own numbers.
local function flooredSaved(relKey, xKey, yKey, relative)
    return {
        read = function(frame)
            local d = data()
            if not d or d[relKey] ~= relative or type(frame) ~= "table" or type(frame.GetPoint) ~= "function" then
                return nil
            end
            local _, _, _, x, y = frame:GetPoint(1)
            if type(x) ~= "number" or type(y) ~= "number" then return nil end
            if d[xKey] ~= math.floor(x) or d[yKey] ~= math.floor(y) then return nil end
            return x, y
        end,
        write = function(x, y)
            local d = data()
            if d then d[xKey], d[yKey] = x, y end
        end,
    }
end

-- frame name -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    GuidelimeWindow = { "RIGHT", "RIGHT", 0, 0,                               -- MainWindow.lua MW.showMainFrame, Options.lua reset
        saved = flooredSaved("mainFrameRelative", "mainFrameX", "mainFrameY", "RIGHT") },
    GuidelimeArrow = { "TOP", "TOP", 0, -20,                                  -- Map.lua, Options.lua reset
        saved = {
            read = function()
                local d = data()
                if d and d.arrowRelative == "TOP" and type(d.arrowX) == "number" and type(d.arrowY) == "number" then
                    return d.arrowX, d.arrowY
                end
            end,
            write = function(x, y)
                local d = data()
                if d then d.arrowX, d.arrowY = x, y end
            end,
        } },
    GuidelimeOngoingWindow = { "CENTER", "CENTER", 0, 0, refit = true,        -- MainWindow.lua MW.updateMainFrame (movable), Options.lua
        saved = flooredSaved("ongoingFrameRelative", "ongoingFrameX", "ongoingFrameY", "CENTER") },
})
-- Popup recovery can replace RIGHT and TOP with CENTER before the first
-- refresh on a shorter Mainhand. Resolve both anonymous frames by identity
-- since Guidelime can create the arrow long after opening the guide.
local bridge = {
    data = {
        frameRules = {
            preservePopup = { { identity = { "GuidelimeWindow", "GuidelimeArrow" } } },
        },
    },
}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("GuidelimeAnchors", fitter)
end

if Shared.Register("Guidelime", bridge, fitter) then bridge:Refresh("load") end
