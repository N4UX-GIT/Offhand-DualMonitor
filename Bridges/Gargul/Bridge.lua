-- Gargul bridge (built into Offhand).
-- Gargul places its own windows on UIParent's centre: Interface:getPosition() (Interface/Interface.lua)
-- falls back to CENTER -> UIParent CENTER 0,0 for any window without a saved spot, and
-- Interface:restorePosition() applies it to every window made by Interface:createWindow() (GDKP
-- auctioneer, ledger, trades, multi-auction, importer, locale, onboarding, popup message, scaler...)
-- and to the auctioneer shortcut button. Other frames take the same spot straight from getPosition()
-- or by hand: the roll window GargulUI_RollerUI_Window (Classes/RollerUI.lua), the GDKP bidder
-- GARGUL_GDKP_BIDDER_WINDOW (Interface/GDKP/Bidder.lua), ReopenMasterLooterButton
-- (Classes/MasterLooterUI.lua) and GARGUL_GEAR_PANEL (Interface/GearPanel.lua). With Offhand,
-- UIParent spans every monitor, so that spot is the seam between monitors.
-- The four named frames are moved to the centre of the game rectangle while they sit at that
-- default (or where this file last put it). The item data progress bar GargulItemDataProgressBar
-- (Interface/ItemPicker.lua, updateProgress) sits at TOP -> UIParent TOP 0,-20 when no item picker
-- is open; Gargul re-anchors it on every progress update, so its SetPoint is post-hooked (refit) and
-- it goes to the top of the game rectangle. Its other anchor, BOTTOMLEFT above an open picker, is
-- left alone. createWindow() windows re-anchor themselves right
-- after restorePosition() (their Show() runs StartMoving/StopMovingOrSizing), so this file
-- post-hooks Interface:restorePosition() and Interface:restoreDimensions() (which may change the
-- scale) and moves a plain frame that was just given the CENTER 0,0 default at once. Later
-- refreshes follow the game rectangle while such a window keeps that anchor.
-- Left alone: frames the player dragged or Gargul restored from a saved spot, Gargul's AceGUI
-- windows and its AceGUI-based dialogs (status tables and getPosition("PopupDialog") TOP 0,-115),
-- the full-screen GDKP ledger (Interface/GDKP/LedgerList.lua, sized from UIParent:GetWidth()),
-- the multi-auction progress bar (Classes/GDKP/MultiAuction/Auctioneer.lua) and the minimap button.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("Gargul") then return end

-- frame name -> { point, relativePoint, x, y }: Gargul's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    GargulUI_RollerUI_Window = { "CENTER", "CENTER", 0, 0 },     -- Classes/RollerUI.lua getPosition("Roller")
    GARGUL_GDKP_BIDDER_WINDOW = { "CENTER", "CENTER", 0, 0 },    -- Interface/GDKP/Bidder.lua getPosition("Bidder")
    ReopenMasterLooterButton = { "CENTER", "CENTER", 0, 0 },     -- Classes/MasterLooterUI.lua getPosition
    GARGUL_GEAR_PANEL = { "CENTER", "CENTER", 0, 0 },            -- Interface/GearPanel.lua, without an anchor frame
    -- Interface/ItemPicker.lua updateProgress(), without an open picker; re-anchored on every update.
    GargulItemDataProgressBar = { "TOP", "TOP", 0, -20, refit = true },
})
local bridge = {}

-- ---------------------------------------------------------------------
-- Windows placed by Interface:restorePosition()
-- ---------------------------------------------------------------------

local placed = setmetatable({}, { __mode = "k" })   -- frame -> { x, y } this file gave it
local hooked = false
local moves = 0

-- A plain frame (not an AceGUI widget) with one CENTER anchor on UIParent's centre, either at
-- getPosition()'s 0,0 fallback or where this file last put it, goes to the game rectangle's centre.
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
        f:ClearAllPoints()
        f:SetPoint("CENTER", UIParent, "CENTER", nx, ny)
        moves = moves + 1
    end
    if not (Shared.Near(nx, 0) and Shared.Near(ny, 0)) then placed[f] = { nx, ny } end
end

local function after(_, item)
    if type(item) == "table" and item.frame == nil then pcall(place, item) end
end

local function hookInterface()
    local gargul = _G.Gargul
    local interface = type(gargul) == "table" and gargul.Interface
    if type(interface) ~= "table" or type(interface.restorePosition) ~= "function"
        or type(interface.restoreDimensions) ~= "function" then return end
    hooked = Shared.HookOnce(interface, "restorePosition", "Gargul", after)
        and Shared.HookOnce(interface, "restoreDimensions", "Gargul", after)
end

-- Only the few windows this file placed: follows a geometry change, or goes back when not spanned.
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
    if not hooked then pcall(hookInterface) end
    refit()
end

function bridge:GetDiagnostics()
    local held = 0
    for _ in pairs(placed) do held = held + 1 end
    return Shared.Describe("GargulAnchors", fitter) .. " GargulWindows=" .. (hooked and (held .. "/" .. moves) or "-")
end

if Shared.Register("Gargul", bridge, fitter) then bridge:Refresh("load") end
