-- NorthernSkyRaidTools bridge (built into Offhand).
-- Northern Sky Raid Tools opens a few of its own frames on UIParent's centre: the pace comparison
-- display NSRTPaceComparisonFrame (PaceComparison.lua, factory spot CENTER -400,400 from
-- Profiles.lua) and the timeline's reminder, rename and delete popups NSRTReminderDialogPopup,
-- NSRTRenameNotePopup and NSRTDeleteNotePopup (NorthernSkyRaidTools_UI Timeline.lua, re-anchored
-- at CENTER on every open), the layout editor's panel NSRTEditModeHUD (NorthernSkyRaidTools_UI
-- UI/EditMode.lua, TOP 0,-60), the main window NSUI (NorthernSkyRaidTools_Kit Window.lua, CENTER,
-- position not saved), and the Kit's export/import text boxes NSRTTextBox_<name> and dialogs
-- NSRTDialog_<name> with literal names (NorthernSkyRaidTools_Kit Components.lua, CENTER 0,0), the
-- "options could not load" prompts NSRTDialog_NSRT_UI_MISSING and NSRTDialog_NSRT_UI_DISABLED
-- (NorthernSkyRaidTools.lua NSI:ShowAddonPrompt, CENTER 0,0 set again on every show), and the boss
-- preview's status bar (NorthernSkyRaidTools_UI UI/EncounterAlerts.lua CreateBossPreviewStatus:
-- an unnamed 356x76 frame, TOP 0,-18, shown while a boss preview plays).
-- With Offhand, UIParent spans every monitor, so those spots land on the seam between monitors.
-- This file moves each of them to the same spot of the game rectangle while it still sits at the
-- addon's own default (or where this file last put it). A frame the player dragged is left alone.
-- The status bar has no global name and NSRT keeps it in a local. It is made on the first preview,
-- right after NSI:StartEncounterPreview (NorthernSkyRaidTools_UI UI/EncounterAlerts/Preview.lua)
-- returns, so this file post-hooks that function and, on the next frame, looks once among
-- UIParent's children for an unnamed 356x76 frame at TOP 0,-18; never from a tick.
-- Left alone: the timeline and the other DetailsFramework panels (library windows); NSI.NSRTFrame,
-- an invisible frame set to SetAllPoints(UIParent) that the break timer, interrupt display and
-- encounter alerts anchor to (re-anchoring it would shift positions NSRT saves from GetPoint() after
-- a drag); the layout editor's full-screen root and grid (UI/EditMode.lua, lines anchored straight
-- to UIParent); the reminder texts, icons, bars and their movers, which NSRT places from its profile
-- settings and stacks at run time (Reminders.lua); the NorthernSkyRaidTools_Kit Components.lua
-- dialogs whose names are built from setting keys; the click-away overlays and the minimap button.
-- The LootCouncil folders do not load on Forever.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("NorthernSkyRaidTools") then return end

local previewBar                      -- the boss preview's status bar, once found

