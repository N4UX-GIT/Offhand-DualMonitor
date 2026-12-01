-- Waypoint UI attaches its world marker to C_Navigation's moving frame.
-- Clip the rendered pillar at Mainhand while preserving that tracking anchor.
local _, shared = ...
local addon = type(shared) == "table" and (shared.Offhand or shared)
local API = addon and addon.API
if not API or API.BRIDGE_CONTRACT ~= 1 or not API.RegisterGeometryCallback
    or not _G.WUIFrame or not _G.WUIWaypointFrame or not _G.WUIWaypointFrame.Beam then return end

local bridge = {contract = API.BRIDGE_CONTRACT}
local clip, marker, nativeParent

local function Accessible(frame)
    return frame and frame.IsProtected and not frame:IsProtected()
        and frame.IsForbidden and not frame:IsForbidden()
end

local function Update()
    if InCombatLockdown and InCombatLockdown() then return end
    local root, parent = _G.WUIWaypointFrame, _G.WUIFrame
    if marker and (root ~= marker or nativeParent ~= parent or not API.GetGameRect().isSpanned) then
        if not Accessible(marker) or not Accessible(nativeParent) then return end
        if marker:GetParent() == clip then marker:SetParent(nativeParent) end
        marker, nativeParent = nil, nil
    end
    if not Accessible(root) or not Accessible(parent) or not root.Beam
        or root:GetParent() ~= parent or not API.GetGameRect().isSpanned then return end
    local mainhand = API.GetMainhandFrame()
    if not mainhand then return end
    if not clip or clip:GetParent() ~= parent then
        clip = CreateFrame("Frame", nil, parent)
        if not clip.SetClipsChildren then return end
        clip:EnableMouse(false)
        clip:SetFrameStrata(root:GetFrameStrata())
        clip:SetFrameLevel(parent:GetFrameLevel())
        clip:SetAllPoints(mainhand)
        clip:SetClipsChildren(true)
    end
    if not clip.SetClipsChildren then return end
    root:SetParent(clip)
    marker, nativeParent = root, parent
end

function bridge:GetDebugDiagnostics()
    if _G.WUIWaypointFrame then
        return "Waypoint UI", "Pillar Mainhand clipping=" ..
            (marker and marker:GetParent() == clip and "active" or "inactive")
    end
end

if API.RegisterBridge("WaypointUI", bridge) then
    API.RegisterGeometryCallback(bridge, function() Update(); return true end)
    local events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:SetScript("OnEvent", Update)
    Update()
end
