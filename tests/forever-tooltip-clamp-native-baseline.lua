-- Forever report (14 Nov 2026): after hovering bag gear on the Offhand workspace
-- (with a comparison card), world tooltips owned by UIParent kept the
-- workspace's right/top clamp and were squeezed into the workspace corner.
-- Captured: bag -12/2538.4/153.6/-12.6, then world -652/2538.4/153.6/-12.
-- Each clamp must be built from the tooltip's own native insets, never from
-- insets left on the frame by an earlier clamp or by the comparison layout.
local combat = false
InCombatLockdown = function() return combat end
UIParent = { GetEffectiveScale = function() return 0.6 end,
    GetWidth = function() return 2916 end, GetHeight = function() return 1280 end }
local metrics = { isSpanned = true, hudScale = 1,
    gameLeft = 640, gameRight = 2916, gameBottom = 0, gameTop = 1280,
    workspaceLeft = 0, workspaceRight = 640, workspaceBottom = 0.6, workspaceTop = 1138.4 }
local addon = { isForever = true, modules = {}, db = { enabled = true, seamRedirect = true },
    Viewport = { GetMetrics = function() return metrics end } }
assert(loadfile("Core/PopupBounds.lua"))("Offhand", addon)

local function rect(l, r, t, b)
    return { GetLeft = function() return l end, GetRight = function() return r end,
        GetTop = function() return t end, GetBottom = function() return b end,
        GetEffectiveScale = function() return 0.6 end, IsObjectType = function() return false end,
        IsShown = function() return true end, ClearAllPoints = function() end, SetPoint = function() end }
end
local bagItem = rect(100, 130, 400, 370)
local tooltip = rect(0, 0, 0, 0)
local pos = { 2600, 2814, 300, 265 }
tooltip.GetLeft = function() return pos[1] end
tooltip.GetRight = function() return pos[2] end
tooltip.GetTop = function() return pos[3] end
tooltip.GetBottom = function() return pos[4] end
local insets, clamped, owner, shown = { 0, 0, 25, 0 }, false, nil, false
tooltip.IsShown = function() return shown end
tooltip.GetOwner = function() return owner end
tooltip.GetClampRectInsets = function() return unpack(insets) end
tooltip.SetClampRectInsets = function(_, ...) assert(not combat); insets = { ... } end
tooltip.IsClampedToScreen = function() return clamped end
tooltip.SetClampedToScreen = function(_, value) clamped = value end
tooltip.GetScale = function() return 1 end
tooltip.SetScale = function() end
GameTooltip = tooltip
addon.PopupBounds:ObserveTooltip(tooltip) -- records the native baseline {0,0,25,0}

local function Clamp(newOwner, left)
    owner, shown, pos = newOwner, true, { left, left + 214, 300, 265 }
    assert(addon.PopupBounds:UpdateClassicTooltipClamp(tooltip), "clamp was not applied")
    return insets
end
local function Near(a, b) return math.abs(a - b) < 0.05 end

local world = Clamp(UIParent, 2600)
assert(Near(world[1], -652) and Near(world[2], 12) and Near(world[3], 25) and Near(world[4], -12),
    "fresh world tooltip must use the Mainhand clamp")

local bag = Clamp(bagItem, 140)
assert(Near(bag[1], -12) and Near(bag[3], 153.6), "bag tooltip must use the workspace clamp")

-- The comparison layout (or any refresh) changes the insets outside our
-- state, and the hide that should restore them never matches. Simulate the
-- leftover the capture showed on the hidden tooltip.
insets = { -12, 2538.4, 153.6, -0.0 }
shown = false

world = Clamp(UIParent, 2600)
assert(Near(world[1], -652), "world tooltip left limit must be Mainhand")
assert(Near(world[2], 12), "a workspace right limit leaked into a world tooltip: " .. world[2])
assert(Near(world[3], 25), "a workspace top limit leaked into a world tooltip: " .. world[3])
assert(Near(world[4], -12), "world tooltip bottom limit must be Mainhand")
print("forever-tooltip-clamp-native-baseline: ok")

