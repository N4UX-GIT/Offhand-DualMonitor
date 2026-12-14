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

function bridge:Refresh(reason)
    if reason == "map" then return end
    if reason ~= "tick" then metrics = API.GetOptionsMetrics() end
    if not (state.frame or (metrics and metrics.paddedDualDisplay)) or InCombatLockdown() then return end
    local provider = _G.Chattynator and _G.Chattynator.API
    local handler = provider and provider.GetHyperlinkHandler and provider.GetHyperlinkHandler()
    if not handler or handler:IsForbidden() then return end
    local _, frame = handler:GetPoint(1)
    local h = API.GetOptionsWindowHelpers()
    if not frame or not h or (frame.IsForbidden and frame:IsForbidden()) or frame:GetParent() ~= handler
        or frame:GetID() ~= 1 or not frame:IsShown() then return end
    h.FitPaddedWindow(frame, state, metrics, "Chattynator")
end

API.RegisterBridge("Chattynator", bridge)
