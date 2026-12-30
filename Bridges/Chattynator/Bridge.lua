-- Chattynator chat ownership and placement on Forever.
-- Chattynator owns the complete chat layout, including Blizzard's shared ChatFrame1EditBox,
-- which it anchors to an unnamed Chattynator window, and the native Combat Log (ChatFrame2),
-- which it reparents into its own holder. While it is loaded or present Offhand leaves chat
-- frames, the edit box and chat persistence alone (hud.chat, order 10). It is part of the
-- saved HUD layout ownership signature (hud.layoutSignature, order 120), a chat owner in
-- the compatibility report when loaded (report.chat, order 10), and listed among the chat
-- providers of the chat diagnostics after EllesmereUIChat (segment Chattynator).
-- Registered on every client, like the checks it replaces.

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or API.BRIDGE_CONTRACT ~= 1 or type(API.RegisterAddonData) ~= "function" then return end

API.RegisterAddonData("Chattynator", {
    settings = {chattyPadFit = {store = "character"},chattyPadDeclined = {store = "character"}},
    ownership = {
        { role = "hud.chat", name = "Chattynator", order = 10, detect = { present = "Chattynator" } },
        { role = "hud.layoutSignature", name = "Chattynator", order = 120, detect = { present = "Chattynator" } },
        { role = "report.chat", name = "Chattynator", order = 10, detect = { loaded = "Chattynator" } },
        { role = "chat.workspaceZone", name = "Chattynator", order = 10, detect = { loaded = "Chattynator" } },
    },
    diagnostics = {
        { slot = "chat", order = 20, label = "Chattynator", present = "Chattynator" },
    },
})
-- The provider anchors its primary window to UIParent and attaches the public
-- hyperlink handler to that window. Controller centering can put a saved
-- screen-edge anchor entirely in hidden padding. Translate only that window,
-- retaining the provider's anchor, margins and ownership of its contents.
if not API.IsForeverClient or not API.IsForeverClient() or not API.RegisterBridge then return end
local bridge = {contract = API.BRIDGE_CONTRACT}
local state = {}
local metrics, restored, correction, yielded
local width, height
local dragHooks = setmetatable({}, {__mode = "k"})

-- Chattynator 250 and 251 persist position and size from OnSizeChanged. A
-- full-height chat at the right edge of the left display can cover both
-- corners of DPP after Restore Window. Limit the native screen clamp only.
-- Even a temporary point change can become the saved workspace position.
local function Near(a, b)
    return type(a) == "number" and type(b) == "number" and math.abs(a - b) < .01
end

local function ReviewedVersion()
    local version = C_AddOns and C_AddOns.GetAddOnMetadata
        and C_AddOns.GetAddOnMetadata("Chattynator", "Version")
    return version == "250" or version == "251"
end

local function PrimaryWindow()
    local provider = type(_G.Chattynator) == "table" and _G.Chattynator.API
    if type(provider) ~= "table" or type(provider.GetHyperlinkHandler) ~= "function" then return end
    local ok, handler = pcall(provider.GetHyperlinkHandler)
    if not ok or type(handler) ~= "table" or type(handler.IsForbidden) ~= "function"
        or handler:IsForbidden() or type(handler.GetPoint) ~= "function" then return end
    local frame = select(2,handler:GetPoint(1))
    if type(frame) == "table" and type(frame.IsForbidden) == "function" and not frame:IsForbidden()
        and type(frame.GetParent) == "function" and frame:GetParent() == handler
        and type(frame.GetID) == "function" and frame:GetID() == 1 then return frame end
end

-- A native inset leaves GetPoint and GetSize intact. On new builds also
-- prove the handler's identity and the primary window's child hierarchy.
-- This never grants permission to reanchor, scale, or serialize a window.
local function ChildOf(child, parent)
    return type(child) == "table" and type(child.IsForbidden) == "function" and not child:IsForbidden()
        and type(child.GetParent) == "function" and child:GetParent() == parent
end

local function PadWindow(frame)
    if not frame or type(hooksecurefunc) ~= "function"
        or not API.HasBridgeMethods("Chattynator","padInset",frame,"IsProtected","IsVisible",
            "GetPoint","GetNumPoints","GetWidth","GetHeight","GetEffectiveScale","GetScale",
            "GetClampRectInsets","SetClampRectInsets","IsClampedToScreen","SetClampedToScreen",
            "StartMoving","StartSizing") or not frame.ScrollingMessages or not frame.ButtonsBar
        or not frame.TabsBar then return false end
    if ReviewedVersion() then return true end
    return frame:GetParent() == _G.ChattynatorHyperlinkHandler
        and ChildOf(frame.ScrollingMessagesWrapper,frame)
        and ChildOf(frame.ScrollingMessages,frame.ScrollingMessagesWrapper)
        and ChildOf(frame.ButtonsBar,frame) and ChildOf(frame.TabsBar,frame)
end

local function SetInset(frame, right, top, bottom, left)
    frame:SetClampRectInsets(left or 0, right, top, bottom)
    -- Forever can read the new insets back while retaining the old rectangle
    -- until the next screen resize. Invalidate the native clamp immediately.
    if frame:IsClampedToScreen() and Near(select(2, frame:GetClampRectInsets()), right) then
        frame:SetClampedToScreen(false)
        frame:SetClampedToScreen(true)
    end
