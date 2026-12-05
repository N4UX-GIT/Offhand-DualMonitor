-- Forever 71139: Baganator 871 live slots inherit the native container button.
-- Its side calculation follows SetOwner and precedes SetBagItem on every refresh.
local combat, external = true, nil
local metrics = {isSpanned = true, workspaceLeft = 0, workspaceRight = 640,
    workspaceBottom = 100, workspaceTop = 1100, gameLeft = 640, gameRight = 3000,
    gameBottom = 0, gameTop = 1200}
local addon = {isForever = true, modules = {}, db = {enabled = true, seamRedirect = true},
    Viewport = {GetMetrics = function() return metrics end},
    Bridges = {FirstRoleOwner = function() return external end}}
local secret = {}
issecretvalue = function(value) return rawequal(value, secret) end
hasanysecretvalues = function(...)
    for index = 1, select("#", ...) do
        if issecretvalue(select(index, ...)) then return true end
    end
    return false
end
InCombatLockdown = function() return combat end
UIParent = {GetEffectiveScale = function() return 0.5 end,
    GetWidth = function() return 3000 end, GetHeight = function() return 1200 end}
local function ordinary()
    return {
        IsForbidden = function() return false end, IsProtected = function() return false end,
        CanChangeProtectedState = function() return true end, IsAnchoringRestricted = function() return false end,
        IsAnchoringSecret = function() return false end,
    }
end
local slot, tip = ordinary(), ordinary()
GameTooltip = tip
local x, y, owner, point, relative, relativePoint, side, changes
local anchorBehavior, rejectNextPoint, afterAnchor = "retain"
local forbiddenWrites, pointWrites, clears = 0, 0, 0
slot.GetCenter = function() return x, y end
slot.GetEffectiveScale = function() return 1 end
tip.GetOwner = function() return owner end
tip.GetAnchorType = function() return side end
tip.GetNumPoints = function() return point and 1 or 0 end
tip.GetPoint = function() return point, relative, relativePoint, 0, 0 end
local function setNativePoint(value)
    point = value == "ANCHOR_LEFT" and "BOTTOMRIGHT" or "BOTTOMLEFT"
    relative, relativePoint = slot, value == "ANCHOR_LEFT" and "TOPLEFT" or "TOPRIGHT"
end
tip.SetAnchorType = function(_, value)
    side, changes = value, changes + 1
    if anchorBehavior == "move" then setNativePoint(value)
    elseif anchorBehavior == "clear" then point = nil end
    if afterAnchor then afterAnchor() end
end
tip.ClearAllPoints = function() point, clears = nil, clears + 1 end
tip.SetPoint = function(_, to, frame, from, dx, dy)
    if rejectNextPoint then rejectNextPoint = nil; error("injected SetPoint failure") end
    if point ~= nil or dx ~= 0 or dy ~= 0 then forbiddenWrites = forbiddenWrites + 1 end
    point, relative, relativePoint = to, frame, from
    pointWrites = pointWrites + 1
end
local function forbiddenWrite() forbiddenWrites = forbiddenWrites + 1 end
for _, method in ipairs({"SetOwner", "SetScale", "SetClampRectInsets", "SetClampedToScreen",
    "SetBagItem", "GetBagID", "GetID"}) do
    tip[method], slot[method] = forbiddenWrite, forbiddenWrite
end
slot.ClearAllPoints, slot.SetPoint, slot.SetAnchorType = forbiddenWrite, forbiddenWrite, forbiddenWrite
local postHook
ContainerFrameItemButton_CalculateItemTooltipAnchors = function() end
hooksecurefunc = function(target, fn)
    if target == "ContainerFrameItemButton_CalculateItemTooltipAnchors" then postHook = fn end
end
assert(loadfile("Core/PopupBounds.lua"))("Offhand", addon)
addon.PopupBounds:Initialize()
assert(postHook, "native bag-slot helper was not observed")
local function native()
    owner, relative, side, point, relativePoint = slot, slot, "ANCHOR_RIGHT", "BOTTOMLEFT", "TOPRIGHT"
    changes, pointWrites, clears = 0, 0, 0
end
local function expect(expected)
    postHook(slot, tip)
    assert(changes == expected and forbiddenWrites == 0)
end
x, y = 296, 310 -- 592,620 in UIParent units: near the right edge of the left portrait monitor.
native()
expect(1)
assert(side == "ANCHOR_LEFT")
for _, field in ipairs({"IsProtected", "IsForbidden", "IsAnchoringRestricted", "IsAnchoringSecret",
    "CanChangeProtectedState"}) do
    for _, frame in ipairs({slot, tip}) do
        local original = frame[field]
        for _, result in ipairs({field ~= "CanChangeProtectedState", secret}) do
            native()
            frame[field] = function() return result end
            expect(0)
        end
        frame[field] = original
    end
