-- RestedXP Guides. Guide ownership rules below are independent of the arrow.
-- RestedXP saves its own anchors on logout and reload, so automatic popup recovery leaves RXPFrame,
-- RXPItemFrame and the V2 guide window alone (frame rule preservePopup). V2 exposes an AceGUI
-- widget, RXPV2GuideWindow, whose actual UIParent child (its frame field) is anonymous. That frame
-- is also the anonymous root the missing-window recovery may bring back, reported under the
-- widget's name (frame rule recoverableGuide).
-- RXPFrame and RXPItemFrame are vendor gameplay frames (frame rule vendorGameplay, by name or
-- as those globals): Offhand neither saves nor gathers their placement, and popup recovery
-- leaves them alone by either test as well. Their positions are never recorded, and records
-- older passes saved are scrubbed from every profile (frame rule unsavedPosition); that is
-- also used during profile migration, when the guide may not be loaded.
-- Addon window catalog: the RXPGuides guide window, which it places and closes itself.
-- Registered on every client, like the checks it replaces; the widget is read when asked.

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or API.BRIDGE_CONTRACT ~= 1 or type(API.RegisterAddonData) ~= "function" then return end

local GUIDE = { widget = { "RXPV2GuideWindow", "frame" } }
local FRAMES = { names = { "RXPFrame", "RXPItemFrame" } }
local GLOBALS = { identity = { "RXPFrame", "RXPItemFrame" } }

API.RegisterAddonData("RestedXP", {
    frameRules = {
        preservePopup = { FRAMES, GUIDE, GLOBALS },
        recoverableGuide = { GUIDE },
        vendorGameplay = { FRAMES, GLOBALS },
        unsavedPosition = { FRAMES },
    },
    catalogs = {
        RXPGuides = {
            guide = {position = "addon", close = "native"},
        },
    },
})

-- RXPGuides 4.11.48 resets to TOP. Earlier versions reset to CENTER +200.
-- Both belong to the game display. A dragged arrow belongs to RestedXP.
local Shared = API.GetBridgeNamespace and API.GetBridgeNamespace("Shared")
if not Shared or not Shared.NewOwnedFitter or not Shared.HookOnce then return end
local ID = "RestedXP"
local key = "RXPG_ARROW"
local bridge, hooked = {}, nil
local function arrow()
    local provider, frame = _G.RXP, _G.RXPG_ARROW
    if type(provider) == "table" and type(frame) == "table" and provider.arrowFrame == frame
        and type(provider.enabledFrames) == "table" and provider.enabledFrames.arrowFrame == frame
        and hooked and provider.settings == hooked and frame.savePosition ~= false
        and frame.GetParent and frame:GetParent() == UIParent then return frame end
end

-- Only undo our own offset immediately after the provider saves this frame.
-- Do not touch an existing profile at login or on a geometry refresh.
local function savedPoint(frame)
    local profile = hooked.profile
    local positions = profile and profile.framePositions
    local points = positions and positions.arrowFrame
    local p = type(points) == "table" and #points == 1 and points[1]
    if type(p) ~= "table" or p[2] ~= "UIParent" then return end
    local a, _, b, x, y = frame:GetPoint(1)
    if p[1] == a and p[3] == b and p[4] == x and p[5] == y then return p end
end

local fitter = Shared.NewOwnedFitter(ID, {
    [key] = { "TOP", "TOP", 0, 0, get = arrow,
        also = { { "CENTER", "CENTER", 0, 200 } },
        saved = {
            matches = function(frame) return savedPoint(frame) ~= nil end,
            write = function(x, y, frame)
                local p = savedPoint(frame)
                if p then p[4], p[5] = x, y end
            end,
        },
    },
})

local function afterSave(settings)
    if settings == hooked then fitter:KeepSaved(key) end
end
local function fit()
    fitter:Watch(key)
end
function bridge:Refresh()
    local provider = _G.RXP
    local settings = type(provider) == "table" and provider.settings
    if type(settings) ~= "table" or not provider.arrowFrame then return end
    if not Shared.HookOnce(settings, "SaveFramePositions", ID, afterSave) then return end
    hooked = settings
    Shared.HookOnce(provider, "ResetArrowPosition", ID, fit)
    Shared.HookOnce(settings, "LoadFramePositions", ID, fit)
    fit()
end
function bridge:CollectSupport(probe)
    local frame=arrow()
    if not frame or frame:IsForbidden() then return end
    local a,parent,b,x,y=frame:GetPoint(1)
    local default=self:IsDefaultOnMainhand(key) or (frame:GetNumPoints()==1 and parent==UIParent
        and a==b and x==0 and ((a=="TOP" and y==0) or (a=="CENTER" and y==200)))
    probe:Value("default",default==true)
    probe:Frame("arrow",frame,nil,default and "main" or nil)
end
function bridge:GetDiagnostics()
    if arrow() then return Shared.Describe("RestedXPArrow", fitter) end
end
Shared.Start(ID, bridge, fitter, {"RXPGuides"})