end

local function KeepClamp(h, frame)
    local old = correction.frame
    if not h.CanLayoutAddonOptions(old) then return end
    local left, right, top, bottom = old:GetClampRectInsets()
    local resized = not Near(width, correction.width) or not Near(height, correction.height)
    -- The native right inset can be rescaled across a window change. Separate
    -- that from a new provider write, observed by the post-hook below.
    if correction.external or not Near(left, 0) or not Near(top, correction.top) or not Near(bottom, correction.bottom)
        or not (Near(right, correction.right) or (resized and h.PublicNumber(right) and right > 0)) then
        correction, yielded = nil, old
        return
    end
    if frame == old and restored and not resized and not correction.drag and old:IsClampedToScreen()
        and h.OwnsOptionsPoint(old, correction) then return end
    correction.releasing = true
    SetInset(old, 0, top, bottom)
    correction.releasing = nil
    if not Near(select(2, old:GetClampRectInsets()), right) then
        correction = nil
        if restored and not resized then yielded = old end
    end
end

-- Both reviewed versions save GetPoint and GetSize together, even on a UI resize.
-- Keep both values intact. Only the primary window gets a transient local
-- scale or inset. The hyperlink handler is shared by all of its windows.
local fit, manual
local function ReleaseFit(h)
    local old = fit
    local frame = old.frame
    if not h.CanLayoutAddonOptions(frame) then return end
    if not old.scale and not old.external and not API.HasBridgeMethods("Chattynator","releaseInset",
        frame,"GetClampRectInsets","SetClampRectInsets","IsClampedToScreen","SetClampedToScreen") then return end
    fit = nil
    if old.scale then
        if frame:GetScale() == old.scale then frame:SetScale(1) end
    elseif not old.external then
        local l,r,t,b = frame:GetClampRectInsets()
        -- As with KeepClamp, Restore Window can rescale a native inset
        -- without a setter call. WatchDrag records explicit provider writes.
        local resized = dragHooks[frame] and (not Near(width,old.width) or not Near(height,old.height))
        -- right identifies the player's opted-in Gamepad adjustment only.
        local right = old.right or old.centerRight
        if right then
            if l == 0 and t == 0 and b == 0
                and (Near(r,right) or (resized and h.PublicNumber(r) and r > 0)) then SetInset(frame,0,0,0) end
        elseif (Near(l,old.left) or (resized and h.PublicNumber(l) and l < 0))
            and r == 0 and t == 0 and b == 0 then SetInset(frame,0,0,0) end
    end
end

local function StopPadFit()
    API.SetBridgeCharacterSetting("Chattynator","chattyPadDeclined",true)
    API.SetBridgeCharacterSetting("Chattynator","chattyPadFit",nil)
end

local function WatchDrag(frame, h)
    if dragHooks[frame] then return end
    local function Drag()
        if fit and fit.frame == frame then
            if fit.right then StopPadFit() end
            manual = frame
            API.CallBridgeFeature("Chattynator", "drag", ReleaseFit, h)
        end
        if correction and correction.frame == frame then
            correction.drag = true
            API.CallBridgeFeature("Chattynator", "drag", KeepClamp, h, nil)
        end
    end
    hooksecurefunc(frame, "StartMoving", Drag)
    hooksecurefunc(frame, "StartSizing", Drag)
    hooksecurefunc(frame, "SetClampRectInsets", function()
        if correction and correction.frame == frame and not correction.releasing then correction.external = true end
        if fit and fit.frame == frame then fit.external = true end
    end)
    dragHooks[frame] = true
end

-- A bottom-centred keyboard window can cover the native Gamepad player.
-- Only the user can opt a specific placement into this visual adjustment.
-- Reconstruct the unclamped rectangle from its point so a successful fit
-- does not look like a resolved collision on the next layout tick.
local function PadPlan(frame, h, m, request)
    if not m or (m ~= restored and not (m.paddedDualDisplay and m.controllerAimActive))
        or not API.IsNativeGamepadInterface() or API.IsControllerOwned() then return end
    local saved = API.GetBridgeCharacterSetting("Chattynator","chattyPadFit")
    if not request and type(saved) ~= "table" then return end
    local player = _G.PlayerFrame
    if not PadWindow(frame) or not player or player:IsForbidden() or not player:IsVisible()
        or not h.CanLayoutAddonOptions(frame) or not frame:IsVisible() or API.IsHUDEditing()
        or not Near(frame:GetEffectiveScale(),UIParent:GetEffectiveScale()) then return end
    local p, u = h.ReadWindowPoint(frame), h.ReadWindowPoint(player)
    if not p or p[1] ~= "BOTTOM" or p[2] ~= UIParent or p[3] ~= "BOTTOM"
        or not u or u[1] ~= "BOTTOMRIGHT" or u[2] ~= UIParent or u[3] ~= "BOTTOM" then return end
    local l,r,t,b = h.FrameBounds(player)
    local w,hgt = frame:GetWidth(),frame:GetHeight()
    if not l or not h.PublicNumber(w) or not h.PublicNumber(hgt) or w <= 0 or hgt <= 0 then return end
    local x,y = (width-w)/2+p[4],p[5]
    local limit = l-12
    if x >= r or x+w <= l or y >= t or y+hgt <= b or limit-w < m.gameLeft+12
        or x < m.gameLeft or x+w > m.gameRight or y < m.gameBottom or y+hgt > m.gameTop then return end
    local profile = _G.CHATTYNATOR_CURRENT_PROFILE
    if type(profile) ~= "string" or not profile:find("%S") then return end
    if not request and (saved.profile ~= profile or not Near(p[4],saved.x) or not Near(p[5],saved.y)
        or not Near(w,saved.w) or not Near(hgt,saved.h) or not Near(u[4],saved.playerX)
        or not Near(u[5],saved.playerY) or not Near(r-l,saved.playerW) or not Near(t-b,saved.playerH)) then return end
    return width-limit, request and {x=p[4],y=p[5],w=w,h=hgt,profile=profile,
        playerX=u[4],playerY=u[5],playerW=r-l,playerH=t-b}
