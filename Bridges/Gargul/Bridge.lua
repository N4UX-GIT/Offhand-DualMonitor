-- Gargul bridge (built into Offhand).
-- Gargul places its own windows on UIParent's centre: UI:restorePosition() (UI/UI.lua) falls back to
-- CENTER -> UIParent CENTER 0,0 for any frame without a saved spot. It runs for every window made by
-- UI.Window() (UI/Widgets/Window.lua, at creation), for every UI.Dialog() as it opens
-- (UI/Widgets/Dialog.lua, Dialog:open) and for the reopen buttons GargulUI_MasterLooterUI_Reopen
-- (Classes/MasterLooterUI.lua) and GargulUI_GDKPAuctioneer_Reopen (Interface/GDKP/Auctioneer.lua).
-- With Offhand, UIParent spans every monitor, so that spot is the seam between monitors.
-- This file post-hooks UI:restorePosition() and moves a plain frame that was just given the CENTER
-- 0,0 default to the centre of the game rectangle at once: a window is pinned to absolute TOPLEFT
-- coordinates on its first layout (Window:fitToBody -> UI:pinTopLeft), after which it no longer sits
-- at that default. A window's saved scale is applied right after restorePosition() through its
-- setFrameScale field (Window:scaleSetting -> Window:SetScale), so that is post-hooked too and the
-- window is placed again in its new units. Later refreshes follow the game rectangle while such a
-- frame keeps the CENTER anchor (the reopen buttons keep it).
-- The master loot warning GargulUI_GargulMasterLootViolation_Window is put at TOP -> UIParent TOP
-- 0,-135 (the theme's MasterLoot.warningTop) right after it opens while no spot is saved
-- (Interface/GargulMasterLoot/ViolationPopup.lua, ViolationPopup:show); its SetPoint is post-hooked
-- as it goes through restorePosition(), so it goes to the top of the game rectangle at once.
-- The item data progress bar GargulItemDataProgressBar (Interface/ItemPicker.lua) sits at TOP ->
-- UIParent TOP 0,-20 when no item picker is open; Gargul re-anchors it on every progress update, so
-- its SetPoint is post-hooked (refit) and it goes to the top of the game rectangle. Its other anchor,
-- BOTTOMLEFT above an open picker, is left alone. The roll accepted toast (RollerUI.Toast,
-- UI/Widgets/Toast.lua, Toast:show) sits at CENTER -> UIParent CENTER 0,120 when shown without an
-- anchor frame and is refitted the same way; above a window it is left alone.
-- Left alone: frames the player dragged or Gargul restored from a saved spot, a window once its first
-- layout pinned it (it keeps its spot but no longer follows a monitor change), the full-screen GDKP
-- ledger (Interface/GDKP/LedgerList.lua, sized from UIParent:GetWidth()), menus and popups that
-- follow their owner, and the minimap button. Read against Gargul 9.0.2.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("Gargul") then return end

-- frame name -> { point, relativePoint, x, y }: Gargul's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    -- Interface/ItemPicker.lua updateProgress(), without an open picker; re-anchored on every update.
    GargulItemDataProgressBar = { "TOP", "TOP", 0, -20, refit = true },
    -- Interface/GargulMasterLoot/ViolationPopup.lua show(), while no spot is saved.
    GargulUI_GargulMasterLootViolation_Window = { "TOP", "TOP", 0, -135, refit = true,
        default = function() return 0, -_G.Gargul.UI:theme().MasterLoot.warningTop end },
    -- UI/Widgets/Toast.lua Toast:show() without an anchor frame; the roll toast of Classes/RollerUI.lua.
    GargulRollToast = { "CENTER", "CENTER", 0, 120, refit = true,
        get = function()
            local rollerUI = _G.Gargul and _G.Gargul.RollerUI
            return rollerUI and rollerUI.Toast
        end },
})
local bridge = {}

-- ---------------------------------------------------------------------
-- Frames placed by UI:restorePosition()
-- ---------------------------------------------------------------------

local placed = setmetatable({}, { __mode = "k" })   -- frame -> { x, y } this file gave it
local hooked = false
local moves = 0

-- A frame with one CENTER anchor on UIParent's centre, either at restorePosition()'s 0,0 fallback
-- or where this file last put it, goes to the game rectangle's centre.
local function place(f)
    if type(f) ~= "table" or type(f.GetObjectType) ~= "function" or type(f.GetPoint) ~= "function" then return end
    if f.IsForbidden and f:IsForbidden() then return end
    local last = placed[f]
    placed[f] = nil
    if f:GetNumPoints() ~= 1 then return end
    local point, rel, relPoint, x, y = f:GetPoint(1)
    if point ~= "CENTER" or relPoint ~= "CENTER" or (rel ~= nil and rel ~= UIParent) then return end
    local atDefault = Shared.Near(x, 0) and Shared.Near(y, 0)
    local atOurs = last ~= nil and Shared.Near(x, last[1]) and Shared.Near(y, last[2])
    if not (atDefault or atOurs) then return end
    local scale, uiScale = f:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if type(scale) ~= "number" or scale <= 0 or type(uiScale) ~= "number" or uiScale <= 0 then return end
    if f.IsProtected and f:IsProtected() and InCombatLockdown() then
        placed[f] = last
        return
    end
    local dx, dy = Shared.PointDelta("CENTER")
    local k = uiScale / scale
    local nx, ny = dx * k, dy * k
    if not (Shared.Near(x, nx) and Shared.Near(y, ny)) then
        if not API.PlaceBridgeWindow("Gargul", "item", f, {"CENTER", UIParent, "CENTER", nx, ny}) then return end
        moves = moves + 1
    end
    if not (Shared.Near(nx, 0) and Shared.Near(ny, 0)) then placed[f] = { nx, ny } end
end

-- UI:restorePosition(Frame, identifier). A UI.Window carries setFrameScale (the game's SetScale,
-- UI/Widgets/Window.lua UI.Window), which Window:SetScale calls with the saved scale next. A frame
-- with a spot is watched here, as Gargul re-anchors it in the same call that opens it.
local function after(_, item)
    if type(item) ~= "table" then return end
    pcall(place, item)
    if type(item.setFrameScale) == "function" then
        Shared.HookOnce(item, "setFrameScale", "Gargul", place)
    end
    local ok, name = pcall(item.GetName, item)
    if ok and type(name) == "string" and fitter.spots[name] then fitter:Watch(name) end
end

local function hookUI()
    local gargul = _G.Gargul
    local ui = type(gargul) == "table" and gargul.UI
    if type(ui) ~= "table" then return end
    hooked = Shared.HookOnce(ui, "restorePosition", "Gargul", after)
end

-- Only the few frames this file placed: follows a geometry change, or goes back when not spanned.
local function refit()
    local frames = {}
    for f in pairs(placed) do frames[#frames + 1] = f end
    for _, f in ipairs(frames) do pcall(place, f) end
end

-- ---------------------------------------------------------------------
-- Bridge
-- ---------------------------------------------------------------------

function bridge:Refresh(reason)
    fitter:Refresh()
    if not hooked then pcall(hookUI) end
    refit()
end

function bridge:GetDiagnostics()
    local held = 0
    for _ in pairs(placed) do held = held + 1 end
    return Shared.Describe("GargulAnchors", fitter) .. " GargulWindows=" .. (hooked and (held .. "/" .. moves) or "-")
end

Shared.Start("Gargul", bridge, fitter)