-- frame name -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    NSRTPaceComparisonFrame = { "CENTER", "CENTER", -400, 400 },   -- PaceComparison.lua, Profiles.lua default
    NSRTReminderDialogPopup = { "CENTER", "CENTER", 0, 0 },        -- NorthernSkyRaidTools_UI Timeline.lua
    NSRTRenameNotePopup = { "CENTER", "CENTER", 0, 0 },            -- NorthernSkyRaidTools_UI Timeline.lua
    NSRTDeleteNotePopup = { "CENTER", "CENTER", 0, 0 },            -- NorthernSkyRaidTools_UI Timeline.lua
    NSRTEditModeHUD = { "TOP", "TOP", 0, -60 },                    -- NorthernSkyRaidTools_UI UI/EditMode.lua
    NSUI = { "CENTER", "CENTER", 0, 0 },                           -- NorthernSkyRaidTools_Kit Window.lua
    -- NorthernSkyRaidTools_Kit Components.lua (CreateTextBoxDialog)
    NSRTTextBox_AuraSoundsExport = { "CENTER", "CENTER", 0, 0 },
    NSRTTextBox_AuraSoundsImport = { "CENTER", "CENTER", 0, 0 },
    NSRTTextBox_AlertsExport = { "CENTER", "CENTER", 0, 0 },
    NSRTTextBox_AlertsImport = { "CENTER", "CENTER", 0, 0 },
    NSRTTextBox_AuraGlowExport = { "CENTER", "CENTER", 0, 0 },
    NSRTTextBox_AuraGlowImport = { "CENTER", "CENTER", 0, 0 },
    NSRTTextBox_AuraTrackingExport = { "CENTER", "CENTER", 0, 0 },
    NSRTTextBox_AuraTrackingImport = { "CENTER", "CENTER", 0, 0 },
    NSRTTextBox_PaceExport = { "CENTER", "CENTER", 0, 0 },
    NSRTTextBox_PaceImport = { "CENTER", "CENTER", 0, 0 },
    -- NorthernSkyRaidTools_Kit Components.lua (CreateDialog; CreateInputDialog prefixes Input_)
    NSRTDialog_Input_NewEncounterGroup = { "CENTER", "CENTER", 0, 0 },
    NSRTDialog_Input_AuraGlowNewGroup = { "CENTER", "CENTER", 0, 0 },
    NSRTDialog_Input_AuraTrackNewGroup = { "CENTER", "CENTER", 0, 0 },
    NSRTDialog_Input_AuraTrackRenameGroup = { "CENTER", "CENTER", 0, 0 },
    NSRTDialog_ResetAllAuraSounds = { "CENTER", "CENTER", 0, 0 },
    -- NorthernSkyRaidTools.lua NSI:ShowAddonPrompt (only one of the two can open on Forever)
    NSRTDialog_NSRT_UI_MISSING = { "CENTER", "CENTER", 0, 0 },
    NSRTDialog_NSRT_UI_DISABLED = { "CENTER", "CENTER", 0, 0 },
    -- NorthernSkyRaidTools_UI UI/EncounterAlerts.lua CreateBossPreviewStatus
    ["Boss preview status bar"] = { "TOP", "TOP", 0, -18, get = function() return previewBar end },
})
local bridge = {}

local BAR_W, BAR_H = 356, 76          -- UI/EncounterAlerts.lua: status:SetSize(356, 76)

local function isPreviewBar(f)
    if type(f) ~= "table" or type(f.IsForbidden) ~= "function" or f:IsForbidden() then return false end
    if f:GetName() ~= nil or f:GetNumPoints() ~= 1 then return false end
    local point, rel, relPoint, x, y = f:GetPoint(1)
    local w, h = f:GetSize()
    return point == "TOP" and relPoint == "TOP" and (rel == nil or rel == UIParent)
        and Shared.Near(x, 0) and Shared.Near(y, -18) and Shared.Near(w, BAR_W) and Shared.Near(h, BAR_H)
end

-- Walks UIParent's children: only from the StartEncounterPreview hook, never from a tick.
local function findPreviewBar()
    if previewBar then return end
    local ok, kids = pcall(function() return { UIParent:GetChildren() } end)
    if not ok or type(kids) ~= "table" then return end
    for i = #kids, 1, -1 do
        local good, yes = pcall(isPreviewBar, kids[i])
        if good and yes then
            previewBar = kids[i]
            fitter:Watch("Boss preview status bar")
            return
        end
    end
end

-- The bar is made after StartEncounterPreview returns (the button's click handler), so look on
-- the next frame.
local function previewStarted()
    if previewBar or not (C_Timer and C_Timer.After) then return end
    C_Timer.After(0, findPreviewBar)
end

function bridge:Refresh(reason)
    local NSI = _G.NorthernSkyRaidTools   -- NorthernSkyRaidTools.lua: the addon table
    if type(NSI) == "table" then
        Shared.HookOnce(NSI, "StartEncounterPreview", "NorthernSkyRaidTools:Preview", previewStarted)
    end
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("NorthernSkyRaidToolsAnchors", fitter)
        .. " NorthernSkyRaidToolsPreviewBar=" .. (previewBar and "found" or "-")
end

Shared.Start("NorthernSkyRaidTools", bridge, fitter, { "NorthernSkyRaidTools_UI", "NorthernSkyRaidTools_Kit" })
