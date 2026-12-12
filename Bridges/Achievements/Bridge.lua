-- Achievements bridge (built into Offhand).
-- Achievements (Deathwing's achievement UI for Classic and Forever) opens two windows on
-- UIParent's centre, which with Offhand is the seam between monitors:
-- - the debug log AchievementsDebugLogFrame (Achievements.lua: CENTER, built on first use),
-- - the update sources window AchievementsUpdateSourcesFrame (AchievementsUpdate.lua: CENTER,
--   built on first use).
-- Its legacy tracker list AchievementsWatchFrame (AchievementsWatchFrame.lua) hangs under the
-- objective tracker, the quest watch frame or the minimap cluster, and only when none of them
-- is shown falls back to UIParent's top-right corner, -80,-260: on the far monitor. The addon
-- re-anchors it on every update, so that spot has refit = true: the fitter post-hooks its
-- SetPoint and moves it again at once. Under a tracker (or as a module of the modern objective
-- tracker) it has another relative frame and is left alone.
-- This file moves each of them to the same spot of the game rectangle while it still sits at
-- the addon's default (or where this file last put it). A window the player dragged is left
-- alone; none of the three saves a position.
-- Left alone: the achievement window AchievementsFrame, a UIPanel placed by the panel manager
-- (Forever/Blizzard_AchievementUI); the toasts, queued through Blizzard's AlertFrame
-- (Forever/Blizzard_AchievementUI/Blizzard_AchievementUI.xml); the micro button
-- (AchievementsMicroButton.lua); the title dropdown (AchievementsTitles.lua); the invisible
-- texture probe (Achievements.lua).
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("Achievements") then return end

-- frame name -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    AchievementsDebugLogFrame = { "CENTER", "CENTER", 0, 0 },                     -- Achievements.lua
    AchievementsUpdateSourcesFrame = { "CENTER", "CENTER", 0, 0 },                -- AchievementsUpdate.lua CreateSourceFrame
    -- AchievementsWatchFrame.lua AnchorAchievementWatchFrame, last fallback; re-anchored on every update
    AchievementsWatchFrame = { "TOPRIGHT", "TOPRIGHT", -80, -260, refit = true },
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("AchievementsAnchors", fitter)
end

if Shared.Register("Achievements", bridge, fitter) then bridge:Refresh("load") end
