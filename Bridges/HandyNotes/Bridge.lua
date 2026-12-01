-- HandyNotes bridge (built into Offhand).
-- HandyNotes opens its "Add Handy Note" / "Edit Handy Note" window HNEditFrame
-- (HandyNotes_EditFrame.lua) with one anchor at the bottom middle of UIParent,
-- 90 up. With Offhand, UIParent spans every monitor, so that spot is on the
-- seam between monitors. While the window still sits at HandyNotes' own
-- default (or where this file last put it) it is moved to the bottom middle of
-- the game rectangle. HandyNotes reparents the window to the world map while
-- the map is open (its OnShow); the anchor stays on UIParent, so the move
-- follows either parent's scale.
--
-- Left alone: the window once the player dragged it by its title; the world
-- map pins (HandyNotes.lua: a world map data provider, pins on the map canvas)
-- and minimap pins (children of the Minimap); a world map pin the player
-- ctrl-shift-drags (HandyNotes_HandyNotes.lua: held on UIParent only while
-- dragged, at the cursor); the options, which are AceConfigDialog
-- (HandyNotes.lua: /handynotes and the Blizzard options category).
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("HandyNotes") then return end

-- frame name -> { point, relativePoint, x, y }: HandyNotes' own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    HNEditFrame = { "BOTTOM", "BOTTOM", 0, 90 },   -- HandyNotes_EditFrame.lua
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("HandyNotesAnchors", fitter)
end

if Shared.Register("HandyNotes", bridge, fitter) then bridge:Refresh("load") end
