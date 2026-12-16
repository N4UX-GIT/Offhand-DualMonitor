-- Waypoint UI on a stacked and a side-by-side layout: the pinpoint (quest
-- text above the marker) is clipped with the pillar, the navigator stays inside
-- Mainhand, and the navigation overlay follows the game rectangle's top while
-- it is at Waypoint UI's default. Everything returns when the span ends.
local combat, hooks = false, 0
local rect = {isSpanned = false, left = 0, bottom = 0, right = 1000, top = 1000}
local mainhand = {}

local function NewFrame(parent)
    local frame = {parent = parent, points = {}, width = 46, height = 46, scale = 1, scripts = {}}
    function frame:IsForbidden() return false end
    function frame:IsProtected() return self.protected == true end
    function frame:GetParent() return self.parent end
    function frame:SetParent(p) self.parent = p end
    function frame:GetFrameStrata() return "BACKGROUND" end
    function frame:GetFrameLevel() return 1 end
    function frame:SetFrameStrata() end
    function frame:SetFrameLevel() end
    function frame:SetClipsChildren(value) self.clips = value end
    function frame:SetAllPoints(region) self.region = region end
    function frame:EnableMouse() end
    function frame:GetNumPoints() return #self.points end
    function frame:GetPoint(index)
        local point = self.points[index or 1]
        if point then return unpack(point, 1, point.n) end
    end
    function frame:ClearAllPoints() self.points = {} end
    function frame:SetPoint(...) self.points[#self.points + 1] = {n = select("#", ...), ...} end
    function frame:GetWidth() return self.width end
    function frame:GetHeight() return self.height end
    function frame:GetScale() return self.scale end
    function frame:GetEffectiveScale() return self.scale end
    function frame:HookScript(script, fn) self.scripts[script] = fn end
    return frame
end

UIParent = NewFrame()
UIParent.width, UIParent.height = 1000, 1000
WorldFrame = NewFrame()
function WorldFrame:GetCenter() return (rect.left + rect.right) / 2, (rect.bottom + rect.top) / 2 end

local event
CreateFrame = function(_, _, parent)
    if parent then return NewFrame(parent) end
    return {RegisterEvent = function() end, SetScript = function(_, _, fn) event = fn end}
end
InCombatLockdown = function() return combat end
hooksecurefunc = function(target, method, fn)
    hooks = hooks + 1
    local original = target[method]
    target[method] = function(self, ...)
        local results = {original(self, ...)}
        fn(self, ...)
        return unpack(results)
    end
end

local namespaces, callback = {}, nil
local host = {}
assert(loadfile("Core/AddonResilience.lua"))("Offhand", host)
assert(loadfile("Core/Bridges.lua"))("Offhand", host)
local api = setmetatable({BRIDGE_CONTRACT = 1,
    RegisterBridge = function() return true end,
    RegisterGeometryCallback = function(_, fn) callback = fn end,
    GetBridgeNamespace = function(name) namespaces[name] = namespaces[name] or {}; return namespaces[name] end,
    GetGameRect = function()
        local copy = {}
        for key, value in pairs(rect) do copy[key] = value end
        return copy
    end,
    GetMainhandFrame = function() return mainhand end}, {__index = host.API})
assert(loadfile("Bridges/Shared/DefaultAnchors.lua"))("Offhand", {API = api})

WUIFrame = NewFrame(UIParent)
WUIWaypointFrame = NewFrame(WUIFrame)
WUIWaypointFrame.Beam = {}
WUIPinpointFrame = NewFrame(WUIFrame)
WUINavigatorFrame = NewFrame(WUIFrame)
WUINavigatorFrame.Arrow = NewFrame(WUINavigatorFrame)
WUINavigatorFrame.Arrow.width, WUINavigatorFrame.Arrow.height = 58, 58
WUINavigationOverlayFrame = NewFrame(UIParent)
WUINavigationOverlayFrame.protected = true -- a secure button
WUINavigationOverlayFrame:SetPoint("TOP", UIParent, "TOP", 0, -20)
assert(loadfile("Bridges/WaypointUI/Bridge.lua"))("Offhand", {API = api})

local function near(a, b) return math.abs(a - b) < 0.01 end
local function at(frame, point, x, y)
    local p, rel, relPoint, px, py = frame:GetPoint(1)
    return frame:GetNumPoints() == 1 and p == point and relPoint == point
        and (rel == UIParent or rel == WorldFrame) and near(px, x) and near(py, y)
end
-- Waypoint UI's own navigator placement (NavigatorMixin:UpdatePosition).
local function place(x, y)
    WUINavigatorFrame:ClearAllPoints()
    WUINavigatorFrame:SetPoint("CENTER", WorldFrame, "CENTER", x, y)
end

-- Not spanned: nothing moves.
place(0, 400)
assert(WUIPinpointFrame.parent == WUIFrame and at(WUINavigatorFrame, "CENTER", 0, 400)
    and at(WUINavigationOverlayFrame, "TOP", 0, -20), "an unspanned client must be left alone")

-- Stacked, game below: the game is the lower half of the canvas.
rect.isSpanned, rect.left, rect.bottom, rect.right, rect.top = true, 0, 0, 1000, 500
callback()
local clip = WUIWaypointFrame.parent
assert(clip ~= WUIFrame and clip.clips and clip.region == mainhand and WUIPinpointFrame.parent == clip,
    "the pinpoint must be clipped at Mainhand with the pillar")
assert(at(WUINavigationOverlayFrame, "TOP", 0, -520), "the overlay must follow the game's top edge")
assert(at(WUINavigatorFrame, "CENTER", 0, 221), "the navigator must stop 29 units under the game's top")
place(-300, -100)
assert(at(WUINavigatorFrame, "CENTER", -300, -100), "a navigator inside Mainhand must keep its offsets")
place(0, -400)
assert(at(WUINavigatorFrame, "CENTER", 0, -221), "the navigator must stop above the game's bottom")
-- Waypoint UI re-renders the overlay at its default spot on every step.
WUINavigationOverlayFrame:ClearAllPoints()
WUINavigationOverlayFrame:SetPoint("TOP", UIParent, "TOP", 0, -20)
assert(at(WUINavigationOverlayFrame, "TOP", 0, -520), "a reasserted default must be fitted again at once")

-- Side by side, Mainhand on the right half.
rect.left, rect.bottom, rect.right, rect.top = 500, 0, 1000, 1000
callback()
assert(WUIPinpointFrame.parent == clip and at(WUINavigationOverlayFrame, "TOP", 250, -20),
    "side by side, the overlay must follow the game's top centre")
assert(at(WUINavigatorFrame, "CENTER", 0, -400), "the navigator inside Mainhand keeps the vendor's offsets")
place(400, 0)
assert(at(WUINavigatorFrame, "CENTER", 221, 0), "the navigator must stop left of Mainhand's right edge")

-- Combat: the secure overlay waits; the unprotected navigator does not.
combat = true
rect.left, rect.right = 0, 500
callback()
assert(at(WUINavigationOverlayFrame, "TOP", 250, -20), "the secure overlay must not move in combat")
assert(at(WUINavigatorFrame, "CENTER", 221, 0), "the navigator follows the new Mainhand at once")
combat = false
event(nil, "PLAYER_REGEN_ENABLED")
assert(at(WUINavigationOverlayFrame, "TOP", -250, -20), "the overlay must follow after combat")

-- A spot the player dragged the overlay to is theirs.
WUINavigationOverlayFrame:ClearAllPoints()
WUINavigationOverlayFrame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40, -60)
callback()
assert(at(WUINavigationOverlayFrame, "TOPLEFT", 40, -60), "a dragged overlay must be left alone")
WUINavigationOverlayFrame:ClearAllPoints()
WUINavigationOverlayFrame:SetPoint("TOP", UIParent, "TOP", 0, -20)

