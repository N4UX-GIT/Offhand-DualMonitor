-- EnhanceQoL bridge (built into Offhand).
-- Enhance QoL registers its trackers, alerts and anchors with its own Edit Mode (Core/EditMode.lua),
-- which places each one with one anchor on UIParent at a default from the module's RegisterFrame
-- call and keeps re-applying the stored spot (seeded with that default) with ApplyLayout. With
-- Offhand, UIParent spans every monitor, so the centre, top and bottom defaults land on the seam
-- between monitors and the top-right buff and debuff anchors on the far monitor.
-- This file moves each frame below to the same spot of the game rectangle while it still sits at
-- Enhance QoL's default (or where this file last put it), and again right after ApplyLayout puts
-- it back: the buff and debuff anchors (Modules/Aura/DefaultAuraContainers.lua), the action tracker
-- (Submodules/ActionTracker.lua), combat text (Submodules/CombatText.lua), the group tools
-- indicators (Submodules/GroupTools_Camelot.lua), the loot, group loot and renown toast anchors
-- (Submodules/LootToast.lua), the crosshair (Modules/Mouse/Mouse.lua), the durability warning
-- (Settings/ItemInventory_Camelot.lua), the ammo and talent reminders (Core/ClassicResources.lua),
-- the reload prompt (EnhanceQoL_Camelot.lua), the Edit Mode anchor window (Core/EditModeAnchorUI.lua),
-- the totem frame mover's unnamed anchor that the totem bar is pinned to (Core/TotemVisibility.lua,
-- Edit Mode id totemFrameMover), the out-of-combat class buff reminder
-- (EnhanceQoLClassBuffReminder/ClassBuffReminder_Camelot.lua, default from SplitDisplay.lua), the
-- loot method warning (EnhanceQoLDungeonRaid/LootMethodWarning_Camelot.lua), the flight timer
-- (EnhanceQoLFlightTimer/Settings.lua RegisterEditMode), the objective tracker panel and its task
-- banner (EnhanceQoLObjectiveTracker/Tracker.lua InitialLayout, Categories.lua createTaskBanner),
-- and the custom chat frame's settings window, copy window and detached tab windows
-- (EnhanceQoLChatSocial/ChatFrameEditors.lua CreateChatSettings, ChatFrameFeatures.lua
-- OpenCopyChat and OpenDetachedTab). The settings window is fitted from a post-hook of
-- CreateChatSettings, since OpenChatSettings turns its CENTER anchor into an absolute one at once;
-- each detached tab window is added from a post-hook of OpenDetachedTab, which anchors it to
-- UIParent's centre until the player moves it.
-- The AFK screen (EnhanceQoL/Core/AFKScreen.lua getScreen) fills UIParent and lays itself out
-- from its own size; while spanned it is anchored to the game rectangle instead.
-- A frame the player dragged in Edit Mode, or attached to another frame, is left alone.
-- Not handled here: unit frames (their Edit Mode defaults come from their saved settings), the
-- other feature folders (resource bars, cooldown panels, damage meter and the rest, not audited),
-- the tooltip fixed-anchor preview (EnhanceQoLTooltip/FixedAnchor.lua: the tooltip is placed from
-- saved values, not from the preview frame; needs a live client), the Mover's keyring and
-- battleground carriers Edit Mode proxies (EnhanceQoLMover/Init.lua: the Blizzard frames are placed
-- from the stored layout, not from the proxies; needs a live client), and Edit Mode's own point
-- picking by thirds of UIParent (CalculateUIParentAnchor).
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("EnhanceQoL") then return end

