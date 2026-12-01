-- GearQuest Forever bridge (built into Offhand).
-- GearQuest Forever places several frames on UIParent's centre, bottom or top right corner. With
-- Offhand, UIParent spans every monitor, so those spots land on the seam between monitors or on
-- the far monitor instead of the game monitor:
-- - the log window GearQuestLogFrame (Log.lua: CENTER), its copy-name box GearQuestCopyName
--   (Log.lua: CENTER 0,48), the order notice GearQuestOrderNotice (Orders.lua: CENTER) and the
--   simulate dialog GearQuestSimulateDialog (Preview.lua: CENTER when opened without an anchor),
-- - the obtain toast GearQuestObtainToast (Toast.lua: BOTTOM, raised by a fifth of UIParent's
--   height, so this file keeps that height in step with UIParent),
-- - the hunt tracker GearQuestTracker (Tracker.lua: TOPRIGHT -40,-120 when no position is saved).
-- This file moves each of them to the same spot of the game rectangle while it still sits at
-- GearQuest's default (or where this file last put it).
-- The tracker needs more: GQ.Tracker:RestorePosition() puts it at the default, and the next
-- SetFrameSize (Tracker.lua, on every tracker refresh) re-anchors it as TOPLEFT x,y from its
-- current corner, after which it no longer looks like the default. So this file also hooks
-- RestorePosition and fits the tracker at once, before that happens.
-- A frame the player dragged is left alone, as is a tracker position GearQuest saved after a drag.
-- The full-screen click catchers (GearQuestPopupOutside and the menu catchers in Log.lua) are meant
-- to catch clicks anywhere and stay; the extra item tips, whose side is picked from UIParent's
-- right edge (Log.lua), and the portrait guide bubble, placed from the log window (PortraitGuide.lua),
-- are not handled here.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("GearQuestForever") then return end

local TRACKER, TOAST = "GearQuestTracker", "GearQuestObtainToast"
local TOAST_HEIGHT_RATIO = 0.20                          -- Toast.lua SCREEN_HEIGHT_RATIO

local fitter = Shared.NewAnchorFitter({
    GearQuestLogFrame = { "CENTER", "CENTER", 0, 0 },          -- Log.lua
    GearQuestCopyName = { "CENTER", "CENTER", 0, 48 },         -- Log.lua
    GearQuestOrderNotice = { "CENTER", "CENTER", 0, 0 },       -- Orders.lua
    GearQuestSimulateDialog = { "CENTER", "CENTER", 0, 0 },    -- Preview.lua
    GearQuestObtainToast = { "BOTTOM", "BOTTOM", 0, 0 },       -- Toast.lua (y: toastHeight)
    GearQuestTracker = { "TOPRIGHT", "TOPRIGHT", -40, -120 },  -- Tracker.lua
})
local bridge = {}
local hooked = false
local trackerFits = 0

-- Toast.lua PositionFrame: BOTTOM 0, math.floor(UIParent:GetHeight() * SCREEN_HEIGHT_RATIO).
local function toastHeight()
    local height = UIParent:GetHeight()
    if type(height) ~= "number" then return end
    fitter.spots[TOAST][4] = math.floor(height * TOAST_HEIGHT_RATIO)
end

local function hookTracker()
    local gq = _G.GearQuest
    local tracker = type(gq) == "table" and gq.Tracker
    if type(tracker) ~= "table" or type(tracker.RestorePosition) ~= "function" then return end
    hooksecurefunc(tracker, "RestorePosition", function()
        if fitter:Fit(TRACKER) then trackerFits = trackerFits + 1 end
    end)
    hooked = true
end

function bridge:Refresh(reason)
    pcall(toastHeight)
    if not hooked then pcall(hookTracker) end
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("GearQuestAnchors", fitter) .. " GearQuestTrackerFits=" .. tostring(trackerFits)
end

if Shared.Register("GearQuest", bridge, fitter) then bridge:Refresh("load") end