end
native()
owner = UIParent
expect(0)
native()
relative = UIParent
expect(0)
native()
point = secret
expect(0)
native()
x = secret
expect(0)
x = 400 -- Mainhand
expect(0)
x = 40 -- already faces the middle of the workspace
expect(0)
x, y = 296, 10 -- void below the workspace
expect(0)
x, y = 296, 310
external = "TipTac"
expect(0)
external, combat = nil, false
expect(0)
combat, metrics.isSpanned = true, false
expect(0)
metrics.isSpanned = true
-- Full-window center again chooses the wrong direction on a right-hand workspace.
metrics.workspaceLeft, metrics.workspaceRight = 1800, 2440
x = 915
side, point, relativePoint = "ANCHOR_LEFT", "BOTTOMRIGHT", "TOPLEFT"
expect(1)
assert(side == "ANCHOR_RIGHT")
-- A world tooltip was clamped to Mainhand when combat started. Its in-combat
-- hide deferred restoration, so even a new slot owner can still be forced
-- entirely onto Mainhand at the seam plus the 12-unit safety margin.
local insets, clamped, combatReleases = {0, 0, 25, 0}, false, 0
tip.GetEffectiveScale = UIParent.GetEffectiveScale
tip.GetClampRectInsets = function() return unpack(insets) end
tip.IsClampedToScreen = function() return clamped end
tip.SetClampedToScreen = function(_, value)
    if combat then forbiddenWrites = forbiddenWrites + 1 end
    clamped = value
end
tip.SetClampRectInsets = function(_, ...)
    insets = {...}
    if combat then
        combatReleases = combatReleases + 1
        assert(insets[1] == 0 and insets[2] == 0 and insets[3] == 25 and insets[4] == 0)
    end
end
local pending
addon.RunOrQueueCombat = function(_, fn) pending = fn end
local function enterCombatFromMainhand()
    combat, owner = false, UIParent
    assert(addon.PopupBounds:UpdateClassicTooltipClamp(tip, true))
    assert(clamped and insets[1] == -652)
    combat = true
    addon.PopupBounds:RestoreClassicTooltipClamp(tip)
    assert(pending)
    native()
end
local function renderedLeft()
    local width, halfSlot = 180, 12
    -- Resolve the actual point, independently of the directional anchor enum.
    assert(relative == slot)
    local preferred
    if point == "BOTTOMLEFT" and relativePoint == "TOPRIGHT" then
        preferred = x * 2 + halfSlot
    else
        assert(point == "BOTTOMRIGHT" and relativePoint == "TOPLEFT")
        preferred = x * 2 - halfSlot - width
    end
    return math.max(-insets[1], math.min(preferred, UIParent:GetWidth() - insets[2] - width))
end
metrics.workspaceLeft, metrics.workspaceRight, x = 0, 640, 296
enterCombatFromMainhand()
assert(renderedLeft() == 652, "fixture did not reproduce the full tooltip on Mainhand")
slot.IsProtected = function() return true end
expect(0)
assert(combatReleases == 0 and renderedLeft() == 652)
slot.IsProtected = function() return false end
local ownedLeft = insets[1]
insets[1] = -700 -- another addon changed Offhand's last clamp
expect(0)
assert(combatReleases == 0 and insets[1] == -700)
insets[1] = secret
expect(0)
assert(combatReleases == 0 and rawequal(insets[1], secret))
insets[1] = ownedLeft
-- Rejecting the directional point after ClearAllPoints must recover the old
-- native pair and keep its prior clamp intact.
rejectNextPoint = true
expect(2)
assert(side == "ANCHOR_RIGHT" and point == "BOTTOMLEFT" and renderedLeft() == 652 and combatReleases == 0)
-- A synchronous anchor hook takes over the point; do not clear its placement.
native()
afterAnchor = function() relative = UIParent end
expect(1)
assert(relative == UIParent and clears == 0 and combatReleases == 0)
-- A hook changes just the clamp during the point repair.
native()
afterAnchor = function() insets[1] = -700 end
expect(1)
assert(insets[1] == -700 and combatReleases == 0)
afterAnchor = nil
insets[1] = ownedLeft
native()
expect(1)
assert(combatReleases == 1 and renderedLeft() == 400 and renderedLeft() + 180 == 580)
for _, behavior in ipairs({"retain", "clear", "move"}) do
    native()
    anchorBehavior = behavior
    expect(1)
    assert(renderedLeft() == 400 and renderedLeft() + 180 <= 640, behavior)
    assert(pointWrites == (behavior == "move" and 0 or 1) and clears == (behavior == "retain" and 1 or 0), behavior)
    assert(combatReleases == 1, "repeated item refresh rewrote the released clamp")
end
native()
x = 720
expect(0)
assert(renderedLeft() > metrics.gameLeft and combatReleases == 1,
    "a subsequent Mainhand hover was still restricted to the workspace")
combat = false
pending()
assert(not clamped and forbiddenWrites == 0, "post-combat cleanup failed to restore native clamping")
-- A change smaller than the normal layout tolerance is still a competing
-- writer. Neither the combat hover nor the queued hide may restore over it.
x = 296
enterCombatFromMainhand()
local foreignLeft = insets[1] + 0.003
insets[1] = foreignLeft
expect(0)
combat = false
pending()
assert(insets[1] == foreignLeft and clamped)
-- A vendor can also replace the requested clamp synchronously in the
-- SetClampRectInsets hook. Its changed readback never becomes Offhand's.
local setInsets = tip.SetClampRectInsets
tip.SetClampRectInsets = function(self, ...)
    setInsets(self, ...)
    insets[1] = insets[1] + 0.003
end
insets, clamped, owner = {0, 0, 25, 0}, false, UIParent
assert(not addon.PopupBounds:UpdateClassicTooltipClamp(tip, true) and insets[1] == foreignLeft)
local before = combatReleases
native()
combat = true
expect(1)
assert(insets[1] == foreignLeft and combatReleases == before)
print("PASS: Forever combat bag-slot direction follows the workspace on eligible native hovers")