-- A 4472x1368 window spans a shorter left monitor. The Windows title bar is
-- outside the client; this example has 1052 drawable pixels above a 316px void.
-- Obtain real geometry from the same two sources users can remember, then run
-- the normal GameTooltip owner/show hooks for a quest row near the lower edge.
local pw, ph, uiScale = 4472, 1368, 0.64
local function pxPerUI() return ph * uiScale / 768 end
UIParent.GetEffectiveScale = function() return uiScale end
UIParent.GetWidth = function() return pw / pxPerUI() end
UIParent.GetHeight = function() return ph / pxPerUI() end
GetPhysicalScreenSize = function() return pw, ph end
OffhandDB = {}
addon.db = {enabled=true, seamRedirect=true, layoutPreset="LANDSCAPE_DUAL",
    primaryPosition="RIGHT", deckWidthRatio=1920/4472, aspectRatioMode="FILL", gameHeightRatio=1}
assert(loadfile("Core/ManualCanvas.lua"))("Offhand", addon)
assert(loadfile("Core/Viewport.lua"))("Offhand", addon)
OffhandCompanionTopology = {schema=1, mode="DUAL_DISPLAY", physicalWidth=pw, physicalHeight=ph,
    game={x=1920, y=0, width=2552, height=1368}, workspace={x=0, y=316, width=1920, height=1052}}
local measured = addon.Viewport:GetManualPreviewMetrics()
assert(measured.companionTopology and measured.workspacePixelBottom == 316)
assert(addon.ManualCanvas:RememberFromMetrics(measured, "Top-aligned monitors", "MANUAL"))
OffhandCompanionTopology = nil

local hooks = {}
local tip = rect(100, 330, 300, 60)
local tipScale = 0.82
local anchorRow, anchorY
tip.SetPoint = function(_, point, relative, relativePoint, _, y)
    assert(point:find("TOP") and relativePoint:find("TOP"), "quest tooltip lost its top-aligned anchor")
    anchorRow, anchorY = relative, y
end
tip.GetTop = function() return anchorRow:GetTop() * anchorRow:GetEffectiveScale() / tipScale + anchorY end
tip.GetBottom = function() return tip:GetTop() - 240 end
local currentInsets, isClamped, isShown, row = {0, 0, 25, 0}, false, false, nil
tip.GetEffectiveScale = function() return tipScale end
tip.GetClampRectInsets = function() return unpack(currentInsets) end
tip.SetClampRectInsets = function(_, ...) currentInsets = {...} end
tip.IsClampedToScreen = function() return isClamped end
tip.SetClampedToScreen = function(_, value) isClamped = value end
tip.GetOwner = function() return row end
tip.SetOwner = function(_, value) row = value end
tip.HookScript = function(_, event, handler) hooks[event] = handler end
tip.IsShown = function() return isShown end
hooksecurefunc = function(target, key, hook)
    local original = target[key]
    target[key] = function(...) original(...); hook(...) end
end
GameTooltip = tip
addon.PopupBounds:ObserveTooltip(tip)

local function hoverQuest(bottom, top)
    -- QuestMapLogTitleButton_OnEnter uses ANCHOR_PRESERVE and aligns the
    -- tooltip's top with the row. A 240-unit quest extends into the void.
    local rowTop = (bottom + 24) / pxPerUI()
    local button = rect(200, 350, rowTop, rowTop - 12)
    button.GetEffectiveScale = function() return uiScale end
    tip:ClearAllPoints()
    tip:SetPoint("TOPLEFT", button, "TOPRIGHT", 34, 0)
    tip:SetOwner(button, "ANCHOR_PRESERVE")
    isShown = true
    hooks.OnShow(tip)
    assert(isClamped, "a quest title in the workspace must receive a native clamp")
    local pxPerTip = ph * tipScale / 768
    local preferredBottom = tip:GetBottom() * pxPerTip
    -- Native bottom insets are in tooltip units and negative values raise the
    -- visible floor. Model projection from the row's top-left screen point.
    local nativeFloor = -currentInsets[4] * pxPerTip
    local nativeCeiling = ph - currentInsets[3] * pxPerTip
    local visibleBottom = math.max(nativeFloor, math.min(preferredBottom, nativeCeiling - 240 * pxPerTip))
    assert(preferredBottom < bottom and Near(visibleBottom, bottom + 12 * pxPerUI()),
        string.format("quest tooltip bottom %.2f px, expected %.2f px (client coordinates)",
            visibleBottom, bottom + 12 * pxPerUI()))
    assert(visibleBottom + 240 * pxPerTip <= top, "quest tooltip top left the workspace")
    isShown = false
    hooks.OnHide(tip)
    assert(not isClamped and currentInsets[4] == 0, "native bottom clamp leaked after quest mouseout")
