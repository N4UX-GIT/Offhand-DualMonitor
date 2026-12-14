-- Waypoint UI attaches its world marker (WUIWaypointFrame: icon, 500-unit
-- beam and the name, distance and arrival footer) and its pinpoint box
-- (WUIPinpointFrame: the quest text shown 75 units above the target) to
-- C_Navigation's moving frame. Both are clipped at Mainhand while preserving
-- that tracking anchor, as a single screen cuts them at its own edge.
-- The navigator (WUINavigatorFrame), shown when the target is off screen,
-- circles WorldFrame's centre on an ellipse whose radii grow with camera zoom
-- and the vendor's distance setting, and is clamped to the whole spanned
-- screen; it is kept inside Mainhand after each placement.
-- The navigation overlay (WUINavigationOverlayFrame) defaults to UIParent's
-- top centre, the far monitor of a stacked layout or the seam of a
-- side-by-side one; it follows the game rectangle's top while it is still at
-- that default. A spot the player dragged it to is left alone.
local _, shared = ...
local addon = type(shared) == "table" and (shared.Offhand or shared)
local API = addon and addon.API
if not API or API.BRIDGE_CONTRACT ~= 1 or not API.RegisterGeometryCallback
    or not _G.WUIFrame or not _G.WUIWaypointFrame or not _G.WUIWaypointFrame.Beam then return end

local bridge = {contract = API.BRIDGE_CONTRACT}
local CLIPPED = {"WUIWaypointFrame", "WUIPinpointFrame"}
local clip
local held = {} -- global name -> {frame, native parent} for frames moved into clip

local function Accessible(frame)
    return frame and frame.IsForbidden and not frame:IsForbidden()
        and frame.IsProtected and not frame:IsProtected()
end

local cardState
local scaleHooks = setmetatable({}, {__mode = "k"})

local function Spanned()
    local ok, rect = pcall(API.GetGameRect)
    return ok and type(rect) == "table" and rect.isSpanned == true and rect or nil
end

local function SameInsets(a, b)
    for i = 1, 4 do
        if math.abs(a[i] - b[i]) > .01 then return false end
    end
    return true
end

-- The foreground contains the text and its backdrop. The context icon and
-- arrow are siblings and retain the vendor's moving navigation anchor.
local function UpdateCard()
    if InCombatLockdown and InCombatLockdown() then return end
    local root = _G.WUIPinpointFrame
    local card = Accessible(root) and (root:GetParent() == _G.WUIFrame or (clip and root:GetParent() == clip))
        and root.Foreground
    local rect = Spanned()
    if cardState and (cardState.frame ~= card or not rect) then
        local old = cardState.frame
        if not Accessible(old) then return end
        if not cardState.yielded and old:IsClampedToScreen()
            and SameInsets({old:GetClampRectInsets()}, cardState.applied) then
            old:SetClampRectInsets(unpack(cardState.original))
            old:SetClampedToScreen(cardState.wasClamped)
        end
        cardState = nil
    end
    if not rect or not Accessible(card) or not card.GetClampRectInsets
        or not card.SetClampRectInsets or not card.IsClampedToScreen or not card.SetClampedToScreen then return end
    if cardState and cardState.yielded then return end
    local current = {card:GetClampRectInsets()}
    if cardState and (not card:IsClampedToScreen() or not SameInsets(current, cardState.applied)) then
        cardState.yielded = true
        return
    end
    local scale = card:GetEffectiveScale()
    if not scale or scale <= 0 then return end
    local factor = UIParent:GetEffectiveScale() / scale
    cardState = cardState or {frame=card, original=current, wasClamped=card:IsClampedToScreen()}
    local native = cardState.original
    local desired = {math.min(native[1], -rect.left * factor),
        math.max(native[2], (rect.screenWidth - rect.right) * factor),
        math.max(native[3], (rect.screenHeight - rect.top) * factor),
        math.min(native[4], -rect.bottom * factor)}
    if not SameInsets(current, desired) then card:SetClampRectInsets(unpack(desired)) end
    if not card:IsClampedToScreen() then card:SetClampedToScreen(true) end
    cardState.applied = desired
    if hooksecurefunc and not scaleHooks[root] then
        scaleHooks[root] = true
        hooksecurefunc(root, "SetScale", UpdateCard)
    end