end

-- Horizontal aim padding changes UIParent's center. Compensate only when
-- the unpadded anchor puts the entire window in the workspace and padding
-- moved it fully onto Mainhand. Leave provider points and Gamepad consent alone.
local function FitCenteredChat(frame, h, m, pending)
    if not m.controllerAimActive or m.workspaceRegions or not Near(m.gameBottom,0) or not Near(m.gameTop,height)
        or not (Near(m.workspaceRight,m.gameLeft) or Near(m.workspaceLeft,m.gameRight)) then return end
    local l,r,t,b = h.FrameBounds(frame)
    if not l or l < m.gameLeft or r > m.gameRight or b < 0 or t > height then return end
    local shift = (math.min(m.workspaceLeft,m.gameLeft) + math.max(m.workspaceRight,m.gameRight) - width) / 2
    if l + shift < m.workspaceLeft or r + shift > m.workspaceRight then return end
    local left = shift > 0 and -(l+shift) or 0
    local right = shift < 0 and width-(r+shift) or 0
    WatchDrag(frame,h)
    SetInset(frame,right,0,0,left)
    local a,b = frame:GetClampRectInsets()
    if Near(a,left) and Near(b,right) then
        if right > 0 then pending.centerRight = b else pending.left = a end
        fit = pending
    end
end

