-- Total RP 3 bridge (built into Offhand).
-- Total RP 3 opens its small windows with one anchor on UIParent's top, bottom or centre, which
-- with Offhand is the seam between monitors:
-- - the toolbar TRP3_ToolbarFrame (Modules/Toolbar/Toolbar.lua config defaults TOP 0,-30,
--   ToolbarFrame.lua LoadPosition),
-- - the target frame TRP3_TargetFrame (Modules/TargetFrame/TargetFrame.lua: BOTTOM 0,200 from the
--   config defaults and "/trp3 reset targetframe"; CENTER 0,0 from the reset button of its options;
--   re-anchored with its own offsets on every button update), with the glance bar hanging off it,
-- - the dashboard windows TRP3_CurrentlyFrame (Modules/Dashboard/Currently.xml) and
--   TRP3_NPCTalkFrame (Modules/Dashboard/Dashboard.xml), CENTER,
-- - the link copy dialog TRP3_LinkCopyDialog (UI/HTML/LinkCopyDialog.xml) and the copy popup
--   TRP3_StaticPopUpCopyDropdown (UI/Popup.lua, template in UI/Widgets.xml), CENTER 0,30,
-- - the chat link tooltip TRP3_RefTooltip (Modules/ChatLinks/ChatLinks.xml, BOTTOM 0,80; shown
--   with ANCHOR_PRESERVE in ChatLinks.lua, so it keeps its anchor),
-- - Blizzard's StaticPopup1 to StaticPopup4 while they show one of its own dialogs (UI/Popup.lua
--   show*Popup: SetPoint("CENTER", UIParent, "CENTER") right after StaticPopup_Show). Offhand's own
--   popup handling translates only a popup anchored TOP of UIParent's top and leaves this CENTER
--   anchor alone, and this file never touches a TOP-anchored popup, so a popup is moved by one or
--   the other, never both.
-- Each is moved to the same spot of the game rectangle while it still sits at Total RP 3's default
-- (or where this file last put it). The toolbar and target frame save their spot only on drag stop
-- (ToolbarFrame.lua OnDragStop, TargetFrame.lua OnDragStop), so a moved default is never saved. The
-- target frame's two defaults sit in two fitters, so each remembers its own spot for the frame. A
-- popup is only taken while it is shown with a TRP3_ dialog, and is put back at Total RP 3's CENTER
-- 0,0 once it hides, so the next dialog Blizzard shows in it starts from the same anchor as without
-- Offhand.
-- Left alone: frames the player dragged; the main window TRP3_MainFrame (UI/Main.lua: LibWindow,
-- Bridges/LibWindow, then rewritten as TOPLEFT with absolute offsets by ResetWindowPoint and saved
-- through LibWindow on every resize, so a fitted spot here could be saved); the glance bar (on the
-- target frame or Blizzard's TargetFrame, offsets saved after a drag); browsers, editors and
-- popups inside TRP3_PopupsFrame and the main window; tooltips, the cursor frame, the toast and the
-- tutorial tooltip (placed on an owner or the cursor before each show); the Automation dialogs
-- (plain StaticPopup_Show, Offhand's own popup handling); the map button, scan loader and minimap
-- button.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("totalRP3") then return end

local POPUPS = { "StaticPopup1", "StaticPopup2", "StaticPopup3", "StaticPopup4" }

-- A shown static popup holding one of Total RP 3's own dialogs (UI/Popup.lua: TRP3_INFO,
-- TRP3_CONFIRM, TRP3_YES_NO, ...).
local function ours(f)
    return f:IsShown() == true and type(f.which) == "string" and string.find(f.which, "^TRP3_") ~= nil
end

-- frame name -> { point, relativePoint, x, y }: Total RP 3's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    TRP3_ToolbarFrame = { "TOP", "TOP", 0, -30 },                      -- Modules/Toolbar/Toolbar.lua, ToolbarFrame.lua LoadPosition
    TRP3_TargetFrame = { "BOTTOM", "BOTTOM", 0, 200, refit = true },   -- Modules/TargetFrame/TargetFrame.lua reposition
    TRP3_CurrentlyFrame = { "CENTER", "CENTER", 0, 0 },                -- Modules/Dashboard/Currently.xml
    TRP3_NPCTalkFrame = { "CENTER", "CENTER", 0, 0 },                  -- Modules/Dashboard/Dashboard.xml
    TRP3_LinkCopyDialog = { "CENTER", "CENTER", 0, 30 },               -- UI/HTML/LinkCopyDialog.xml
    TRP3_StaticPopUpCopyDropdown = { "CENTER", "CENTER", 0, 30 },      -- UI/Popup.lua GetCopyTextPopup, UI/Widgets.xml
    TRP3_RefTooltip = { "BOTTOM", "BOTTOM", 0, 80 },                   -- Modules/ChatLinks/ChatLinks.xml
    StaticPopup1 = { "CENTER", "CENTER", 0, 0, refit = true, when = ours },   -- UI/Popup.lua show*Popup
    StaticPopup2 = { "CENTER", "CENTER", 0, 0, refit = true, when = ours },   -- UI/Popup.lua show*Popup
    StaticPopup3 = { "CENTER", "CENTER", 0, 0, refit = true, when = ours },   -- UI/Popup.lua show*Popup
    StaticPopup4 = { "CENTER", "CENTER", 0, 0, refit = true, when = ours },   -- UI/Popup.lua show*Popup
})

-- The target frame options' reset button (TargetFrame.lua) centres it at 0,0 instead. A second
-- fitter, so each fitter remembers its own spot for the same frame.
local resetFitter = Shared.NewAnchorFitter({
    ["TRP3_TargetFrame reset"] = { "CENTER", "CENTER", 0, 0, refit = true,
        get = function() return _G.TRP3_TargetFrame end },
})
local bridge = {}

-- ---------------------------------------------------------------------
-- Static popups
-- ---------------------------------------------------------------------

local hooked = setmetatable({}, { __mode = "k" })

-- A hidden popup still where this file put it goes back to Total RP 3's CENTER 0,0.
local function release(name)
    local f = _G[name]
    if type(f) ~= "table" or type(f.IsShown) ~= "function" or f:IsShown() or not fitter:Holds(name) then return end
    if f.IsProtected and f:IsProtected() and InCombatLockdown() then return end
    f:ClearAllPoints()
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
end

local function watchPopups()
    for _, name in ipairs(POPUPS) do
        local f = _G[name]
        if type(f) == "table" and type(f.HookScript) == "function" and not hooked[f] then
            hooked[f] = true
            f:HookScript("OnHide", function() pcall(release, name) end)
        end
        pcall(release, name)
    end
end

-- ---------------------------------------------------------------------
-- Bridge
-- ---------------------------------------------------------------------

function bridge:Refresh(reason)
    watchPopups()
    fitter:Refresh()
    resetFitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("TotalRP3Anchors", fitter) .. " " .. Shared.Describe("TotalRP3Resets", resetFitter)
end

if Shared.Register("TotalRP3", bridge, fitter, { "totalRP3" }) then bridge:Refresh("load") end