-- Unspanned: everything returns to Waypoint UI's own.
rect.isSpanned, rect.left, rect.bottom, rect.right, rect.top = false, 0, 0, 1000, 1000
local hooked = hooks
callback()
assert(WUIWaypointFrame.parent == WUIFrame and WUIPinpointFrame.parent == WUIFrame,
    "unspanning must give both clipped frames back to WUIFrame")
assert(at(WUINavigatorFrame, "CENTER", 400, 0), "unspanning must restore the vendor's navigator offsets")
assert(at(WUINavigationOverlayFrame, "TOP", 0, -20), "unspanning must restore the overlay's default")
assert(hooks == hooked, "repeated updates must not hook again")
local previous = WUINavigatorFrame
WUINavigatorFrame = NewFrame(WUIFrame)
rect.isSpanned, rect.top = true, 500
place(0, 400)
callback()
assert(at(WUINavigatorFrame, "CENTER", 0, 227), "pick up the replacement navigator's existing anchor")
previous:ClearAllPoints()
previous:SetPoint("CENTER", WorldFrame, "CENTER", 55, 20)
assert(at(WUINavigatorFrame, "CENTER", 0, 227), "the old navigator cannot reposition its replacement")
WUINavigatorFrame:ClearAllPoints()
callback()
assert(WUINavigatorFrame:GetNumPoints() == 0, "a cleared navigator anchor belongs to the vendor")
print("PASS: Waypoint UI pinpoint clip, navigator clamp and overlay on stacked and side-by-side layouts")