end

local function UpdateClip()
    local parent, spanned = _G.WUIFrame, Spanned()
    for name, entry in pairs(held) do
        local frame, nativeParent = entry[1], entry[2]
        if _G[name] ~= frame or nativeParent ~= parent or not spanned then
            if not Accessible(frame) or not Accessible(nativeParent) then return end
            if frame:GetParent() == clip then frame:SetParent(nativeParent) end
            held[name] = nil
        end
    end
    if not spanned or not Accessible(parent) then return end
    local mainhand = API.GetMainhandFrame()
    if not mainhand then return end
    local root = _G.WUIWaypointFrame
    if not clip or clip:GetParent() ~= parent then
        if not Accessible(root) or not root.Beam or root:GetParent() ~= parent then
            root = _G.WUIPinpointFrame
            if not Accessible(root) or not root.Foreground or root:GetParent() ~= parent then return end
        end
        clip = CreateFrame("Frame", nil, parent)
        if not clip.SetClipsChildren then return end
        clip:EnableMouse(false)
        clip:SetFrameStrata(root:GetFrameStrata())
        clip:SetFrameLevel(parent:GetFrameLevel())
        clip:SetAllPoints(mainhand)
        clip:SetClipsChildren(true)
    end
    if not clip.SetClipsChildren then return end
    for _, name in ipairs(CLIPPED) do
        local frame = _G[name]
        if not held[name] and Accessible(frame) and frame:GetParent() == parent then
            frame:SetParent(clip)
            held[name] = {frame, parent}
        end
    end
end

-- Navigator: the vendor's last CENTER offsets on WorldFrame, and whether this
-- file placed it somewhere else since.
local navigator = {hooked = setmetatable({}, {__mode = "k"})}

local function Number(frame, method)
    local ok, value = pcall(frame[method], frame)
    return ok and type(value) == "number" and value or nil
end

local function ClampNavigator()
    local frame, request = _G.WUINavigatorFrame, navigator.request
    if type(frame) ~= "table" or not request or frame ~= navigator.frame then return end
    if frame.IsForbidden and frame:IsForbidden() then return end
    if frame.IsProtected and frame:IsProtected() and InCombatLockdown and InCombatLockdown() then return end
    if frame:GetNumPoints() ~= 1 then
        navigator.request = nil
        return
    end
    local point, relativeTo, relativePoint, curX, curY = frame:GetPoint(1)
    if point ~= "CENTER" or relativeTo ~= WorldFrame
        or relativePoint ~= "CENTER" or type(curX) ~= "number" or type(curY) ~= "number" then
        navigator.request = nil
        return
    end
    local x, y = request[1], request[2]
    local rect = Spanned()
    if rect then
        local scale, ui = Number(frame, "GetEffectiveScale"), Number(UIParent, "GetEffectiveScale")
        local world = Number(WorldFrame, "GetEffectiveScale")
        local cx, cy = WorldFrame:GetCenter()
        local w, h = Number(frame, "GetWidth"), Number(frame, "GetHeight")
        local arrow = frame.Arrow
        if arrow and arrow.GetWidth and arrow.GetScale then
            local size = (Number(arrow, "GetWidth") or 0) * (Number(arrow, "GetScale") or 1)
            if w and h then w, h = math.max(w, size), math.max(h, size) end
        end
        if not scale or scale <= 0 or not ui or ui <= 0 or not world or type(cx) ~= "number"
            or type(cy) ~= "number" or not w or not h then return end
        local k = scale / ui                     -- navigator units to UIParent units
        cx, cy = cx * world / ui, cy * world / ui -- WorldFrame centre in UIParent units
        local hw, hh = w * k / 2, h * k / 2
        if rect.right - rect.left >= 2 * hw and rect.top - rect.bottom >= 2 * hh then
            local px = math.max(rect.left + hw, math.min(rect.right - hw, cx + x * k))
            local py = math.max(rect.bottom + hh, math.min(rect.top - hh, cy + y * k))
            x, y = (px - cx) / k, (py - cy) / k
        end
    end
    if math.abs(curX - x) < 0.01 and math.abs(curY - y) < 0.01 then return end
    navigator.writing = true
    API.PlaceBridgeWindow("WaypointUI", "navigator", frame, {"CENTER", WorldFrame, "CENTER", x, y})
    navigator.writing = nil
