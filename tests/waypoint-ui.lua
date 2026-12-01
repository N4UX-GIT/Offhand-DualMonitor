local callback, event, bridge, spanned, combat, created = nil, nil, nil, true, false, 0
local mainhand = {}
local function frame(parent)
    return {
        parent = parent,
        IsForbidden = function() return false end,
        IsProtected = function(self) return self.protected end,
        GetParent = function(self) return self.parent end,
        SetParent = function(self, p) self.parent = p end,
        GetFrameStrata = function() return "BACKGROUND" end,
        GetFrameLevel = function() return 1 end,
        SetClipsChildren = function(self, value) self.clips = value end,
        SetAllPoints = function(self, region) self.region = region end,
        SetFrameLevel = function() end, SetFrameStrata = function() end,
        EnableMouse = function(_, enabled) assert(not enabled) end,
    }
end
CreateFrame = function(_, _, parent)
    if parent then created = created + 1; return frame(parent) end
    return {RegisterEvent = function() end, SetScript = function(_, _, fn) event = fn end}
end
InCombatLockdown = function() return combat end
local api = {BRIDGE_CONTRACT = 1,
    RegisterBridge = function(_, b) bridge = b; return true end,
    RegisterGeometryCallback = function(_, fn) callback = fn end,
    GetGameRect = function() return {isSpanned = spanned} end,
    GetMainhandFrame = function() return mainhand end}
assert(loadfile("Bridges/WaypointUI/Bridge.lua"))("Offhand", {API = api})
assert(created == 0 and not bridge and not event)
WUIFrame = frame()
WUIWaypointFrame = frame(WUIFrame)
WUIWaypointFrame.Beam = {}
assert(loadfile("Bridges/WaypointUI/Bridge.lua"))("Offhand", {API = api})
local clip = WUIWaypointFrame.parent
assert(clip ~= WUIFrame and clip.parent == WUIFrame and clip.clips and clip.region == mainhand)
callback()
assert(created == 1 and WUIWaypointFrame.parent == clip)
spanned, combat = false, true
callback()
assert(WUIWaypointFrame.parent == clip)
combat = false
event(nil, "PLAYER_REGEN_ENABLED")
assert(WUIWaypointFrame.parent == WUIFrame)
spanned, WUIWaypointFrame.protected = true, true
callback()
assert(WUIWaypointFrame.parent == WUIFrame)
WUIWaypointFrame.protected = false
callback()
assert(WUIWaypointFrame.parent == clip)
local external = frame()
WUIWaypointFrame:SetParent(external)
spanned = false
callback()
spanned = true
callback()
assert(WUIWaypointFrame.parent == external and created == 1)
print("PASS: optional Waypoint UI, Mainhand clip, combat deferral, restore and external parent")
