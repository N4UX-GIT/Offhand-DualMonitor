-- ThreatClassic2 bridge (built into Offhand).
-- ThreatClassic2 places its threat meter ThreatClassic2BarFrame at UIParent's
-- top-left corner (config.lua default position TOPLEFT 50,-200, applied by
-- core.lua SetupFrame and UpdateFrame). With Offhand, UIParent spans every
-- monitor, and the game rectangle is not always the leftmost or top one, so that
-- corner can be off the game monitor. Its aggro warning flash Tc2FlashFrame
-- (core.lua FlashScreen) fills the whole UIParent with SetAllPoints, and so does
-- its texture, so under a span the red flash covers every monitor.
-- This file moves the meter to the same corner of the game rectangle while it
-- is still at ThreatClassic2's default (or where this file last put it), and
-- fits the flash frame and its texture to the game rectangle; when not spanned
-- the flash gets ThreatClassic2's own SetAllPoints(UIParent) back. The flash is
-- made on the first warning and fitted as it shows.
-- Left alone on purpose: a meter the player dragged (ThreatClassic2 saves the
-- dragged TOPLEFT offsets itself), the options (AceConfigDialog and the
-- Blizzard settings panel), the header's context menu (MenuUtil), and the
-- position sliders whose range core.lua takes from GetScreenWidth().
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("ThreatClassic2") then return end

local fitter = Shared.NewAnchorFitter({
    ThreatClassic2BarFrame = { "TOPLEFT", "TOPLEFT", 50, -200 },   -- config.lua, core.lua
})
local bridge = {}

-- ---------------------------------------------------------------------
-- Warning flash: Tc2FlashFrame and its texture fill UIParent
-- ---------------------------------------------------------------------

local FLASH = "Tc2FlashFrame"
local flashFitted, flashHooked = false, false
local flashFits = 0

-- True while the region holds exactly the two anchors of SetAllPoints(target).
local function fills(region, target)
    if region:GetNumPoints() ~= 2 then return false end
    for i = 1, 2 do
        local point, rel, relPoint, x, y = region:GetPoint(i)
        if (point ~= "TOPLEFT" and point ~= "BOTTOMRIGHT") or relPoint ~= point or rel ~= target
            or not Shared.Near(x, 0) or not Shared.Near(y, 0) then return false end
    end
    return true
end

-- True while the frame holds exactly the two anchors this file gives it.
local function onRect(frame, x1, y1, x2, y2)
    if frame:GetNumPoints() ~= 2 then return false end
    local p1, rel1, rp1, ax, ay = frame:GetPoint(1)
    local p2, rel2, rp2, bx, by = frame:GetPoint(2)
    if p1 == "TOPRIGHT" then
        p1, rel1, rp1, ax, ay, p2, rel2, rp2, bx, by = p2, rel2, rp2, bx, by, p1, rel1, rp1, ax, ay
    end
    return p1 == "BOTTOMLEFT" and rp1 == "BOTTOMLEFT" and rel1 == UIParent and Shared.Near(ax, x1) and Shared.Near(ay, y1)
        and p2 == "TOPRIGHT" and rp2 == "BOTTOMLEFT" and rel2 == UIParent and Shared.Near(bx, x2) and Shared.Near(by, y2)
end

local function onOurShape(frame)
    if frame:GetNumPoints() ~= 2 then return false end
    for i = 1, 2 do
        local point, rel, relPoint = frame:GetPoint(i)
        if (point ~= "BOTTOMLEFT" and point ~= "TOPRIGHT") or relPoint ~= "BOTTOMLEFT" or rel ~= UIParent then return false end
    end
    return true
end

local function fitFlash()
    local frame = _G[FLASH]
    if type(frame) ~= "table" or type(frame.GetPoint) ~= "function" then return end
    if frame.IsForbidden and frame:IsForbidden() then return end
    if frame.IsProtected and frame:IsProtected() and InCombatLockdown() then return end
    if not flashHooked and type(frame.HookScript) == "function" then
        flashHooked = true
        frame:HookScript("OnShow", function() pcall(fitFlash) end)
    end
    local texture = frame.texture
    if type(texture) ~= "table" or type(texture.GetPoint) ~= "function" then texture = nil end
    if not Shared.IsSpanned() then
        if not flashFitted then return end
        if onOurShape(frame) then
            frame:ClearAllPoints()
            frame:SetAllPoints(UIParent)
        end
        if texture and fills(texture, frame) then
            texture:ClearAllPoints()
            texture:SetAllPoints(UIParent)
        end
        flashFitted = false
        return
    end
    local scale, base = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if type(scale) ~= "number" or scale <= 0 or type(base) ~= "number" or base <= 0 then return end
    local l, b, r, t = Shared.GameRect()
    local k = base / scale
    local x1, y1, x2, y2 = l * k, b * k, r * k, t * k
    if not (fills(frame, UIParent) or (flashFitted and onOurShape(frame))) then return end
    if not onRect(frame, x1, y1, x2, y2) then
        frame:ClearAllPoints()
        frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x1, y1)
        frame:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", x2, y2)
        flashFits = flashFits + 1
    end
    flashFitted = true
    if texture and fills(texture, UIParent) then
        texture:ClearAllPoints()
        texture:SetAllPoints(frame)
    end
end

-- ---------------------------------------------------------------------
-- Bridge
-- ---------------------------------------------------------------------

function bridge:Refresh(reason)
    fitter:Refresh()
    pcall(fitFlash)
end

function bridge:GetDiagnostics()
    local flash = "none"
    if type(_G[FLASH]) == "table" then flash = flashFitted and "fitted" or "default" end
    return Shared.Describe("ThreatClassic2Anchors", fitter) .. " ThreatClassic2Flash=" .. flash
        .. " ThreatClassic2FlashFits=" .. tostring(flashFits)
end

if Shared.Register("ThreatClassic2", bridge, fitter) then bridge:Refresh("load") end