end

local function rejectStale(snapshot, changed)
    assert(not addon.ManualCanvas:SetWorkspaceVerticalBounds(snapshot, 0, snapshot.screenHeight),
        "an old workspace measurement overwrote a change to " .. changed)
end
local current = addon.Viewport:GetMetrics()
assert(current.manualCanvas and not current.companionTopology)
hoverQuest(316, 1368)
assert(current.workspacePixelBottom == 316 and current.workspacePixelHeight == 1052)
assert(addon.ManualCanvas:SetWorkspaceVerticalBounds(current, 340/pxPerUI(), 1320/pxPerUI()))
rejectStale(current, "calibration")
local stored = OffhandDB.manualCanvases[current.manualCanvasID].workspace
assert(math.abs(stored.y - 340/ph) < 1e-6 and math.abs(stored.height - 980/ph) < 1e-6)
current = addon.Viewport:GetMetrics()
assert(current.workspacePixelBottom == 340 and current.workspacePixelHeight == 980)
assert(current.gamePixelBottom == 0 and current.gamePixelHeight == ph)
hoverQuest(340, 1320)

-- A different UI scale and small window resize must reuse normalized limits.
pw, ph, uiScale = 4450, 1360, 0.78
rejectStale(current, "window size")
local function rescale(y) return math.floor(y * ph/1368 + 0.5) end
current = addon.Viewport:GetMetrics()
assert(current.manualCanvas and current.workspacePixelBottom == rescale(340)
    and current.workspacePixelBottom + current.workspacePixelHeight == rescale(1320))
hoverQuest(rescale(340), rescale(1320))
addon.ManualCanvas:SelectLayout("LANDSCAPE_DUAL", "LEFT")
rejectStale(current, "workspace side")
current = addon.Viewport:GetMetrics()
assert(current.workspacePixelLeft > 0 and current.workspacePixelBottom == 0
    and current.workspacePixelHeight == ph, "left workspace limits followed the side swap")
assert(addon.ManualCanvas:SetWorkspaceVerticalBounds(current, 120/pxPerUI(), (ph-85)/pxPerUI()))
current = addon.Viewport:GetMetrics()
assert(current.workspacePixelBottom == 120 and current.workspacePixelHeight == ph-205)
assert(addon.ManualCanvas:RememberFromMetrics(current))
assert(loadfile("Core/ManualCanvas.lua"))("Offhand", addon)
addon.ManualCanvas:SelectLayout("LANDSCAPE_DUAL", "RIGHT")
current = addon.Viewport:GetMetrics()
assert(current.workspacePixelBottom == rescale(340)
    and current.workspacePixelBottom + current.workspacePixelHeight == rescale(1320),
    "re-remembering on the right discarded the left workspace edges")
addon.ManualCanvas:SelectLayout("LANDSCAPE_DUAL", "LEFT")
current = addon.Viewport:GetMetrics()
assert(current.workspacePixelBottom == 120 and current.workspacePixelHeight == ph-205,
    "the right workspace lost its own measured edges")
addon.ManualCanvas:SelectLayout("LANDSCAPE_DUAL", "RIGHT")
-- A manually positioned window with no bridge starts unmeasured. The same
-- calibration must work on its ordinary remembered full-height rectangle.
OffhandDB = {}
local full = addon.Viewport:GetManualPreviewMetrics()
assert(not full.companionTopology and full.workspacePixelBottom == 0 and full.workspacePixelHeight == ph)
assert(addon.ManualCanvas:RememberFromMetrics(full, "Remembered window", "MANUAL"))
current = addon.Viewport:GetMetrics()
assert(addon.ManualCanvas:SetWorkspaceVerticalBounds(current, rescale(316)/pxPerUI(), current.screenHeight))
hoverQuest(rescale(316), ph)
print("PASS: remembered and calibrated workspace edges contain a quest row tooltip across UI and window scaling")
