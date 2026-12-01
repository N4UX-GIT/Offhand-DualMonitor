-- The Forever client reissues TOPLEFT on the manager for mouse and gamepad.
-- GetPoint can round the native -200 / -140 offsets when the UI is scaled.
local spanned, locked, geometryChanged, onEvent
local region = {}
UIParent = {GetEffectiveScale = function() return 1 end}
local bounds = {left = 1080, top = 900, width = 1600, height = 900}
local function noop() end
local offhand = {
    isForever = true,
    db = {},
    MainhandGeometry = {},
    Mainhand = {
        Update = noop, CreateAnchor = function() return region end,
        GetRect = function() bounds.isSpanned = spanned return bounds end,
        EnableForeverGamepadMainMenuAdapter = noop,
    },
    API = {RegisterGeometryCallback = function(_, callback) geometryChanged = callback end},
}
CreateFrame = function()
    return {
        RegisterEvent = noop, SetScript = function(_, _, fn) onEvent = fn end,
        SetFrameStrata = function(self, strata) self.strata = strata end,
        EnableMouse = function(self, mouse) self.mouse = mouse end,
        SetAllPoints = function(self, frame) self.bounds = frame end,
        ClearAllPoints = function(self) self.dx, self.dy = nil, nil end,
        SetPoint = function(self, point, _, _, x, y)
            if point == "TOPLEFT" then self.dx, self.dy = x, y end
        end,
        SetClipsChildren = function(self, clip) self.clips = clip end,
    }
end
InCombatLockdown = function() return locked end
hooksecurefunc = function(frame, method, hook)
    local original = frame[method]
    frame[method] = function(...) original(...) hook(...) end
end
assert(loadfile("Core/Mainhand.lua"))("Offhand", offhand)
spanned = true
geometryChanged() -- Blizzard's module can load after the span.
local manager = {
    parent = UIParent, point = {"TOPLEFT", UIParent, "TOPLEFT", -199.99997, -139.99998},
    GetNumPoints = function() return 1 end,
    GetPoint = function(self) return unpack(self.point) end,
    GetParent = function(self) return self.parent end,
    GetEffectiveScale = function() return 0.8 end,
    GetWidth = function() return 225 end,
    GetHeight = function(self) return self.height or 300 end,
    SetHeight = function(self, height) self.height = height end,
    IsProtected = function(self) return self.protected end,
    IsForbidden = function(self) return self.forbidden end,
    SetParent = function(self, parent) assert(not locked) self.parent = parent end,
    SetPoint = function(self, ...) self.point = {...} end,
}
CompactRaidFrameManager = manager
onEvent(nil, "ADDON_LOADED", "Blizzard_CompactRaidFrames")
local clip = manager.parent
assert(clip ~= UIParent and clip.bounds == region and clip.clips and clip.mouse == false)
assert(clip.strata == "DIALOG" and manager.point[2] == clip)
local function native(x) manager:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x, -140) end
native(0)
assert(manager.point[2] == clip and manager.point[4] == 0)
locked = true
native(-200)
assert(manager.point[2] == clip)
manager.protected = true
native(0)
assert(manager.point[2] == UIParent)
locked = false
onEvent(nil, "PLAYER_REGEN_ENABLED")
assert(manager.point[2] == clip)
spanned = false
geometryChanged()
assert(manager.parent == UIParent and manager.point[2] == UIParent and manager.point[4] == 0)
spanned = true
geometryChanged()
manager:SetPoint("CENTER", UIParent, "CENTER", 42, 10)
geometryChanged()
assert(manager.parent == UIParent and manager.point[1] == "CENTER" and manager.point[4] == 42)
manager.forbidden = true
native(0)
assert(manager.parent == UIParent)
manager.forbidden = false
offhand.isRetail, offhand.isForever = true, false
geometryChanged()
assert(manager.parent == UIParent, "Retail takes ownership only after placement")
assert(offhand.Mainhand:PlaceLeaderTools(9999, -500))
assert(offhand.db.leaderToolsPosition.x == 1 and offhand.db.leaderToolsPosition.y == 1)
assert(manager.parent == clip and clip.dx == 1420 and clip.dy == 112 - 660)
native(-200)
assert(manager.point[2] == clip and manager.point[4] == -200)
manager:SetHeight(500)
assert(clip.dy == 112 - 500, "a taller raid drawer must stay reachable")
locked = true
assert(not offhand.Mainhand:PlaceLeaderTools(1280, 700))
locked = false
spanned = false
geometryChanged()
assert(manager.parent == UIParent and manager.point[4] == -200)
spanned = true
bounds.width = 800
geometryChanged()
assert(manager.parent == clip and clip.dx == 620)
offhand.Mainhand:ResetLeaderTools()
assert(manager.parent == UIParent and next(offhand.db.leaderToolsPosition) == nil)
manager:SetPoint("CENTER", UIParent, "CENTER", 10, 20)
assert(not offhand.Mainhand:PlaceLeaderTools(1280, 700))
assert(manager.point[1] == "CENTER")
print("PASS Forever party dock ownership, scaled anchors, clipping, combat deferral and restore")