local function FitChat(frame, h, m, request)
    -- Restore Window retains the same native player and saved chat anchors.
    -- Use the verified single-window rectangle to recompute the inset.
    if restored and API.IsNativeGamepadInterface() then m = restored end
    if not m then manual = nil end
    local right, placement
    if request or manual ~= frame then right, placement = PadPlan(frame,h,m,request) end
    local eligible = right or (m and m ~= restored and frame and manual ~= frame
        and h.CanLayoutAddonOptions(frame) and frame:IsVisible()
        and frame.ScrollingMessages and frame.ButtonsBar and frame.TabsBar
        and not API.IsControllerOwned() and not API.IsNativeGamepadInterface() and not API.IsHUDEditing()
        and ReviewedVersion())
    if fit then
        if eligible and frame == fit.frame and not fit.external and frame:IsClampedToScreen()
            and ((not right and not fit.right) or Near(right,fit.right))
            and frame:GetScale() == (fit.scale or 1) and h.OwnsOptionsPoint(frame, fit)
            and fit.aim == m.controllerAimActive and fit.padded == m.paddedDualDisplay
            and fit.workspaceLeft == m.workspaceLeft and fit.gameLeft == m.gameLeft and fit.gameRight == m.gameRight
            and fit.width == width and fit.height == height and fit.edge == m.workspaceRight
            and fit.w == frame:GetWidth() and fit.h == frame:GetHeight() then return end
        if frame == fit.frame and (eligible or fit.right) and (fit.external or (not request and not h.OwnsOptionsPoint(frame,fit))
            or frame:GetScale() ~= (fit.scale or 1)) then manual, eligible = frame, false end
        ReleaseFit(h)
    end
    if fit or not eligible or not hooksecurefunc or (IsMouseButtonDown and IsMouseButtonDown("LeftButton"))
        or (not right and (not Near(m.workspaceTop,height) or not Near(m.workspaceBottom,0)))
        or not API.HasBridgeMethods("Chattynator","fit",frame,"GetScale","SetScale","GetClampRectInsets",
            "SetClampRectInsets","IsClampedToScreen","SetClampedToScreen","StartMoving","StartSizing")
        or not frame:IsClampedToScreen() or frame:GetScale() ~= 1
        or not Near(frame:GetEffectiveScale(),UIParent:GetEffectiveScale()) then return end
    local p = h.ReadWindowPoint(frame)
    if not p then return end
    if not right then
        if p[2] ~= UIParent or p[1] ~= p[3] then return end
        if m.paddedDualDisplay then
            if p[1] ~= "BOTTOM" and p[1] ~= "CENTER" and p[1] ~= "TOP" then return end
        elseif p[1] ~= "TOPLEFT" or p[5] > 0 or p[5] < -height * .1 then return end
    end
    local l,r,t,b = frame:GetClampRectInsets()
    if l ~= 0 or r ~= 0 or t ~= 0 or b ~= 0 then return end
    local x,w,hgt = p[4],frame:GetWidth(),frame:GetHeight()
    if not h.PublicNumber(w) or not h.PublicNumber(hgt) or w <= 0 or hgt <= 0 then return end
    local pending = {frame=frame,applied=p,width=width,height=height,edge=m.workspaceRight,w=w,h=hgt,
        aim=m.controllerAimActive,padded=m.paddedDualDisplay,workspaceLeft=m.workspaceLeft,
        gameLeft=m.gameLeft,gameRight=m.gameRight}
    if right then
        WatchDrag(frame,h)
        SetInset(frame,right,0,0)
        pending.right = select(2,frame:GetClampRectInsets())
        if not Near(pending.right,right) then return end
        fit = pending
        local left, edge = h.FrameBounds(frame)
        if not left or left < m.gameLeft or math.abs(edge-(width-right)) > 1 or not h.OwnsOptionsPoint(frame,fit)
            or (request and not API.SetBridgeCharacterSetting("Chattynator","chattyPadFit",placement)) then
            manual = frame
            ReleaseFit(h)
        else
            manual = nil
            if request then API.SetBridgeCharacterSetting("Chattynator","chattyPadDeclined",nil) end
        end
    elseif m.paddedDualDisplay then
        FitCenteredChat(frame,h,m,pending)
    elseif Near(m.workspaceLeft,0) and Near(m.workspaceRight,m.gameLeft)
        and x > 0 and x+w/2 < m.workspaceRight and x+w > m.workspaceRight and hgt-p[5] > height then
        -- A taller-than-screen window straddling the seam cannot be rescued
        -- by clamping alone. Include the saved margins in the scale limit.
        local scale = math.min((m.workspaceRight-12)/(x+w), (height-12)/(hgt-p[5]))
        if scale < .75 then return end
        WatchDrag(frame,h)
        frame:SetScale(scale)
        pending.scale = frame:GetScale()
        if Near(pending.scale,scale) then fit = pending end
    elseif Near(m.gameLeft,0) and Near(m.gameRight,m.workspaceLeft)
        and x >= m.gameRight*.65 and x < m.gameRight and w+24 < m.workspaceRight-m.workspaceLeft
        and hgt-p[5] <= height and height+p[5]-hgt/2 > m.gameTop then
        -- After swapping to right portrait, the title and most of the chat
        -- can be in the physical void above the shorter game display.
        WatchDrag(frame,h)
        local left = -m.workspaceLeft-12
        SetInset(frame,0,0,0,left)
        pending.left = frame:GetClampRectInsets()
        if Near(pending.left,left) then fit = pending end
    end
end

local function RestoreChat(frame, h)
    if yielded == frame or not h.CanLayoutAddonOptions(frame) or not frame:IsVisible()
        or (IsMouseButtonDown and IsMouseButtonDown("LeftButton"))
        or not frame.ScrollingMessages or not frame.ButtonsBar
        or not frame.TabsBar or not (_G.DefaultUIPlusPlus or _G.EllesmereUI) then return end
    local p = h.ReadWindowPoint(frame)
    if not p or p[1] ~= "TOPLEFT" or p[2] ~= UIParent or p[3] ~= "TOPLEFT" then return end
    local l, r, t, b, us, fs = h.FrameBounds(frame)
    local w, height = restored.screenWidth, restored.screenHeight
    if not l or l < w * .65 or r > w + 1 or r <= l or r - l > w * .25
        or b > height * .1 or t < height * .9 then return end
    local button = _G.DefaultUIPlusPlusBarBagsButton1
    local bags = button and not button:IsForbidden() and button:GetParent()
    local function Overlaps(f)
        if not f or f:IsForbidden() or not f:IsVisible() then return false end
        local left, right, top, bottom = h.FrameBounds(f)
        return left and l < right and r > left and b < top and t > bottom
    end
    if not Overlaps(_G.Minimap) or not ReviewedVersion()
        or API.IsControllerOwned() or API.IsNativeGamepadInterface() or API.IsHUDEditing() then return end
    local margin = 12
    local limit = r - l + 2 * margin
    local function Clear(f)
        if not f then return true end
        if f:IsForbidden() then return false end
        if not f:IsVisible() then return true end
        local left = h.FrameBounds(f)
        return left and left >= limit
    end
    if _G.DefaultUIPlusPlus then
        local provider = API.GetBridgeNamespace("DefaultUIPlusPlus").Transfer
        local version = (C_AddOns.GetAddOnMetadata("DefaultUIPlusPlus", "Version") or ""):gsub("^v", "")
        if not provider or not provider:IsAvailable() or (version ~= "0.8.5" and version ~= "0.8.7")
            or not _G.DefaultUIPlusPlusUnitPlayer or not Overlaps(bags) then return end
        for _, name in ipairs({"UnitPlayer", "UnitTarget", "UnitFocus", "UnitPet", "GroupParty", "GroupRaid1"}) do
            if not Clear(_G["DefaultUIPlusPlus" .. name]) then return end
        end
        for _, id in ipairs({"Main", "Bottomleft", "Bottomright", "Right1", "Right2", "Bar6", "Bar7", "Bar8", "Stance", "Pet", "Micro"}) do
            local first = _G["DefaultUIPlusPlusBar" .. id .. "Button1"]
            if first and (first:IsForbidden() or not Clear(first:GetParent())) then return end
        end
    else
        local provider = API.GetBridgeNamespace("EllesmereUI")
        if not provider or not provider.RestoredChatObstacles then return end
        local tracker, slots, player = provider.RestoredChatObstacles()
        if not player or not Overlaps(slots) or not Overlaps(tracker) or not Clear(player)
            or not Clear(_G.MainActionBar) or not Clear(_G.CompactRaidFrameContainer) then return end
    end
    if not API.HasBridgeMethods("Chattynator", "clamp", frame, "GetClampRectInsets", "SetClampRectInsets",
        "IsClampedToScreen", "SetClampedToScreen", "StartMoving", "StartSizing")
        or not frame:IsClampedToScreen() or not hooksecurefunc then return end
    local left, right, top, bottom = frame:GetClampRectInsets()
    if left ~= 0 or right ~= 0 or not h.PublicNumber(top) or not h.PublicNumber(bottom) then return end
    WatchDrag(frame,h)
    local inset = (w - (r - l) - margin) * us / fs
    SetInset(frame, inset, top, bottom)
    local a, applied, c, d = frame:GetClampRectInsets()
    if Near(a, 0) and Near(applied, inset) and Near(c, top) and Near(d, bottom) then
        correction = {frame = frame, applied = p, right = applied, top = top, bottom = bottom, width = w, height = height}
        KeepClamp(h, frame)
    end
