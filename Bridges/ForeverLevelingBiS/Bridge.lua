-- Forever Leveling BiS bridge (built into Offhand).
-- Forever Leveling BiS places its windows on UIParent's top, top right corner or centre. With
-- Offhand, UIParent spans every monitor, so those spots land on the seam between monitors or on
-- the far monitor instead of the game monitor:
-- - the main window ForeverLevelingBiSFrame (UI.lua: TOP -> UIParent TOP 0,-120 in screen units,
--   written as -120 / its Scale setting; also UI.ResetPosition),
-- - the wish list tracker ForeverLevelingBiSWishList (WishList.lua: TOPRIGHT -> UIParent TOPRIGHT
--   -90,-330, also divided by its own scale, while no position is saved),
-- - the What's new window ForeverLevelingBiSWhatsNew (WhatsNew.lua: CENTER 0,80).
-- This file moves each of them to the same spot of the game rectangle while it still sits at the
-- addon's default (or where this file last put it). For the two scaled defaults it divides the
-- offsets by the frame's own scale, as the addon does.
-- A window the player dragged is left alone; the addon then saves it as TOPLEFT (main window) or
-- by its nearer top corner (wish list). Not handled here: the side panels' docking side and the
-- item tooltip side, both picked against UIParent's full width (UI.lua DockSides and the tooltip
-- placement), the quest tooltip side picked from the cursor against half of UIParent's width
-- (QuestPanel.lua), the unnamed confirm boxes and leaf animation layer (WeightsEditor.lua,
-- Widgets.lua, WishList.lua), which are kept in the addon's private tables.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("ForeverLevelingBiS") then return end

local fitter = Shared.NewAnchorFitter({
    ForeverLevelingBiSFrame = { "TOP", "TOP", 0, -120 },                -- UI.lua (y / frame:GetScale())
    ForeverLevelingBiSWishList = { "TOPRIGHT", "TOPRIGHT", -90, -330 }, -- WishList.lua (x, y / frame:GetScale())
    ForeverLevelingBiSWhatsNew = { "CENTER", "CENTER", 0, 80 },         -- WhatsNew.lua
})
-- The factory offsets of the defaults the addon divides by the frame's own scale.
local SCALED = {
    ForeverLevelingBiSFrame = { 0, -120 },
    ForeverLevelingBiSWishList = { -90, -330 },
}
local bridge = {}

local function scaleDefaults()
    for name, base in pairs(SCALED) do
        local frame = _G[name]
        if type(frame) == "table" and type(frame.GetScale) == "function" then
            local scale = frame:GetScale()
            if type(scale) == "number" and scale > 0 then
                local spot = fitter.spots[name]
                spot[3], spot[4] = base[1] / scale, base[2] / scale
            end
        end
    end
end

function bridge:Refresh(reason)
    pcall(scaleDefaults)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("ForeverLevelingBiSAnchors", fitter)
end

if Shared.Register("ForeverLevelingBiS", bridge, fitter) then bridge:Refresh("load") end
