-- SilverDragon bridge (built into Offhand).
-- SilverDragon stacks its rare-found popups (the secure SilverDragonPopupButton,
-- targets/popup.lua) on an unnamed anchor frame, module ClickTarget's .anchor
-- (targets/module.lua). LibWindow-1.1 restores that anchor from the profile,
-- factory default BOTTOMRIGHT -> UIParent BOTTOMRIGHT -260,270. Its browser
-- window SilverDragonBrowserFrame (Browser/window.lua, default CENTER 0,0 in
-- Browser/browser.lua) and history window SilverDragonHistoryFrame
-- (History/module.lua, default LEFT 50,0) are placed the same way. With
-- Offhand, UIParent spans every monitor: the popups appear in the far
-- monitor's corner and the browser on the seam. Each frame still at
-- SilverDragon's default (or where this file last put it) is moved to the same
-- spot of the game rectangle; the popups follow their anchor. The anchor only
-- moves out of combat once a secure popup hangs off it.
--
-- SilverDragon saves the anchor through LibWindow.SavePosition whenever a popup
-- is clicked or closes, not only when dragged. That would store the moved spot
-- as the player's own (relative to UIParent's bottom middle) and the anchor
-- would stop following the game rectangle. So after LibWindow saves one of
-- these frames while it still sits on the spot this file gave it, the factory
-- default goes back into the saved data and the frame back on that spot.
--
-- Left alone: dragged frames; tooltip and loot window sides picked from UIParent's
-- width or centre (targets/popup.lua, loot.lua, Browser/list.lua, History/module.lua);
-- the full-screen flash (outputs/announce.lua); LibQTip and AceConfigDialog windows.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("SilverDragon") then return end

local ANCHOR = "SilverDragon popup anchor"

local function popupAnchor()
    local core = _G.SilverDragon
    if type(core) ~= "table" or type(core.GetModule) ~= "function" then return nil end
    local ok, module = pcall(core.GetModule, core, "ClickTarget", true)
    if ok and type(module) == "table" and type(module.anchor) == "table" then return module.anchor end
    return nil
end

-- frame name -> { point, relativePoint, x, y }: SilverDragon's own default anchor on UIParent
-- (LibWindow-1.1 RestorePosition anchors point to the same point of the parent, offsets / scale 1).
local fitter = Shared.NewAnchorFitter({
    [ANCHOR] = { "BOTTOMRIGHT", "BOTTOMRIGHT", -260, 270, get = popupAnchor },   -- targets/module.lua defaults.anchor
    SilverDragonBrowserFrame = { "CENTER", "CENTER", 0, 0 },                    -- Browser/browser.lua defaults.position
    SilverDragonHistoryFrame = { "LEFT", "LEFT", 50, 0 },                       -- History/module.lua defaults.position
})
local bridge = {}

-- ---------------------------------------------------------------------
-- LibWindow saves of a frame this file moved
-- ---------------------------------------------------------------------

local hookedSave                     -- the LibWindow SavePosition this file hooked
local repairs = 0

local function spotOf(frame)
    for label, spot in pairs(fitter.spots) do
        local f
        if type(spot.get) == "function" then f = spot.get() else f = _G[label] end
        if f == frame then return label, spot end
    end
    return nil
end

local function pointOf(point, l, b, r, t)
    local x, y = (l + r) / 2, (b + t) / 2
    if string.find(point, "LEFT", 1, true) then x = l elseif string.find(point, "RIGHT", 1, true) then x = r end
    if string.find(point, "BOTTOM", 1, true) then y = b elseif string.find(point, "TOP", 1, true) then y = t end
    return x, y
end

local function afterSave(lib, frame)
    if type(frame) ~= "table" or not Shared.IsSpanned() or InCombatLockdown() then return end
    local label, spot = spotOf(frame)
    if not label then return end
    local data = type(lib.windowData) == "table" and lib.windowData[frame]
    local storage = type(data) == "table" and data.storage
    if type(storage) ~= "table" or data.names ~= nil or not Shared.Near(frame:GetScale(), 1) then return end
    local scale, base = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if type(scale) ~= "number" or scale <= 0 or type(base) ~= "number" or base <= 0 then return end
    local k = base / scale
    local dx, dy = Shared.PointDelta(spot[2])
    local nx, ny = spot[3] + dx * k, spot[4] + dy * k
    if Shared.Near(nx, spot[3]) and Shared.Near(ny, spot[4]) then return end   -- the spot is the default
    local l, b, r, t = frame:GetLeft(), frame:GetBottom(), frame:GetRight(), frame:GetTop()
    if type(l) ~= "number" or type(b) ~= "number" or type(r) ~= "number" or type(t) ~= "number" then return end
    local fx, fy = pointOf(spot[1], l, b, r, t)
    local ux, uy = pointOf(spot[2], 0, 0, UIParent:GetWidth(), UIParent:GetHeight())
    if not (Shared.Near(fx, ux * k + nx) and Shared.Near(fy, uy * k + ny)) then return end   -- moved by the player
    storage.point, storage.x, storage.y = spot[1], spot[3], spot[4]
    frame:ClearAllPoints()
    frame:SetPoint(spot[1], UIParent, spot[2], spot[3], spot[4])
    fitter:Fit(label)
    repairs = repairs + 1
end

-- A newer LibWindow loaded later replaces SavePosition; the next refresh hooks that one.
local function hookSave()
    local lib = LibStub and LibStub("LibWindow-1.1", true)
    if type(lib) ~= "table" or type(lib.SavePosition) ~= "function" or lib.SavePosition == hookedSave then return end
    hooksecurefunc(lib, "SavePosition", function(frame) pcall(afterSave, lib, frame) end)
    hookedSave = lib.SavePosition
end

-- ---------------------------------------------------------------------
-- Bridge
-- ---------------------------------------------------------------------

function bridge:Refresh(reason)
    fitter:Refresh()
    pcall(hookSave)
end

function bridge:GetDiagnostics()
    return Shared.Describe("SilverDragonAnchors", fitter) .. " SilverDragonRepairs=" .. tostring(repairs)
end

if Shared.Register("SilverDragon", bridge, fitter) then bridge:Refresh("load") end