-- frame name -> { point, relativePoint, x, y }: Enhance QoL's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    EnhanceQoLCustomBuffFrameAnchor = { "TOPRIGHT", "TOPRIGHT", -260, -120 },     -- Modules/Aura/DefaultAuraContainers.lua
    EnhanceQoLCustomDebuffFrameAnchor = { "TOPRIGHT", "TOPRIGHT", -260, -220 },   -- Modules/Aura/DefaultAuraContainers.lua
    EQOL_ActionTrackerFrame = { "CENTER", "CENTER", 0, -200 },                    -- Submodules/ActionTracker.lua
    EQOL_CombatText = { "CENTER", "CENTER", 0, 120 },                             -- Submodules/CombatText.lua
    EQOLGroupToolsHealerMana = { "CENTER", "CENTER", -100, 50 },                  -- Submodules/GroupTools_Camelot.lua
    EQOLGroupToolsDeathAlert = { "CENTER", "CENTER", 0, 200 },                    -- Submodules/GroupTools_Camelot.lua
    EQOLGroupToolsNoTarget = { "CENTER", "CENTER", 0, 25 },                       -- Submodules/GroupTools_Camelot.lua
    EnhanceQoL_LootToastAnchor = { "BOTTOM", "BOTTOM", 0, 240 },                  -- Submodules/LootToast.lua
    EnhanceQoL_GroupLootAnchor = { "BOTTOM", "BOTTOM", 0, 300 },                  -- Submodules/LootToast.lua
    EnhanceQoL_MajorFactionsRenownToastAnchor = { "TOP", "TOP", 0, -250 },        -- Submodules/LootToast.lua
    EnhanceQoL_MouseCrosshairFrame = { "CENTER", "CENTER", 0, 0 },                -- Modules/Mouse/Mouse.lua
    EnhanceQoLDurabilityWarningFrame = { "CENTER", "CENTER", 0, 180 },            -- Settings/ItemInventory_Camelot.lua
    EQOLlowAmmoReminder = { "CENTER", "CENTER", 0, 160 },                         -- Core/ClassicResources.lua
    EQOLunspentTalentReminder = { "CENTER", "CENTER", 0, 220 },                   -- Core/ClassicResources.lua
    ReloadUIPopup = { "TOP", "TOP", 0, -200 },                                    -- EnhanceQoL_Camelot.lua
    ["Edit Mode anchor window"] = { "CENTER", "CENTER", 300, 0, get = function()  -- Core/EditModeAnchorUI.lua
        local addon = _G.EnhanceQoL
        local anchors = type(addon) == "table" and addon.EditModeAnchors
        local ui = type(anchors) == "table" and anchors.ui
        return type(ui) == "table" and ui.window or nil
    end },
    ["Totem frame mover"] = { "CENTER", "CENTER", 0, -160, get = function()      -- Core/TotemVisibility.lua
        local addon = _G.EnhanceQoL
        local editMode = type(addon) == "table" and addon.EditMode
        local frames = type(editMode) == "table" and editMode.frames
        local entry = type(frames) == "table" and frames.totemFrameMover
        return type(entry) == "table" and entry.frame or nil
    end },
    EQOL_ClassBuffReminderOutOfCombatFrame = { "CENTER", "CENTER", 0, 140 },     -- EnhanceQoLClassBuffReminder/SplitDisplay.lua
    EQOLLootMethodWarning = { "CENTER", "CENTER", 0, 160 },                      -- EnhanceQoLDungeonRaid/LootMethodWarning_Camelot.lua
    EQOLFlightTimerFrame = { "TOP", "TOP", 0, -180 },                            -- EnhanceQoLFlightTimer/Settings.lua
    EQOLObjectiveTrackerPanel = { "TOPRIGHT", "TOPRIGHT", -340, -240 },          -- EnhanceQoLObjectiveTracker/Tracker.lua InitialLayout
    ["Objective tracker banner"] = { "TOP", "TOP", 0, -170, get = function()    -- EnhanceQoLObjectiveTracker/Categories.lua
        local addon = _G.EnhanceQoL
        local tracker = type(addon) == "table" and addon.ObjectiveTracker
        return type(tracker) == "table" and tracker.taskBanner or nil
    end },
    EQOLChatSettings = { "CENTER", "CENTER", 0, 0 },                             -- EnhanceQoLChatSocial/ChatFrameEditors.lua
    ["Copy chat window"] = { "CENTER", "CENTER", 0, 0, get = function()         -- EnhanceQoLChatSocial/ChatFrameFeatures.lua
        local addon = _G.EnhanceQoL
        local chat = type(addon) == "table" and addon.ChatFramePrototype
        return type(chat) == "table" and chat.copyWindow or nil
    end },
})
-- The AFK screen: Core/AFKScreen.lua getScreen, SetAllPoints(UIParent).
local rect = Shared.NewRectFitter({ AFKScreen = "EQOLAFKScreen" }, "EnhanceQoL")
local bridge = {}

-- Detached tab windows are pooled (ChatFramePrototype.lua CreateDetachedView): one spot per window.
local detachedLabel = setmetatable({}, { __mode = "k" })
local detachedCount = 0

-- Edit Mode re-applies a frame's stored spot (its default until the player drags it) on many
-- events; fit right after so the frame does not wait for the next tick on the seam.
local hookedEditMode = false

function bridge:Refresh(reason)
    fitter:Refresh()
    local addon = _G.EnhanceQoL
    local editMode = type(addon) == "table" and addon.EditMode
    if type(editMode) == "table"
        and Shared.HookOnce(editMode, "ApplyLayout", "EnhanceQoL", function() fitter:Refresh() end) then
        hookedEditMode = true
    end
    rect:Refresh()
    -- The LoadOnDemand EnhanceQoLChatSocial adds ChatFramePrototype when it loads.
    local chat = type(addon) == "table" and addon.ChatFramePrototype
    if type(chat) == "table" then
        -- CreateChatSettings leaves the window at CENTER; OpenChatSettings snaps it to absolute right after.
        Shared.HookOnce(chat, "CreateChatSettings", "EnhanceQoL", function() fitter:Fit("EQOLChatSettings") end)
        -- OpenDetachedTab(tab): BOTTOMLEFT on UIParent CENTER 24,24 while the tab has no saved place.
        Shared.HookOnce(chat, "OpenDetachedTab", "EnhanceQoL", function(self, tab)
            local window = type(self.detachedWindows) == "table" and self.detachedWindows[tab]
            if type(window) ~= "table" then return end
            if not detachedLabel[window] then
                detachedCount = detachedCount + 1
                detachedLabel[window] = "Detached chat " .. detachedCount
                fitter:Add(detachedLabel[window], { "BOTTOMLEFT", "CENTER", 24, 24, get = function() return window end })
            end
            fitter:Fit(detachedLabel[window])
        end)
    end
end

function bridge:GetDiagnostics()
    return Shared.Describe("EnhanceQoLAnchors", fitter) .. " EnhanceQoLEditMode=" .. (hookedEditMode and "hooked" or "-")
        .. " " .. rect:Describe("EnhanceQoL")
end

Shared.Start("EnhanceQoL", bridge, fitter, { "EnhanceQoLClassBuffReminder", "EnhanceQoLDungeonRaid",
    "EnhanceQoLFlightTimer", "EnhanceQoLObjectiveTracker", "EnhanceQoLChatSocial" })
