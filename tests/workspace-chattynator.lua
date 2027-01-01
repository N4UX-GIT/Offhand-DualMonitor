local addon, namespace, bridge = {}, {}
local function Yes() return true end
local function No() return false end
local version, combat = "250", false
C_AddOns = {GetAddOnMetadata = function() return version end}
InCombatLockdown = function() return combat end
UIParent = {GetName = function() return "UIParent" end}
local handler = {IsForbidden = No}
local frame = {
    point = {"TOPLEFT", UIParent, "TOPLEFT", 40, -40},
    ScrollingMessages = {}, ButtonsBar = {}, TabsBar = {},
    IsForbidden = No, IsShown = Yes, scale = 1,
    GetScale = function(self) return self.scale end,
    SetScale = function(self, value) assert(not combat); self.scale = value end,
    GetParent = function() return handler end,
    GetID = function() return 1 end,
}
function frame:GetSize() return 360, 190 end
function frame:GetPoint() return unpack(self.point) end
function handler:GetPoint() return "TOPLEFT", frame end
Chattynator = {API = {GetHyperlinkHandler = function() return handler end}}
local windows = {{position = {"TOPLEFT", "UIParent", "TOPLEFT", 40, -40}, size = {360, 190}}}
local mockVendor = {Display = {ChatFrameMixin = {}}, Config = {Get = function() return windows end, Options = {}}}
if arg and arg[1] then
    assert(loadfile(arg[1]))(mockVendor)
    frame.SavePosition = mockVendor.Display.ChatFrameMixin.SavePosition
    frame.SaveSize = mockVendor.Display.ChatFrameMixin.SaveSize
else
    function frame:SavePosition()
        local p, anchor, rp, x, y = self:GetPoint()
        windows[1].position = {p, anchor.GetName and anchor:GetName() or "UIParent", rp, x, y}
    end
    function frame:SaveSize() windows[1].size = {self:GetSize()} end
end
function CreateFrame(_, name)
    assert(name == nil, "A named anchor would leak into the provider's saves")
    return {GetName = function() end, SetPoint = function(self, _, _, _, x, y) self.x, self.y = x, y end}
