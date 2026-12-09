-- Crafter's Journal bridge (built into Offhand).
-- Crafter's Journal opens its windows with one anchor on UIParent's centre or top. With
-- Offhand, UIParent spans every monitor, so those spots are the seam between monitors:
-- - the /cj window CraftersJournalMainFrame (UI.lua CreateMainFrame: CENTER; only its scale is
--   saved). ES:KeepTabsOnScreen (UI.lua) puts it back on CENTER, so that spot has refit = true:
--   the fitter post-hooks its SetPoint and moves it again at once,
-- - the options window CraftersJournalOptionsFrame (Options.lua: CENTER),
-- - the What's New window CraftersJournalWhatsNew (WhatsNew.lua: CENTER 0,40; opens by itself
--   after an update) and the assistant help CraftersJournalAssistantHelp (Assistant.lua: 0,40),
-- - the export, report and post confirmation dialogs CraftersJournalExportDialog (Export.lua),
--   CraftersJournalReportDialog (HeaderUI.lua) and CraftersJournalPostConfirm (UI.lua: 0,120),
-- - the investment windows CraftersJournalInvestEntry and CraftersJournalInvestCraft
--   (InvestUI.lua: CENTER 0,60),
-- - the route assistant banner (Assistant.lua ApplyLayout: TOP 0,-140 until the player drags
--   it, then the dragged spot saved as TOPLEFT on UIParent's BOTTOMLEFT). It has no global name;
--   the addon's test accessor CraftersJournal.Assistant.Frame() returns it, and this file asks
--   that accessor inside pcall, so an accessor that is gone or errors only hides the banner.
-- This file moves each of them to the same spot of the game rectangle while it still sits at
-- the addon's default (or where this file last put it). A window the player dragged or resized
-- with the corner grip (UI.lua ScaleToCursor) is left alone.
-- Left alone: the panels on the auction house, the craft window and the merchant window
-- (AuctionSellUI.lua, CraftWindowUI.lua, ShoppingUI.lua, UI.lua, VendorUI.lua); the secure
-- use-item button on the banner (Assistant.lua) and the row mark button (Waypoints.lua); the tab
-- drag ghost at the cursor (TabsOptionsUI.lua); the Farm panels (FarmUI.lua), which only the
-- developer's copy creates; the minimap button. One side choice uses the whole spanned width
-- and is not changed: ES:KeepTabsOnScreen compares with GetScreenWidth (UI.lua), so it never
-- fires for tabs that hang over the seam.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("CraftersJournal") then return end

local function assistantFrame()
    local addon = _G.CraftersJournal
    local assistant = type(addon) == "table" and addon.Assistant
    if type(assistant) ~= "table" or type(assistant.Frame) ~= "function" then return nil end
    local ok, frame = pcall(assistant.Frame)
    if ok and type(frame) == "table" and type(frame.GetPoint) == "function" then return frame end
    return nil
end

-- frame name (or label) -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    CraftersJournalMainFrame = { "CENTER", "CENTER", 0, 0, refit = true },  -- UI.lua CreateMainFrame, ES:KeepTabsOnScreen
    CraftersJournalOptionsFrame = { "CENTER", "CENTER", 0, 0 },             -- Options.lua CreateWindow
    CraftersJournalWhatsNew = { "CENTER", "CENTER", 0, 40 },                -- WhatsNew.lua CreateWindow
    CraftersJournalAssistantHelp = { "CENTER", "CENTER", 0, 40 },           -- Assistant.lua CreateHelp
    CraftersJournalExportDialog = { "CENTER", "CENTER", 0, 120 },           -- Export.lua Dialog
    CraftersJournalReportDialog = { "CENTER", "CENTER", 0, 120 },           -- HeaderUI.lua ReportDialog
    CraftersJournalPostConfirm = { "CENTER", "CENTER", 0, 120 },            -- UI.lua ConfirmDialog
    CraftersJournalInvestEntry = { "CENTER", "CENTER", 0, 60 },             -- InvestUI.lua EntryFrame
    CraftersJournalInvestCraft = { "CENTER", "CENTER", 0, 60 },             -- InvestUI.lua CraftFrame
    ["CraftersJournal.Assistant.Frame()"] = { "TOP", "TOP", 0, -140, get = assistantFrame },   -- Assistant.lua ApplyLayout
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("CraftersJournalAnchors", fitter)
end

if Shared.Register("CraftersJournal", bridge, fitter) then bridge:Refresh("load") end
