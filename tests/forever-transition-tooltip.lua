-- Offline Forever replay: one GameTooltip is reused by the world, the
-- workspace and a replacement UI while combat can defer its native restore.
local combat, owner, external, queued = false, nil, false, {}
function InCombatLockdown() return combat end
UIParent = {
    GetWidth = function() return 4000 end,
    GetHeight = function() return 2560 end,
    GetEffectiveScale = function() return 0.8 end,
}
local right = {
    isSpanned = true, hudScale = 1,
    gameLeft = 1440, gameRight = 4000, gameBottom = 6, gameTop = 1446,
    workspaceLeft = 0, workspaceRight = 1440, workspaceBottom = 0, workspaceTop = 2560,
}
local left = {
    isSpanned = true, hudScale = 0.75,
    gameLeft = 0, gameRight = 2560, gameBottom = 320, gameTop = 1760,
    workspaceLeft = 2560, workspaceRight = 4000, workspaceBottom = 0, workspaceTop = 2560,
}
local metrics = right
local addon = {
    isForever = true, modules = {}, db = { enabled = true, seamRedirect = true },
    Bridges = { FirstRoleOwner = function(_, role) return role == "tooltip.owner" and external end },
    Viewport = { GetMetrics = function() return metrics end },
    RunOrQueueCombat = function(_, fn) queued[#queued + 1] = fn end,
}
assert(loadfile("Core/PopupBounds.lua"))("Offhand", addon)
local bounds = addon.PopupBounds
local function rect(x)
    return {
        GetLeft = function() return x end, GetRight = function() return x + 180 end,
        GetBottom = function() return 500 end, GetTop = function() return 600 end,
        GetEffectiveScale = UIParent.GetEffectiveScale, IsShown = function() return true end,
        ClearAllPoints = function() error("unexpected reanchor") end,
        SetPoint = function() error("unexpected reanchor") end,
    }
end
local bagSlot = rect(200)
GameTooltip = rect(600)
local tip = GameTooltip
local scripts, insets, clamped, writes = {}, {0, 0, 25, 0}, false, 0
function tip:HookScript(event, fn) scripts[event] = fn end
function tip:GetOwner() return owner end
function tip:IsShown() return self.shown end
function tip:GetClampRectInsets() return unpack(insets) end
function tip:IsClampedToScreen() return clamped end
function tip:SetClampedToScreen(value)
    assert(not combat)
    clamped = value
end
function tip:SetClampRectInsets(...)
    assert(not combat)
    writes, insets = writes + 1, {...}
end
local function check(expected, l, r, t, b)
    assert(writes == expected, "unexpected clamp writes: " .. writes)
    assert(insets[1] == l and insets[2] == r and insets[3] == t and insets[4] == b,
        "unexpected clamp: " .. table.concat(insets, ", "))
end
bounds:ObserveTooltip(tip)
owner, tip.shown = bagSlot, true
scripts.OnShow(tip)
scripts.OnSizeChanged(tip)
bounds:ApplyLayout()
check(1, -12, 2572, 25, -12)

-- Hide in combat, then reuse the same frame before the pending restore runs.
-- The old workspace clamp must be replaced directly by the new Mainhand clamp.
combat, tip.shown = true, false
scripts.OnHide(tip)
bounds:RestoreClassicTooltipClamp(tip)
metrics, owner, tip.shown = left, UIParent, true
scripts.OnShow(tip)
assert(#queued == 1)
check(1, -12, 2572, 25, -12)
combat = false
table.remove(queued, 1)()
bounds:ApplyLayout()
check(2, -9, 1449, 809, -329)
metrics = right
bounds:ApplyLayout()
scripts.OnSizeChanged(tip)
check(3, -1452, 12, 1126, -18)

-- A profile with a tooltip owner takes over without inheriting the last
-- Mainhand limits. A subsequent return to single must not overwrite its clamp.
external = true
bounds:ApplyLayout()
check(4, 0, 0, 25, 0)
assert(not clamped)
insets = { -7, 7, 30, -7 }
metrics = { isSpanned = false }
bounds:ApplyLayout()
check(4, -7, 7, 30, -7)

external, metrics = false, right
bounds:ApplyLayout()
check(5, -1452, 12, 1126, -18)
combat, metrics = true, { isSpanned = false }
bounds:ApplyLayout()
bounds:ApplyLayout()
assert(#queued == 1)
combat = false
table.remove(queued, 1)()
check(6, 0, 0, 25, 0)
assert(not clamped)
print("Forever tooltip transitions passed")