end
local h = {
    PublicNumber = function(v) return type(v) == "number" end,
    CanLayoutAddonOptions = function() return not combat end,
    ReadWindowPoint = function(f) return f.point end,
    OwnsOptionsPoint = function(f, state) for i=1,5 do if f.point[i] ~= state.applied[i] then return false end end return true end,
    FrameBounds = function(f)
        local _, anchor, _, x, y = f:GetPoint()
        x, y = x + (anchor.x or 0), 800 + y + (anchor.y or 0)
        return x, x + 360, y, y - 190
    end,
}
addon.API = {
    BRIDGE_CONTRACT = 1, RegisterAddonData = function() end, IsForeverClient = Yes, RegisterBridge = function(_, b) bridge = b end,
    GetBridgeNamespace = function() return namespace end, GetOptionsWindowHelpers = function() return h end,
    IsLoggingOut = No, IsInputReserved = No, IsGeometryTransitionActive = No, IsControllerOwned = No,
    IsNativeGamepadInterface = No, IsHUDEditing = No,
    UpdateBridgePoint = function(_, _, f, point)
        assert(not combat and f.point[1] == point[1])
        f.point = point
        return true
    end,
}
assert(loadfile("Bridges/Chattynator/Bridge.lua"))("Offhand", addon)
local zone = namespace.WorkspaceZone
assert(zone:GetWindow() == frame and zone:FitScale(frame, .95, .9, 1) == .9)
assert(not zone:FitScale(frame, 1, .5, 1))
assert(zone:Place(frame, 1250, 730, .9) and zone:Matches(frame,1250,730,.9))
frame:SavePosition()
frame:SaveSize()
assert(table.concat(windows[1].position,",") == "TOPLEFT,UIParent,TOPLEFT,40,-40")
assert(windows[1].size[1] == 360 and windows[1].size[2] == 190)
assert(zone:Place(frame, 900, 630, .95) and zone:Matches(frame, 900, 630, .95))
combat = true
assert(not zone:Place(frame, 1250, 730, 1) and not zone:Release())
combat = false
assert(zone:Release() and frame.point[2] == UIParent and frame.point[4] == 40 and frame.scale == 1)
assert(zone:Place(frame, 1250, 730, 1))
frame.point = {"TOPLEFT", UIParent, "TOPLEFT", 75, -50}
assert(zone:Release() and frame.point[4] == 75, "Release must yield to a new vendor anchor")
-- The assigned panel has already wrapped the temporary point on span return.
OffhandCharDB = {}
function UIParent:GetWidth() return 2100 end
frame.ScrollingMessagesWrapper = {}
frame.IsProtected = No
function frame:GetNumPoints() return 1 end
function frame:GetWidth() return 360 end
function frame:GetHeight() return 190 end
addon.API.PlaceBridgeWindow = function(_, _, f, p) assert(p[2] == UIParent); f.point = p; return true end
addon.WorkspaceZones = {HasPanel=Yes, Restore=function(_, f, name)
    assert(name=="PrimaryChatWindow" and zone:Place(f,1250,730,.9))
end}
frame.point = {"BOTTOM",UIParent,"BOTTOM",-270,16}
bridge:SavePrimaryChatPosition(true)
assert(OffhandCharDB.chattySpanPosition and windows[1].position[1]=="BOTTOMLEFT")
assert(zone:Place(frame,1250,730,.9))
local save = frame.SavePosition
frame.SavePosition = function() error("provider failed") end
bridge:SavePrimaryChatPosition(false)
assert(OffhandCharDB.chattySpanPosition and zone:Matches(frame,1250,730,.9))
assert(frame.point[1]=="BOTTOMLEFT" and frame.point[4]==8)
frame.SavePosition = save
bridge:SavePrimaryChatPosition(false)
assert(not OffhandCharDB.chattySpanPosition and zone:Matches(frame,1250,730,.9))
frame:SavePosition()
assert(windows[1].position[1]=="BOTTOM" and windows[1].position[4]==-270)
assert(zone:Release() and frame.point[2]==UIParent and frame.point[5]==16)
version = "251"
assert(zone:GetWindow()==frame and zone:Place(frame,1250,730,.9))
assert(zone:Matches(frame,1250,730,.9) and zone:Release())
assert(frame.point[1]=="BOTTOM" and frame.point[2]==UIParent and frame.point[4]==-270)
-- On UI reload a current display may still be debouncing. Replay the
-- existing assignment during this one entry without opening a drag path.
local m = {physicalWidth=4200,physicalHeight=1600,screenWidth=2100,screenHeight=800,
    topologyStatus="READY",isSpanned=true,companionTopology=true}
function GetPhysicalScreenSize() return 4200,1600 end
function UIParent:GetHeight() return 800 end
addon.API.IsEnabled,addon.API.IsGeometryTransitionActive = Yes,Yes
addon.API.GetViewportMetrics = function() return m end
assert(not zone:GetWindow())
for _,k in ipairs({"physicalWidth","screenHeight","topologyStatus","companionTopology"}) do
    local value = m[k]
    m[k] = type(value)=="number" and value-1 or false
    bridge:BeginSession()
    assert(frame.point[2]==UIParent)
    m[k] = value
end
combat = true
bridge:BeginSession()
combat = false
addon._hasEnteredWorld = true
bridge:BeginSession()
assert(frame.point[2]==UIParent)
addon._hasEnteredWorld = false
bridge:BeginSession()
assert(zone:Matches(frame,1250,730,.9) and not zone:GetWindow())
assert(zone:Release() and frame.point[4]==-270 and frame.scale==1)
addon.API.IsGeometryTransitionActive = No
version = "252"
assert(not zone:GetWindow() and not zone:Place(frame, 1250, 730, 1))
print("PASS: Chattynator zone move, provider save, rollback boundaries and version guard")