end

-- The reviewed SavePosition reads the relative frame's name, and writes
-- "UIParent" for an unnamed frame. Move an anonymous copy of that reference
-- rectangle, retaining the vendor's original point, offsets and window size.
local ZoneChat = {}
local zoneAnchor, zone, entryWindow
local function SetZoneOffset(x, y)
    zoneAnchor:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",x,y)
    zoneAnchor:SetPoint("TOPRIGHT",UIParent,"TOPRIGHT",x,y)
end

function ZoneChat:GetWindow()
    if not ReviewedVersion() or InCombatLockdown() or API.IsLoggingOut() or API.IsInputReserved()
        or (API.IsGeometryTransitionActive() and not entryWindow) or API.IsControllerOwned() or API.IsNativeGamepadInterface()
        or API.IsHUDEditing() or (IsMouseButtonDown and IsMouseButtonDown("LeftButton")) then return end
    local h, frame = API.GetOptionsWindowHelpers(), PrimaryWindow()
    if not h or not frame or (entryWindow and frame ~= entryWindow)
        or not h.CanLayoutAddonOptions(frame) or not frame.ScrollingMessages
        or not frame.ButtonsBar or not frame.TabsBar or type(frame.SavePosition) ~= "function"
        or type(frame.SaveSize) ~= "function" then return end
    local point = h.ReadWindowPoint(frame)
    if point and (point[2] == UIParent or (zone and zone.frame == frame and h.OwnsOptionsPoint(frame,zone))) then
        return frame
    end
end

local function ExistingFitScale(frame, h)
    return fit and fit.frame == frame and fit.scale and not fit.external
        and Near(frame:GetScale(),fit.scale) and h.OwnsOptionsPoint(frame,fit)
end

function ZoneChat:FitScale(frame, widthRatio, heightRatio, currentRatio)
    local h = API.GetOptionsWindowHelpers()
    local current = frame:GetScale()
    if not h.PublicNumber(current) or current <= 0 or currentRatio <= 0 then return end
    local preferred = (zone and zone.frame == frame and h.OwnsOptionsPoint(frame,zone) and zone.originalScale)
        or (ExistingFitScale(frame,h) and 1) or current
    local scale = math.min(preferred, widthRatio * current / currentRatio, heightRatio * current / currentRatio)
    if scale >= preferred * .75 then return scale end
end

function ZoneChat:Matches(frame, left, top, scale)
    local h = API.GetOptionsWindowHelpers()
    if not h or not zone or zone.frame ~= frame or not h.OwnsOptionsPoint(frame,zone) then return false end
    local x, _, y = h.FrameBounds(frame)
    return x and math.abs(x-left) < .1 and math.abs(y-top) < .1
        and Near(frame:GetScale(),scale)
end

function ZoneChat:Release()
    if not zone then return true end
    local h, old = API.GetOptionsWindowHelpers(), zone
    if not h or not h.CanLayoutAddonOptions(old.frame) then return false end
    if h.OwnsOptionsPoint(old.frame,old) then
        if not API.UpdateBridgePoint("Chattynator","workspaceZone",old.frame,old.original) then return false end
        if Near(old.frame:GetScale(),old.scale) and not Near(old.scale,old.originalScale) then
            old.frame:SetScale(old.originalScale)
        end
    end
    zone = nil
    return true
end

