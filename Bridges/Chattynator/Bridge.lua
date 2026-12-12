-- Chattynator chat ownership and placement on padded Forever spans.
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
local metrics

local function Intersects(left, right, bottom, top, x1, x2, y1, y2)
    return left < x2 and right > x1 and bottom < y2 and top > y1
end

local function AnchorShift(point, low, high, full, lowName, highName)
    if point:find(lowName, 1, true) then return low end
    if point:find(highName, 1, true) then return high - full end
    return (low + high - full) / 2
end

function bridge:Refresh(reason)
    if reason == "map" then return end
    if reason ~= "tick" then metrics = API.GetOptionsMetrics() end
    if not (state.frame or (metrics and metrics.paddedDualDisplay)) or InCombatLockdown()
        or (IsMouseButtonDown and IsMouseButtonDown("LeftButton")) then return end
    local provider = _G.Chattynator and _G.Chattynator.API
    local handler = provider and provider.GetHyperlinkHandler and provider.GetHyperlinkHandler()
    if not handler or handler:IsForbidden() then return end
    local _, frame = handler:GetPoint(1)
    local h = API.GetOptionsWindowHelpers()
    if not frame or not h or not h.CanLayoutAddonOptions(frame) or frame:GetParent() ~= handler
        or frame:GetID() ~= 1 or not frame:IsShown() then return end
    local owned = state.frame == frame and h.OwnsOptionsPoint(frame, state)
    if not owned then state.original, state.applied, state.frame = nil, nil, nil end
    local m = metrics
    if not (m and m.paddedDualDisplay) then
        if owned then h.SetWindowPoint(frame, state.original); state = {} end
        return
    end
    local p = state.original or h.ReadWindowPoint(frame)
    if not p or p[2] ~= UIParent then return end
    local l, r, t, b, us, fs = h.FrameBounds(frame)
    if not l then return end
    local scale = fs / us
    if owned then
        local dx, dy = (state.applied[4] - p[4]) * scale, (state.applied[5] - p[5]) * scale
        l, r, b, t = l - dx, r - dx, b - dy, t - dy
    end
    local function Visible(dx, dy)
        return Intersects(l+dx, r+dx, b+dy, t+dy, m.workspaceLeft, m.workspaceRight, m.workspaceBottom, m.workspaceTop)
            or Intersects(l+dx, r+dx, b+dy, t+dy, m.gameLeft, m.gameRight, m.gameBottom, m.gameTop)
    end
    local dx, dy = 0, 0
    if not Visible(0, 0) then
        dx = AnchorShift(p[3], math.min(m.workspaceLeft, m.gameLeft), math.max(m.workspaceRight, m.gameRight), m.screenWidth, "LEFT", "RIGHT")
        dy = AnchorShift(p[3], math.min(m.workspaceBottom, m.gameBottom), math.max(m.workspaceTop, m.gameTop), m.screenHeight, "BOTTOM", "TOP")
        if not Visible(dx, dy) then dx, dy = 0, 0 end
    end
    if dx == 0 and dy == 0 then
        if owned then h.SetWindowPoint(frame, p); state = {} end
        return
    end
    local applied = {p[1], p[2], p[3], p[4] + dx / scale, p[5] + dy / scale}
    if owned and math.abs(applied[4]-state.applied[4]) < 0.01 and math.abs(applied[5]-state.applied[5]) < 0.01 then return end
    h.SetWindowPoint(frame, applied)
    state.frame, state.original, state.applied = frame, p, applied
end

API.RegisterBridge("Chattynator", bridge)
