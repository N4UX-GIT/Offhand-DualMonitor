-- LibQTip-1.0 bridge (built into Offhand).
-- LibQTip-1.0 (LibQTip-1.0.lua, embedded by Decursive, SilverDragon and many data broker addons)
-- builds multi-column tooltips as plain frames on UIParent. An addon acquires one with
-- lib:Acquire(key, ...), anchors it itself or through tooltip:SmartAnchorTo(frame), and shows it.
-- SmartAnchorTo (GetTipAnchor) picks the side from the whole screen, and UIParent spans every
-- monitor with Offhand, so near the game monitor's inner edge the tooltip opens across the seam or
-- on the next monitor.
-- This file finds the library through LibStub and post-hooks lib:Acquire. Acquire returns the
-- tooltip, which a post-hook cannot see, so the hook reads it where Acquire stores it,
-- lib.activeTooltips[key]. Every tooltip frame seen (also the ones already in activeTooltips,
-- swept on non-tick refreshes) gets one OnShow observer that asks Offhand to keep it on the game
-- monitor: QueuePopupBounds with spillOnly, so Offhand moves it one frame later only when the
-- pointer is on the game monitor and the tooltip crosses an edge of the game rectangle. A tooltip
-- already shown when first seen (a new frame is shown from creation, and a tooltip acquired again
-- without a release stays shown) is queued once at that moment. Released tooltips go back to
-- lib.tooltipHeap and come back from Acquire as the same frame (AcquireTooltip, ReleaseTooltip),
-- so the hook is per frame and stays.
-- The library is embedded, so this file registers on every Forever client and looks LibQTip up
-- through LibStub until it is found. A newer copy redefines Acquire on the same table and raises
-- its minor version, so the hook key carries the minor and a non-tick refresh hooks it again.
-- Nothing is replaced, nothing is moved here and nothing is saved.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.IsForever) ~= "function" or not Shared.IsForever() then return end

local MAJOR = "LibQTip-1.0"

local bridge = {}

local lib, minor                     -- the library once found, and its minor version
local watched = setmetatable({}, { __mode = "k" })   -- tooltip frames with the OnShow hook
local tooltips, queued = 0, 0

-- Offhand decides whether to move it; spillOnly leaves a tooltip opened on another monitor there.
local function queue(tip)
    if type(API.QueuePopupBounds) ~= "function" then return end
    if API.QueuePopupBounds(tip, nil, nil, true) then queued = queued + 1 end
end

local function watch(tip)
    if type(tip) ~= "table" or watched[tip] then return end
    if tip.IsForbidden and tip:IsForbidden() then return end
    -- LibQTip 49 (Decursive) overrides HookScript to call geterrorhandler()
    -- directly. Observe its permanent ScrollFrame child instead. It follows the
    -- tooltip's visibility through release and reuse without touching owner scripts.
    local observer = tip
    if tip.HookScript ~= UIParent.HookScript then
        observer = tip.scrollFrame
        if type(observer) ~= "table" or (observer.IsForbidden and observer:IsForbidden())
            or type(observer.GetParent) ~= "function" or observer:GetParent() ~= tip then return end
    end
    if type(observer.HookScript) ~= "function" or observer.HookScript ~= UIParent.HookScript then return end
    observer:HookScript("OnShow", function() pcall(queue, tip) end)
    watched[tip] = true
    tooltips = tooltips + 1
    if type(tip.IsShown) == "function" and tip:IsShown() then queue(tip) end
end

-- lib:Acquire(key, ...) stores the tooltip in lib.activeTooltips[key] (LibQTip-1.0.lua lib:Acquire).
local function onAcquire(_, key)
    if key == nil or type(lib.activeTooltips) ~= "table" then return end
    watch(lib.activeTooltips[key])
end

-- Tooltips acquired before the hook, or through a copy of Acquire an addon kept.
local function sweep()
    if type(lib.activeTooltips) ~= "table" then return end
    for _, tip in pairs(lib.activeTooltips) do pcall(watch, tip) end
end

local function lookup(full)
    if lib and not full then return true end
    if type(LibStub) ~= "table" and type(LibStub) ~= "function" then return lib ~= nil end
    local ok, found, version = pcall(LibStub, MAJOR, true)
    if ok and type(found) == "table" then lib, minor = found, version end
    return lib ~= nil
end

function bridge:Refresh(reason)
    local full, first = reason ~= "tick", lib == nil
    if not lookup(full) then return end
    if full or first then
        Shared.HookOnce(lib, "Acquire", "LibQTip:" .. tostring(minor), onAcquire)
        pcall(sweep)
    end
end

function bridge:GetDiagnostics()
    local version = type(minor) == "number" and minor == math.floor(minor) and string.format("%d", minor) or "-"
    return "LibQTipLib=" .. version .. " LibQTipTooltips=" .. tostring(tooltips) .. " LibQTipQueued=" .. tostring(queued)
end

Shared.Start("LibQTip", bridge)