function ZoneChat:Place(frame, left, top, scale)
    if frame ~= self:GetWindow() or not frame:IsShown() then return false end
    if self:Matches(frame,left,top,scale) then return true end
    local h = API.GetOptionsWindowHelpers()
    local takeFit = ExistingFitScale(frame,h)
    if correction or (fit and not takeFit) or state.frame then return false end
    if zone and zone.frame ~= frame and not self:Release() then return false end
    local old = zone and h.OwnsOptionsPoint(frame,zone) and zone or nil
    local original = old and old.original or h.ReadWindowPoint(frame)
    if not original or original[2] ~= UIParent then return false end
    local previousScale = frame:GetScale()
    if not Near(previousScale,scale) then frame:SetScale(scale) end
    local x, _, y = h.FrameBounds(frame)
    if not x then frame:SetScale(previousScale); return false end
    if not zoneAnchor then zoneAnchor = CreateFrame("Frame",nil,UIParent) end
    local dx, dy = left - x + (old and old.x or 0), top - y + (old and old.y or 0)
    local applied = {original[1],zoneAnchor,original[3],original[4],original[5]}
    SetZoneOffset(dx,dy)
    if not old and not API.UpdateBridgePoint("Chattynator","workspaceZone",frame,applied) then
        frame:SetScale(previousScale)
        return false
    end
    zone = {frame=frame,original=original,applied=applied,x=dx,y=dy,scale=scale,
        originalScale=old and old.originalScale or (takeFit and 1) or previousScale}
    if self:Matches(frame,left,top,scale) then
        if takeFit then fit = nil end
        return true
    end
    if old then
        SetZoneOffset(old.x,old.y)
        zone = old
    else
        self:Release()
    end
    if not Near(frame:GetScale(),previousScale) then frame:SetScale(previousScale) end
    return false
end

API.GetBridgeNamespace("Chattynator").WorkspaceZone = ZoneChat

-- At world entry the display debounce can still be pending after a reload.
-- Replay only the existing assignment for this exact window before the
-- loading screen clears. Later resizes and profile changes still debounce.
function bridge:BeginSession()
    if fit or correction or zone or state.frame or not _G.Chattynator or not API.IsEnabled()
        or InCombatLockdown() or API.IsLoggingOut() or entryWindow
        or API.IsControllerOwned() or API.IsInputReserved() or not GetPhysicalScreenSize then return end
    local pad, zones = API.IsNativeGamepadInterface(), Offhand.WorkspaceZones
    if pad then
        if not API.GetBridgeCharacterSetting("Chattynator","chattyPadFit") then return end
    elseif Offhand._hasEnteredWorld or not zones or not ReviewedVersion()
        or not zones:HasPanel("PrimaryChatWindow") then return end
    local m, h, frame = API.GetViewportMetrics(), API.GetOptionsWindowHelpers(), PrimaryWindow()
    local pw, ph = GetPhysicalScreenSize()
    if not m or not h or not frame or type(frame.IsShown) ~= "function" or not frame:IsShown() or not Near(m.physicalWidth,pw)
        or not Near(m.physicalHeight,ph) or not Near(UIParent:GetWidth(),m.screenWidth)
        or not Near(UIParent:GetHeight(),m.screenHeight) then return end
    if not pad then
        if not m.isSpanned or not m.companionTopology or m.topologyStatus ~= "READY"
            or manual == frame or API.IsHUDEditing() then return end
        entryWindow = frame
        local ok, err = pcall(zones.Restore,zones,frame,"PrimaryChatWindow",m)
        entryWindow = nil
        if not ok then error(err,0) end
        return
    end
    local aligned = m.isSpanned and m.topologyStatus == "READY" and m.paddedDualDisplay and m.controllerAimActive
    local single = not m.isSpanned and (m.topologyStatus == "RESTORED" or m.topologyStatus == "MISMATCH")
        and m.screenWidth < 2.5*m.screenHeight
    if not aligned and not single then return end
    width,height = m.screenWidth,m.screenHeight
    metrics,restored = aligned and m or nil,single and m or nil
    FitChat(frame,h,metrics)
end

local offerKey = "OFFHAND_PAD_CHAT_FIT"
local candidate, shown
local function SameOffer(a,b)
    return a and b and a.frame == b.frame and a.profile == b.profile and Near(a.x,b.x) and Near(a.y,b.y)
        and Near(a.w,b.w) and Near(a.h,b.h) and Near(a.playerX,b.playerX) and Near(a.playerY,b.playerY)
        and Near(a.playerW,b.playerW) and Near(a.playerH,b.playerH) and Near(a.limit,b.limit)
end

