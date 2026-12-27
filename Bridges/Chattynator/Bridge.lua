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
    ownership = {
        { role = "hud.chat", name = "Chattynator", order = 10, detect = { present = "Chattynator" } },
        { role = "hud.layoutSignature", name = "Chattynator", order = 120, detect = { present = "Chattynator" } },
        { role = "report.chat", name = "Chattynator", order = 10, detect = { loaded = "Chattynator" } },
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

-- Chattynator 250 persists both position and size from OnSizeChanged. A
-- full-height chat at the right edge of the left display can cover both
-- corners of DPP after Restore Window. Limit the native screen clamp only.
-- Even a temporary point change can become the saved workspace position.
local function Near(a, b)
    return type(a) == "number" and type(b) == "number" and math.abs(a - b) < .01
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

-- Version 250 saves GetPoint and GetSize together, even on a UI resize.
-- Keep both values intact. Only the primary window gets a transient local
-- scale or inset. The hyperlink handler is shared by all of its windows.
local fit, manual
local function ReleaseFit(h)
    local old = fit
    local frame = old.frame
    if not h.CanLayoutAddonOptions(frame) then return end
    fit = nil
    if old.scale then
        if frame:GetScale() == old.scale then frame:SetScale(1) end
    elseif not old.external then
        local l,r,t,b = frame:GetClampRectInsets()
        -- As with KeepClamp, Restore Window can rescale a native inset
        -- without a setter call. WatchDrag records explicit provider writes.
        local resized = dragHooks[frame] and (not Near(width,old.width) or not Near(height,old.height))
        if (Near(l,old.left) or (resized and old.left < 0 and h.PublicNumber(l) and l < 0))
            and (Near(r,old.right or 0) or (resized and old.right and old.right > 0 and h.PublicNumber(r) and r > 0))
            and t == 0 and b == 0 then SetInset(frame,0,0,0) end
    end
end

local function WatchDrag(frame, h)
    if dragHooks[frame] then return end
    local function Drag()
        if fit and fit.frame == frame then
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

-- Controller centering adds padding on the far side of Mainhand. A
-- UIParent center anchor moves by half that padding. Only compensate
-- when removing the padding projects the entire chat back onto Offhand.
local function FitCenteredChat(frame, h, m, pending)
    local anchor = pending.applied[1]
    if not m.controllerAimActive or m.workspaceRegions or not Near(m.gameBottom,0) or not Near(m.gameTop,height)
        or not (Near(m.workspaceRight,m.gameLeft) or Near(m.workspaceLeft,m.gameRight))
        or (anchor ~= "BOTTOM" and anchor ~= "CENTER" and anchor ~= "TOP") then return end
    local l,r,t,b = h.FrameBounds(frame)
    if not l or l < m.gameLeft or r > m.gameRight or b < 0 or t > height then return end
    local shift = (math.min(m.workspaceLeft,m.gameLeft) + math.max(m.workspaceRight,m.gameRight) - width) / 2
    if l + shift < m.workspaceLeft or r + shift > m.workspaceRight then return end
    local left = shift > 0 and -(l+shift) or 0
    local right = shift < 0 and width-(r+shift) or 0
    WatchDrag(frame,h)
    SetInset(frame,right,0,0,left)
    pending.left,pending.right = frame:GetClampRectInsets()
    if Near(pending.left,left) and Near(pending.right,right) then fit = pending end
end

local function FitChat(frame, h, m)
    if not m then manual = nil end
    local eligible = m and frame and manual ~= frame
        and h.CanLayoutAddonOptions(frame) and frame:IsVisible()
        and frame.ScrollingMessages and frame.ButtonsBar and frame.TabsBar
        and not API.IsControllerOwned() and not API.IsNativeGamepadInterface() and not API.IsHUDEditing()
        and C_AddOns.GetAddOnMetadata("Chattynator","Version") == "250"
    if fit then
        if eligible and frame == fit.frame and not fit.external and frame:IsClampedToScreen()
            and frame:GetScale() == (fit.scale or 1) and h.OwnsOptionsPoint(frame, fit)
            and fit.aim == m.controllerAimActive and fit.padded == m.paddedDualDisplay
            and fit.width == width and fit.height == height and fit.edge == m.workspaceRight
            and fit.w == frame:GetWidth() and fit.h == frame:GetHeight() then return end
        if frame == fit.frame and eligible and (fit.external or not h.OwnsOptionsPoint(frame,fit)
            or frame:GetScale() ~= (fit.scale or 1)) then manual, eligible = frame, false end
        ReleaseFit(h)
    end
    if fit or not eligible or not hooksecurefunc or (IsMouseButtonDown and IsMouseButtonDown("LeftButton"))
        or not Near(m.workspaceTop,height) or not Near(m.workspaceBottom,0)
        or not API.HasBridgeMethods("Chattynator","fit",frame,"GetScale","SetScale","GetClampRectInsets",
            "SetClampRectInsets","IsClampedToScreen","SetClampedToScreen","StartMoving","StartSizing")
        or not frame:IsClampedToScreen() or frame:GetScale() ~= 1
        or not Near(frame:GetEffectiveScale(),UIParent:GetEffectiveScale()) then return end
    local p = h.ReadWindowPoint(frame)
    if not p or p[2] ~= UIParent or p[1] ~= p[3] then return end
    local l,r,t,b = frame:GetClampRectInsets()
    if l ~= 0 or r ~= 0 or t ~= 0 or b ~= 0 then return end
    local x,w,hgt = p[4],frame:GetWidth(),frame:GetHeight()
    if not h.PublicNumber(w) or not h.PublicNumber(hgt) or w <= 0 or hgt <= 0 then return end
    local pending = {frame=frame,applied=p,width=width,height=height,edge=m.workspaceRight,w=w,h=hgt,
        aim=m.controllerAimActive,padded=m.paddedDualDisplay}
    if m.paddedDualDisplay then return FitCenteredChat(frame,h,m,pending) end
    if p[1] ~= "TOPLEFT" or p[5] > 0 or p[5] < -height * .1 then return end
    if Near(m.workspaceLeft,0) and Near(m.workspaceRight,m.gameLeft)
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
    if not Overlaps(_G.Minimap) or C_AddOns.GetAddOnMetadata("Chattynator", "Version") ~= "250"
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
    if not (restored or correction or fit or manual or state.frame or (metrics and _G.Chattynator))
        or InCombatLockdown() or API.IsLoggingOut() then return end
    local h = API.GetOptionsWindowHelpers()
    if not h then return end
    if correction and not restored then KeepClamp(h) end
    local provider = _G.Chattynator and _G.Chattynator.API
    local handler = provider and provider.GetHyperlinkHandler and provider.GetHyperlinkHandler()
    local frame = handler and not handler:IsForbidden() and select(2,handler:GetPoint(1))
    if not frame or (frame.IsForbidden and frame:IsForbidden()) or frame:GetParent() ~= handler
        or frame:GetID() ~= 1 or not frame:IsShown() then
        if fit then ReleaseFit(h) end
        return
    end
    if correction and restored then KeepClamp(h, frame) end
    if correction then return end
    if state.frame or (metrics and metrics.paddedDualDisplay) then
        h.FitPaddedWindow(frame, state, metrics, "Chattynator")
    end
    if fit or not state.frame then FitChat(frame,h,metrics) end
    if restored and not state.frame then RestoreChat(frame, h) end
end

-- Layout and persistence run while display writes are suspended. Retry in
-- the settled generation, before the first post-resize position tick.
function bridge:DisplaySettled()
    if _G.Chattynator or fit or correction or state.frame then self:Refresh("settled") end
end

API.RegisterBridge("Chattynator", bridge)
