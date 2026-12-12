-- BetterBlizzPlates bridge (built into Offhand).
-- BetterBlizzPlates restyles Blizzard's nameplates and its combo point bar and aura rows hang off
-- nameplates or the personal resource display, so they follow the game world. Its settings live in
-- Blizzard's Settings panel, but many options open a small extra window of their own, created on
-- UIParent and anchored to its centre (forever/gui.lua: the NPC edit window, the small pets, level
-- text, elite icon, threat role, cast bar text, aura timer colour, class, guild name, NPC title,
-- friend indicator, nameplate shadow, pre-Midnight border and normal buff row options), and its
-- intro / profiles window (forever/gui.lua CreateIntroMessageWindow) sits 45 above UIParent's
-- centre. Its dialogs are its own pooled frames BBGPopup<version>_<n> on UIParent
-- (shared/bbgPopup.lua, the global BBGPopupLib it shares with BetterBlizzFrames): RepositionPopups
-- puts the first one shown at TOP 0,-135 on every show and hide and stacks the rest under it. With
-- Offhand, UIParent spans every monitor, so that centre and top centre are the seam between monitors.
-- This file moves each of those windows to the same spot of the game rectangle while it is still
-- at BetterBlizzPlates' default (or where this file last put it). A window the player dragged is
-- left alone. The dialogs are learned as they are made (a post-hook of BBP.BBG.ShowPopup) and only
-- follow the game while popup redirection is on; a dialog stacked under another one or dragged
-- (popup.moved) is left alone. When BetterBlizzFrames' intro window is open too, BetterBlizzPlates
-- puts its own 240 right of centre; that pair is left alone. The news window
-- (forever/BetterBlizzPlates.lua CreateUpdateMessageWindow, "/bbp news") takes its height from
-- UIParent:GetHeight() at run time and is left alone, and so is the search frame, which is anchored
-- over the Settings panel.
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
    BBPPreMidnightBorderOptionsFrame = { "CENTER", "CENTER", 0, 0 },   -- forever/gui.lua BBP.OpenPreMidnightBorderOptions
    BBPMoveNormalBuffsOptionsFrame = { "CENTER", "CENTER", 0, 0 },     -- forever/gui.lua (right-click "Move normal buffs")
})

-- shared/bbgPopup.lua: pooled dialogs "BBGPopup" .. lib.version .. "_" .. index on UIParent, made
-- in order as they are first needed.
local popups = Shared.NewAnchorFitter({},
    type(API.IsPopupRedirectEnabled) == "function" and API.IsPopupRedirectEnabled or nil)

local function PopupVersion()
    local lib = _G.BBGPopupLib
    local version = type(lib) == "table" and lib.version
    return type(version) == "number" and version or nil
end

local function AddPopups()
    local version = PopupVersion()
    if not version then return end
    for i = 1, 16 do
        local name = "BBGPopup" .. version .. "_" .. i
        if _G[name] == nil then break end
        popups:Add(name, { "TOP", "TOP", 0, -135, refit = true })
    end
end

local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
    local bbp = _G.BBP
    local bbg = type(bbp) == "table" and bbp.BBG
    if type(bbg) == "table" and type(bbg.ShowPopup) == "function" then
        -- After ShowPopup made, showed and anchored the dialog, so it is fitted before it is drawn.
        -- A newer library embeds a new ShowPopup, hence its version in the key.
        Shared.HookOnce(bbg, "ShowPopup", "Offhand:BetterBlizzPlates:" .. tostring(PopupVersion()), function()
            AddPopups()
            popups:Refresh()
        end)
    end
    AddPopups()
    popups:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("BetterBlizzPlatesAnchors", fitter) .. " " .. Shared.Describe("BBGPopups", popups)
end

if Shared.Register("BetterBlizzPlates", bridge, fitter) then bridge:Refresh("load") end
