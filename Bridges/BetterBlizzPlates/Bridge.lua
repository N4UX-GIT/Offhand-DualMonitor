-- BetterBlizzPlates bridge (built into Offhand).
-- BetterBlizzPlates restyles Blizzard's nameplates and its combo point bar and aura rows hang off
-- nameplates or the personal resource display, so they follow the game world. Its settings live in
-- Blizzard's Settings panel, but many options open a small extra window of their own, created on
-- UIParent and anchored to its centre (forever/gui.lua: the NPC edit window, the small pets, level
-- text, elite icon, threat role, cast bar text, aura timer colour, class, guild name, NPC title,
-- friend indicator and nameplate shadow options), and its intro / profiles window (forever/gui.lua
-- CreateIntroMessageWindow) sits 45 above UIParent's centre. With Offhand, UIParent spans every
-- monitor, so that centre is the seam between monitors.
-- This file moves each of those windows to the same spot of the game rectangle while it is still
-- at BetterBlizzPlates' default (or where this file last put it). A window the player dragged is
-- left alone. When BetterBlizzFrames' intro window is open too, BetterBlizzPlates puts its own 240
-- right of centre; that pair is left alone. The news window (forever/BetterBlizzPlates.lua
-- CreateUpdateMessageWindow, "/bbp news") takes its height from UIParent:GetHeight() at run time
-- and is left alone, and so is the search frame, which is anchored over the Settings panel.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("BetterBlizzPlates") then return end

local fitter = Shared.NewAnchorFitter({
    BBPIntro = { "CENTER", "CENTER", 0, 45 },                          -- forever/gui.lua CreateIntroMessageWindow
    NPC_EditFrame = { "CENTER", "CENTER", 0, 0 },                      -- forever/gui.lua (hide and colour NPC lists)
    BBPSmallPetsOptionsFrame = { "CENTER", "CENTER", 0, 0 },           -- forever/gui.lua
    BBPLevelTextOptionsFrame = { "CENTER", "CENTER", 0, 0 },           -- forever/gui.lua
    BBPLevelEliteIconOptionsFrame = { "CENTER", "CENTER", 0, 0 },      -- forever/gui.lua
    BBPThreatColorRoleFrame = { "CENTER", "CENTER", 0, 0 },            -- forever/gui.lua
    BBPCastBarTextOptionsFrame = { "CENTER", "CENTER", 0, 0 },         -- forever/gui.lua
    BBPAuraTimerColorOptionsFrame = { "CENTER", "CENTER", 0, 0 },      -- forever/gui.lua
    ClassOptionsFrame = { "CENTER", "CENTER", 0, 0 },                  -- forever/gui.lua
    BBPGuildNameOptionsFrame = { "CENTER", "CENTER", 0, 0 },           -- forever/gui.lua
    BBPNpcTitleOptionsFrame = { "CENTER", "CENTER", 0, 0 },            -- forever/gui.lua
    BBPFriendIndicatorOptionsFrame = { "CENTER", "CENTER", 0, 0 },     -- forever/gui.lua
    BBPNameplateShadowOptionsFrame = { "CENTER", "CENTER", 0, 0 },     -- forever/gui.lua
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("BetterBlizzPlatesAnchors", fitter)
end

if Shared.Register("BetterBlizzPlates", bridge, fitter) then bridge:Refresh("load") end