local function OfferPlacement(frame,h)
    if not frame or not h or fit or zone or correction or state.frame or manual == frame
        or not API.IsEnabled() or API.IsLoggingOut() or InCombatLockdown() or API.IsGeometryTransitionActive()
        or API.IsInputReserved() or API.GetBridgeCharacterSetting("Chattynator","chattyPadFit")
        or API.GetBridgeCharacterSetting("Chattynator","chattyPadDeclined")
        or (IsMouseButtonDown and IsMouseButtonDown("LeftButton"))
        or (SettingsPanel and SettingsPanel:IsShown()) or (GameMenuFrame and GameMenuFrame:IsShown())
        or (Offhand.Onboarding and Offhand.Onboarding.IsOpen and Offhand.Onboarding:IsOpen())
        or (Offhand.Wizard and Offhand.Wizard.IsOpen and Offhand.Wizard:IsOpen()) then return end
    local limit, placement = PadPlan(frame,h,metrics or restored,true)
    if not limit or not hooksecurefunc or not frame:IsClampedToScreen() or frame:GetScale() ~= 1 then return end
    local l,r,t,b = frame:GetClampRectInsets()
    if l ~= 0 or r ~= 0 or t ~= 0 or b ~= 0 then return end
    placement.frame,placement.limit = frame,limit
    return placement
end

local function CheckOffer(frame,h)
    if not StaticPopupDialogs or not API.ShowPopup or not GetTime then return end
    if shown and not candidate then return end
    local current = OfferPlacement(frame,h)
    local popup = Offhand._gamepadSafePopup
    if shown then
        if not SameOffer(candidate,current) then
            candidate = nil
            if popup and popup.popupKey == offerKey then popup:Hide() end
        end
        return
    end
    if not current or (popup and popup.popupKey) then candidate = nil; return end
    if not SameOffer(candidate,current) then
        candidate = current
        candidate.ready = GetTime()+2
        return
    end
    if GetTime() < candidate.ready then return end
    local offered = candidate
    StaticPopupDialogs[offerKey] = {
        offhandSetupPopup = true,
        text = API.GetText("GAMEPAD_CHAT_FIT_PROMPT"),
        button1 = API.GetText("GAMEPAD_CHAT_FIT_ACCEPT"),
        button2 = API.GetText("GAMEPAD_CHAT_FIT_KEEP"),
        OnAccept = function()
            -- The shared card hides before click dispatch. Recheck both
            -- frames in case the player changed profiles or moved either.
            if SameOffer(offered,OfferPlacement(PrimaryWindow(),h)) then
                API.RefreshBridge("Chattynator","padChatFit")
            end
        end,
        OnCancel = function()
            if not API.GetBridgeCharacterSetting("Chattynator","chattyPadFit") then StopPadFit() end
        end,
        OnHide = function() candidate = nil end,
    }
    shown = API.ShowPopup(offerKey,nil,nil,nil,metrics or restored) and true or false
end

function bridge:Refresh(reason)
    if reason == "map" then return end
    if API.IsGeometryTransitionActive() then width = nil; return end
    if reason ~= "tick" or not width or ((_G.Chattynator or correction)
        and (not Near(width, UIParent:GetWidth()) or not Near(height, UIParent:GetHeight()))) then
        width, height = UIParent:GetWidth(), UIParent:GetHeight()
        metrics = API.GetOptionsMetrics()
        local m = not metrics and API.IsEnabled() and API.GetViewportMetrics()
        restored = m and not m.isSpanned and (m.topologyStatus == "RESTORED" or m.topologyStatus == "MISMATCH")
            and Near(m.screenWidth, width) and Near(m.screenHeight, height) and width < 2.5 * height and m
        if metrics then yielded = nil end
    end
    if not (restored or correction or fit or manual or state.frame or zone or (metrics and _G.Chattynator))
        or InCombatLockdown() or API.IsLoggingOut() then return end
    local h = API.GetOptionsWindowHelpers()
    if not h then return end
    if correction and not restored then KeepClamp(h) end
    local frame = PrimaryWindow()
    if frame and type(frame.IsShown) ~= "function" then frame = nil end
    local zones = Offhand.WorkspaceZones
    if (candidate or ((metrics or restored) and frame and API.IsNativeGamepadInterface()))
        and reason ~= "padChatFit" then CheckOffer(frame,h) end
    if zones and API.IsEnabled() and zones:HasPanel("PrimaryChatWindow") then
        -- HasPanel reports the saved assignment even when ZoneChat:GetWindow
        -- is unavailable in the native Gamepad interface.
        -- Keep the keyboard assignment and use only the opted-in clamp here.
        if metrics and metrics.paddedDualDisplay and metrics.controllerAimActive
            and API.IsNativeGamepadInterface() and not API.IsControllerOwned()
            and (reason == "padChatFit" or API.GetBridgeCharacterSetting("Chattynator","chattyPadFit"))
            and frame and frame:IsShown() and not state.frame and not correction then
            if ZoneChat:Release() then FitChat(frame,h,metrics,reason == "padChatFit") end
            return
        end
        if fit and not ExistingFitScale(frame,h) then ReleaseFit(h) end
        if correction then KeepClamp(h) end
        if state.frame then h.FitPaddedWindow(frame,state,nil,"Chattynator") end
        if frame and frame:IsShown() then
            local _, reason = zones:Restore(frame,"PrimaryChatWindow")
            if reason == "WORKSPACE_ZONES_TOO_SMALL" then ZoneChat:Release() end
        end
        return
    end
    if not ZoneChat:Release() then return end
    if not frame or not frame:IsShown() then
        if fit then ReleaseFit(h) end
        return
    end
    if correction and restored then KeepClamp(h, frame) end
    if correction then return end
    if state.frame or (metrics and metrics.paddedDualDisplay) then
        local padded = ReviewedVersion() and metrics or nil
        if state.frame or padded then h.FitPaddedWindow(frame, state, padded, "Chattynator") end
    end
    if fit or not state.frame then FitChat(frame,h,metrics,reason == "padChatFit") end
    if restored and not state.frame and not fit then RestoreChat(frame, h) end
