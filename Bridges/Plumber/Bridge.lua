-- Plumber bridge (built into Offhand).
-- Plumber's loot window PlumberLootWindow (Modules/LootUI/Basic.lua) has no fixed default spot: until
-- the player drags it, its LoadPosition (Modules/LootUI/MainFrame.lua) works out an offset from the
-- size of the game view and anchors the window's TOPLEFT (BOTTOMLEFT when it grows upwards) to
-- UIParent's CENTER at that offset. With Offhand, UIParent spans every monitor, so the window opens
-- beside the seam between monitors instead of beside the middle of the game monitor.
-- This file hooks LoadPosition: while the player has no saved spot (PlumberDB.LootUI_PositionX/Y)
-- and the window still sits where Plumber put it (or where this file last put it), the same offset is
-- moved to the centre of the game rectangle. A dragged window (saved by Plumber as BOTTOMLEFT
-- offsets) and the "loot under the mouse" spot are left alone.
-- Not handled here: Plumber's unnamed windows kept only in its private tables (the Control Center
-- settings panel, the backpack tracker settings, the Break Time reminder, the Edit Mode dialog),
-- the Quick Slot ring placed from UIParent:GetCenter() (Modules/QuickSlot.lua), menus that pick a
-- side from UIParent:GetRight(), and PlumberSecureFlyoutContainer, a secure click catcher that
-- fills UIParent (Modules/SpellFlyout_Secure.lua).
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("Plumber") then return end

local LOOT = "PlumberLootWindow"
local bridge = {}

local hooked
local base          -- { point, x, y }: the spot Plumber's own LoadPosition gave the window
local placed        -- { x, y }: the offsets this file last gave it
local moves = 0

local function savedSpot()
    local db = _G.PlumberDB
    return type(db) == "table" and db.LootUI_PositionX ~= nil and db.LootUI_PositionY ~= nil
end

-- point, x, y of the window's one anchor on UIParent's CENTER, or nil.
local function centreAnchor(frame)
    if frame:GetNumPoints() ~= 1 then return nil end
    local point, rel, relPoint, x, y = frame:GetPoint(1)
    if relPoint ~= "CENTER" or (rel ~= nil and rel ~= UIParent) then return nil end
    if point ~= "TOPLEFT" and point ~= "BOTTOMLEFT" then return nil end
    if type(x) ~= "number" or type(y) ~= "number" then return nil end
    return point, x, y
end

-- Runs right after Plumber's LoadPosition: remember its spot for this window.
local function capture(frame)
    base, placed = nil, nil
    if savedSpot() then return end
    local point, x, y = centreAnchor(frame)
    if point then base = { point, x, y } end
end

local function place(frame)
    if not base then return false end
    local point, x, y = centreAnchor(frame)
    local atBase = point == base[1] and Shared.Near(x, base[2]) and Shared.Near(y, base[3])
    local atOurs = point == base[1] and placed ~= nil and Shared.Near(x, placed[1]) and Shared.Near(y, placed[2])
    if savedSpot() or not (atBase or atOurs) then
        base, placed = nil, nil                      -- dragged, under the mouse, or saved: Plumber's own spot now
        return false
    end
    local scale, uiScale = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if type(scale) ~= "number" or scale <= 0 or type(uiScale) ~= "number" or uiScale <= 0 then return false end
    local dx, dy = Shared.PointDelta("CENTER")
    local k = uiScale / scale
    local nx, ny = base[2] + dx * k, base[3] + dy * k
    if Shared.Near(x, nx) and Shared.Near(y, ny) then return false end
    frame:ClearAllPoints()
    frame:SetPoint(base[1], UIParent, "CENTER", nx, ny)
    placed = { nx, ny }
    moves = moves + 1
    return true
end

local function hookLoot()
    local frame = _G[LOOT]
    if type(frame) ~= "table" or type(frame.LoadPosition) ~= "function" then return end
    if frame.IsForbidden and frame:IsForbidden() then return end
    hooksecurefunc(frame, "LoadPosition", function(self)
        pcall(capture, self)
        pcall(place, self)
    end)
    hooked = frame
    capture(frame)                                   -- LoadPosition may already have run
end

function bridge:Refresh(reason)
    if not hooked then pcall(hookLoot) end
    if hooked and base then pcall(place, hooked) end
end

function bridge:GetDiagnostics()
    return "PlumberLoot=" .. (hooked and tostring(moves) or "-")
end

if Shared.Register("Plumber", bridge) then bridge:Refresh("load") end