end

local function WatchNavigator()
    local frame = _G.WUINavigatorFrame
    if navigator.frame == frame then return end
    navigator.frame, navigator.request = frame, nil
    if type(frame) ~= "table" or type(frame.SetPoint) ~= "function" or not hooksecurefunc then return end
    if frame.IsForbidden and frame:IsForbidden() then return end
    local function OnPlacement(self, point, relativeTo, relativePoint, x, y)
        if self ~= navigator.frame or navigator.writing then return end
        -- Only the vendor's own placement (NavigatorMixin:UpdatePosition) is clamped.
        if point ~= "CENTER" or relativeTo ~= WorldFrame or relativePoint ~= "CENTER"
            or type(x) ~= "number" or type(y) ~= "number" or self:GetNumPoints() ~= 1 then
            navigator.request = nil
            return
        end
        navigator.request = {x, y}
        ClampNavigator()
    end
    if not navigator.hooked[frame] then
        hooksecurefunc(frame, "SetPoint", OnPlacement)
        navigator.hooked[frame] = true
    end
    if frame:GetNumPoints() == 1 then OnPlacement(frame, frame:GetPoint(1)) end
end

-- Navigation overlay: the shared default-anchor fitter (Forever and Mainline
-- manifests). Waypoint UI re-renders the overlay on every step, which can
-- reassert its offsets, so its SetPoint is post-hooked too. The overlay is a
-- secure button: the fitter leaves it alone in combat.
local OVERLAY = "WUINavigationOverlayFrame"
local Shared = type(API.GetBridgeNamespace) == "function" and API.GetBridgeNamespace("Shared") or nil
local fitter = type(Shared) == "table" and type(Shared.NewOwnedFitter) == "function"
    and Shared.NewOwnedFitter("WaypointUI", {[OVERLAY] = {"TOP", "TOP", 0, -20}}) or nil -- Navigation_Overlay.lua GetDefaultPosition
local overlayHooked

local function UpdateOverlay()
    if not fitter then return end
    local frame = _G[OVERLAY]
    if type(frame) == "table" and overlayHooked ~= frame and type(frame.SetPoint) == "function" and hooksecurefunc then
        overlayHooked = frame
        hooksecurefunc(frame, "SetPoint", function()
            if not fitter.fitting then fitter:Fit(OVERLAY) end
        end)
    end
    fitter:Refresh()
end

local function Update()
    WatchNavigator()
    UpdateOverlay()
    ClampNavigator()
    if InCombatLockdown and InCombatLockdown() then return end
    UpdateClip()
    UpdateCard()
end

function bridge:GetDebugDiagnostics()
    if _G.WUIWaypointFrame then
        local function state(name)
            local entry = held[name]
            return entry and entry[1]:GetParent() == clip and "active" or "inactive"
        end
        local overlay = fitter and (fitter:Holds(OVERLAY) and "game" or "native") or "n/a"
        return "Waypoint UI", "Pillar Mainhand clipping=" .. state("WUIWaypointFrame")
            .. " | Pinpoint clipping=" .. state("WUIPinpointFrame")
            .. " | Navigator=" .. (navigator.request and "tracked" or "idle")
            .. " | Overlay=" .. overlay
    end
end

if API.RegisterBridge("WaypointUI", bridge) then
    local function Refresh()
        API.CallBridgeFeature("WaypointUI", "layout", Update)
        return true
    end
    API.RegisterGeometryCallback(bridge, Refresh)
    local events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:SetScript("OnEvent", Refresh)
    Refresh()
end
