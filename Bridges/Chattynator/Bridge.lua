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

local function SetInset(frame, right, top, bottom)
    frame:SetClampRectInsets(0, right, top, bottom)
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

local function RestoreChat(frame, h)
    if yielded == frame or not h.CanLayoutAddonOptions(frame) or not frame:IsVisible()
        or (IsMouseButtonDown and IsMouseButtonDown("LeftButton"))
        or not frame.ScrollingMessages or not frame.ButtonsBar
        or not frame.TabsBar or not _G.DefaultUIPlusPlus then return end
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
    if not Overlaps(_G.Minimap) or not Overlaps(bags) then return end
    local provider = API.GetBridgeNamespace("DefaultUIPlusPlus").Transfer
    local version = (C_AddOns.GetAddOnMetadata("DefaultUIPlusPlus", "Version") or ""):gsub("^v", "")
    if not provider or not provider:IsAvailable() or C_AddOns.GetAddOnMetadata("Chattynator", "Version") ~= "250"
        or (version ~= "0.8.5" and version ~= "0.8.7")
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
    if not _G.DefaultUIPlusPlusUnitPlayer then return end
    for _, name in ipairs({"UnitPlayer", "UnitTarget", "UnitFocus", "UnitPet", "GroupParty", "GroupRaid1"}) do
        if not Clear(_G["DefaultUIPlusPlus" .. name]) then return end
    end
    for _, id in ipairs({"Main", "Bottomleft", "Bottomright", "Right1", "Right2", "Bar6", "Bar7", "Bar8", "Stance", "Pet", "Micro"}) do
        local first = _G["DefaultUIPlusPlusBar" .. id .. "Button1"]
        if first and (first:IsForbidden() or not Clear(first:GetParent())) then return end
    end
    if not API.HasBridgeMethods("Chattynator", "clamp", frame, "GetClampRectInsets", "SetClampRectInsets",
        "IsClampedToScreen", "SetClampedToScreen", "StartMoving", "StartSizing")
        or not frame:IsClampedToScreen() or not hooksecurefunc then return end
    local left, right, top, bottom = frame:GetClampRectInsets()
    if left ~= 0 or right ~= 0 or not h.PublicNumber(top) or not h.PublicNumber(bottom) then return end
    if not dragHooks[frame] then
        -- Release immediately so the native clamp cannot trap a manual drag.
        local function Drag()
            if correction and correction.frame == frame then
                correction.drag = true
                API.CallBridgeFeature("Chattynator", "drag", KeepClamp, h, nil)
            end
        end
        hooksecurefunc(frame, "StartMoving", Drag)
        hooksecurefunc(frame, "StartSizing", Drag)
        hooksecurefunc(frame, "SetClampRectInsets", function()
            if correction and correction.frame == frame and not correction.releasing then correction.external = true end
        end)
        dragHooks[frame] = true
    end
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
    if not (restored or correction or state.frame or (metrics and metrics.paddedDualDisplay))
        or InCombatLockdown() or API.IsLoggingOut() then return end
    local h = API.GetOptionsWindowHelpers()
    if not h then return end
    if correction and not restored then KeepClamp(h) end
    local provider = _G.Chattynator and _G.Chattynator.API
    local handler = provider and provider.GetHyperlinkHandler and provider.GetHyperlinkHandler()
    if not handler or handler:IsForbidden() then return end
    local _, frame = handler:GetPoint(1)
    if not frame or (frame.IsForbidden and frame:IsForbidden()) or frame:GetParent() ~= handler
        or frame:GetID() ~= 1 or not frame:IsShown() then return end
    if correction and restored then KeepClamp(h, frame) end
    if correction then return end
    if state.frame or (metrics and metrics.paddedDualDisplay) then
        h.FitPaddedWindow(frame, state, metrics, "Chattynator")
    end
    if restored and not state.frame then RestoreChat(frame, h) end
end

API.RegisterBridge("Chattynator", bridge)
