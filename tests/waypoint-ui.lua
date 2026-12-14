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
local host = {}
assert(loadfile("Core/AddonResilience.lua"))("Offhand", host)
assert(loadfile("Core/Bridges.lua"))("Offhand", host)
local api = setmetatable({BRIDGE_CONTRACT = 1,
    RegisterBridge = function(_, b) bridge = b; return true end,
    RegisterGeometryCallback = function(_, fn) callback = fn end,
    GetGameRect = function() return {isSpanned = spanned} end,
    GetMainhandFrame = function() return mainhand end}, {__index = host.API})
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
UIParent = {GetEffectiveScale = function() return .5 end}
WUIPinpointFrame = frame(WUIFrame)
local card = frame(WUIPinpointFrame)
WUIPinpointFrame.Foreground = card
card.insets = {0,0,0,0}
card.GetEffectiveScale = function() return .25 end
card.GetClampRectInsets = function(self) return unpack(self.insets) end
card.SetClampRectInsets = function(self, ...) self.insets = {...} end
card.IsClampedToScreen = function(self) return self.clamped == true end
card.SetClampedToScreen = function(self, value) self.clamped = value end
api.GetGameRect = function() return {isSpanned=spanned, left=0, bottom=0, right=3840,
    top=2160, screenWidth=3840, screenHeight=3600} end
callback()
assert(card.clamped and card.insets[3] == 2880 and WUIPinpointFrame.parent == clip)
spanned = false
callback()
assert(not card.clamped and card.insets[3] == 0 and WUIPinpointFrame.parent == WUIFrame)
spanned = true
callback()
card.insets = {-2,2,2,-2}
callback()
spanned = false
callback()
assert(card.clamped and card.insets[3] == 2, "retain an external clamp")
print("PASS: optional Waypoint UI, Mainhand clip, combat deferral, restore and external parent")
