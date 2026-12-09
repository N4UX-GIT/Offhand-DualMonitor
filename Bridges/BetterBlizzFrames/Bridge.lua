-- BetterBlizzFrames bridge (built into Offhand).
-- BetterBlizzFrames restyles Blizzard's unit frames, which Offhand core places. Its settings live in
-- Blizzard's Settings panel, but some options open a small extra window of their own, created on
-- UIParent and anchored to its centre (forever/gui.lua: the icon change window, the four cast bar
-- timer windows, the class options, the second resource bar class options and the target cast bar
-- text options), and its intro / profiles window (forever/gui.lua CreateIntroMessageWindow) sits 45
-- above UIParent's centre. Two pieces of its in-game UI use fixed UIParent spots too: the detached
-- pet cast bar (forever/modules/castbar.lua UpdatePetCastbar, CENTER with the X / Y offset settings,
-- 0,0 out of the box) and the anchor of the "kick" popup (forever/modules/interruptIcon.lua
-- CreateKickPopupFrame, TOP with the popup offset settings, 0,-225 out of the box). Its dialogs are
-- its own pooled frames BBGPopup<version>_<n> on UIParent (shared/bbgPopup.lua, the global
-- BBGPopupLib it shares with BetterBlizzPlates): RepositionPopups puts the first one shown at TOP
-- 0,-135 on every show and hide and stacks the rest under it. With Offhand, UIParent spans every
-- monitor, so those spots are on the seam between monitors.
-- This file moves each of those frames to the same spot of the game rectangle while it is still at
-- BetterBlizzFrames' default (or where this file last put it). The kick popup anchor has no global
-- name; it is read from BBF.kickPopupFrame.anchor. A window the player dragged, and a cast bar or
-- popup the player gave other offsets, are left alone. The dialogs are learned as they are made
-- (a post-hook of BBF.BBG.ShowPopup) and only follow the game while popup redirection is on; a
-- dialog stacked under another one or dragged (popup.moved) is left alone. The intro window beside
-- BetterBlizzPlates' intro (CENTER -240,45), the settings popups anchored to the options panel, the
-- loss of control frames (anchored to Blizzard's LossOfControlFrame) and the game menu it re-anchors
-- are not handled here.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("BetterBlizzFrames") then return end

local fitter = Shared.NewAnchorFitter({
    BBFIntro = { "CENTER", "CENTER", 0, 45 },                              -- forever/gui.lua CreateIntroMessageWindow
    IconChangeWindow = { "CENTER", "CENTER", 0, 0 },                       -- forever/gui.lua CreateIconChangeWindow
    BBF_playerCastBarTimerOptionsFrame = { "CENTER", "CENTER", 0, 0 },     -- forever/gui.lua CreateTimerPopup
    BBF_targetCastBarTimerOptionsFrame = { "CENTER", "CENTER", 0, 0 },     -- forever/gui.lua CreateTimerPopup
    BBF_focusCastBarTimerOptionsFrame = { "CENTER", "CENTER", 0, 0 },      -- forever/gui.lua CreateTimerPopup
    BBF_partyCastBarTimerOptionsFrame = { "CENTER", "CENTER", 0, 0 },      -- forever/gui.lua CreateTimerPopup
    ClassOptionsFrame = { "CENTER", "CENTER", 0, 0 },                      -- forever/gui.lua
    BBFCastbarTargetTextOptionsFrame = { "CENTER", "CENTER", 0, 0 },       -- forever/gui.lua
    BBFSecondResourceClassFrame = { "CENTER", "CENTER", 0, 0 },            -- forever/gui.lua (right-click "Hide 2nd bar")
    PetSpellBar = { "CENTER", "CENTER", 0, 0 },                            -- forever/modules/castbar.lua, when detached
    ["Kick popup anchor"] = { "TOP", "TOP", 0, -225, get = function()     -- forever/modules/interruptIcon.lua
        local bbf = _G.BBF
        local popup = type(bbf) == "table" and bbf.kickPopupFrame
        return type(popup) == "table" and popup.anchor or nil
    end },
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
    local bbf = _G.BBF
    local bbg = type(bbf) == "table" and bbf.BBG
    if type(bbg) == "table" and type(bbg.ShowPopup) == "function" then
        -- After ShowPopup made, showed and anchored the dialog, so it is fitted before it is drawn.
        -- A newer library embeds a new ShowPopup, hence its version in the key.
        Shared.HookOnce(bbg, "ShowPopup", "Offhand:BetterBlizzFrames:" .. tostring(PopupVersion()), function()
            AddPopups()
            popups:Refresh()
        end)
    end
    AddPopups()
    popups:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("BetterBlizzFramesAnchors", fitter) .. " " .. Shared.Describe("BBGPopups", popups)
end

if Shared.Register("BetterBlizzFrames", bridge, fitter) then bridge:Refresh("load") end