end

-- Layout and persistence run while display writes are suspended. Retry in
-- the settled generation, before the first post-resize position tick.
function bridge:DisplaySettled()
    if _G.Chattynator or fit or correction or state.frame or zone then self:Refresh("settled") end
end

-- Persist only the primary window with the provider's own SavePosition.
-- Release zone anchors before inspecting the underlying user position.
local function SaveUnzonedPosition(disabling)
    if fit or state.frame or correction then return end
    local frame = PrimaryWindow()
    if not frame or frame == UIParent or frame:IsForbidden() or frame:IsProtected()
        or not frame.SavePosition or not frame.TabsBar or not frame.ScrollingMessagesWrapper
        or frame:GetID() ~= 1 or frame:GetNumPoints() ~= 1 then return end
    local point, relative, to, x, y = frame:GetPoint(1)
    if relative ~= UIParent or point ~= to then return end
    local saved = OffhandCharDB.chattySpanPosition
    local nextPoint, dx, dy, backup
    if disabling then
        -- Only recover bottom-centred windows crossing the action bar area.
        if point ~= "BOTTOM" or y >= 130 or math.abs(x) >= frame:GetWidth()/2 + 400 then return end
        nextPoint, dx, dy = "BOTTOMLEFT", 8, 40
        if frame:GetWidth()+dx > UIParent:GetWidth()/2-400 then dy = 140 end
        backup = {x=x, y=y, windowY=dy, width=frame:GetWidth(), height=frame:GetHeight()}
    else
        -- A manual move or resize while disabled supersedes the old anchor.
        if point ~= "BOTTOMLEFT" or math.abs(x-8) > 0.5 or math.abs(y-saved.windowY) > 0.5
            or math.abs(frame:GetWidth()-saved.width) > 1 or math.abs(frame:GetHeight()-saved.height) > 1 then
            OffhandCharDB.chattySpanPosition = nil
            return
        end
        nextPoint, dx, dy = "BOTTOM", saved.x, saved.y
    end
    local target = {nextPoint, UIParent, nextPoint, dx, dy}
    if not API.PlaceBridgeWindow("Chattynator", "disableRecovery", frame, target) then return end
    if pcall(frame.SavePosition, frame) then
        OffhandCharDB.chattySpanPosition = backup
    else
        API.PlaceBridgeWindow("Chattynator", "disableRecovery", frame, {point, relative, to, x, y})
    end
end

function bridge:SavePrimaryChatPosition(disabling)
    if not ReviewedVersion() or API.IsLoggingOut() or InCombatLockdown() then return end
    if not disabling and not (OffhandCharDB and OffhandCharDB.chattySpanPosition) then return end
    -- The workspace can claim chat before the HUD confirmation. Save against
    -- UIParent, then let the panel wrap the restored point, even on rollback.
    local frame = zone and zone.frame
    if frame and not disabling then
        local h = API.GetOptionsWindowHelpers()
        if not h or frame ~= PrimaryWindow() or not h.OwnsOptionsPoint(frame, zone) then return end
    end
    if not ZoneChat:Release() then return end
    SaveUnzonedPosition(disabling)
    local zones = Offhand.WorkspaceZones
    if frame and not disabling and zones and zones:HasPanel("PrimaryChatWindow") then
        zones:Restore(frame, "PrimaryChatWindow")
    end
end

local function PadCommand(msg)
    local cmd = (msg or ""):lower():match("^%s*(.-)%s*$")
    if cmd ~= "fit" and cmd ~= "off" then
        API.Print("Use /ohpadchat fit to clear the Gamepad player frame, or /ohpadchat off to undo.")
    elseif InCombatLockdown() or API.IsGeometryTransitionActive() or API.IsLoggingOut() then
        API.Print("Try again out of combat once the display has settled.")
    elseif cmd == "off" then
        StopPadFit()
        if fit and fit.right then ReleaseFit(API.GetOptionsWindowHelpers()) end
        API.Print("Gamepad chat adjustment disabled.")
    else
        API.RefreshBridge("Chattynator","padChatFit")
        API.Print(fit and fit.right and "Gamepad chat adjusted for this placement. Use /ohpadchat off to undo."
            or "No eligible overlap found. Check Gamepad mode, the active display layout and the available space on Mainhand.")
    end
end
if SlashCmdList then
    SLASH_OFFHANDPADCHAT1 = "/ohpadchat"
    SlashCmdList.OFFHANDPADCHAT = function(msg) API.CallBridgeFeature("Chattynator","padChat",PadCommand,msg) end
end

function bridge:CollectSupport(probe)
    probe:Frame("chat",PrimaryWindow())
end
API.RegisterBridge("Chattynator", bridge)
