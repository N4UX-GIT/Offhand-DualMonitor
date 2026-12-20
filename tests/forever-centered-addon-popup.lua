local addon = {
    isForever = true, db = { enabled = true, seamRedirect = true },
    HUDCompatibility = { UsesForeverEditMode = function() return true end },
}
local combat = false
InCombatLockdown = function() return combat end
UIParent = {
    GetEffectiveScale = function() return 0.7 end,
    GetWidth = function() return 3000 end,
    GetHeight = function() return 1920 end,
}
local metrics = { isSpanned = true, gameLeft = 1950, gameRight = 3900,
    gameBottom = 0, gameTop = 1097, hudScale = 1 }
addon.Viewport = { GetMetrics = function() return metrics end }
local queued = {}
C_Timer = { After = function(_, callback) queued[#queued + 1] = callback end }
local function flush()
    local pending = queued
    queued = {}
    for _, callback in ipairs(pending) do callback() end
end
local combatQueue = {}
addon.RunOrQueueCombat = function(_, callback)
    if combat then
        combatQueue[#combatQueue + 1] = callback
    else
        callback()
    end
end
local function leaveCombat()
    combat = false
    local pending = combatQueue
    combatQueue = {}
    for _, callback in ipairs(pending) do callback() end
    flush()
end
local combatWriteAttempts, nativeLifecycleAttempts = 0, 0
local function frame()
    local value = { points = {}, shown = false, scale = 0.7, writes = 0 }
    function value:IsShown() return self.shown end
    function value:IsForbidden() return false end
    function value:IsProtected() return false end
    function value:GetParent() return UIParent end
    function value:IsUserPlaced() return self.userPlaced == true end
    function value:GetNumPoints() return #self.points end
    function value:GetPoint(index)
        if self.points[index] then return unpack(self.points[index]) end
    end
    function value:GetEffectiveScale() return self.scale end
    function value:ClearAllPoints()
        if combat then combatWriteAttempts = combatWriteAttempts + 1 end
        assert(not combat, "addon must defer popup placement in combat")
        self.points = {}
        self.writes = self.writes + 1
    end
    -- Like the client, report omitted relative frames, points and offsets.
    function value:SetPoint(point, relative, relativePoint, x, y)
        if combat then combatWriteAttempts = combatWriteAttempts + 1 end
        self.points[#self.points + 1] = { point, relative or UIParent, relativePoint or point, x or 0, y or 0 }
    end
    local function nativeLifecycleWrite()
        nativeLifecycleAttempts = nativeLifecycleAttempts + 1
        error("native dialog scripts and visibility must remain untouched")
    end
    value.HookScript, value.SetScript = nativeLifecycleWrite, nativeLifecycleWrite
    value.Show, value.Hide = nativeLifecycleWrite, nativeLifecycleWrite
    return value
end
StaticPopup1, StaticPopup2 = frame(), frame()
local pool = { StaticPopup1, StaticPopup2 }
StaticPopup_SetUpPosition = function(dialog)
    -- Forever 1.60.1.71346, Blizzard_StaticPopup/StaticPopup.lua:896-943.
    -- Adding an ordinary dialog rebuilds the anchors of all ordinary dialogs in ID order.
    local previous
    for _, popup in ipairs(pool) do
        if popup == dialog or popup.shown then
            if previous then
                popup.points = {{"TOP", previous, "BOTTOM", 0, 0}}
            else
                popup.points = {{"TOP", UIParent, "TOP", 0, -135}}
            end
            previous = popup
        end
    end
end
StaticPopup_Show = function(which)
    local dialog
    for _, popup in ipairs(pool) do
        if not dialog and not popup.shown then dialog = popup end
    end
    dialog.which = which
    StaticPopup_SetUpPosition(dialog)
    dialog.shown = true
    return dialog
end
StaticPopup_Hide = function(which)
    for _, popup in ipairs(pool) do
        if popup.which == which then popup.shown = false end
    end
end
StaticPopup_FindVisible = function() end
StaticPopupSpecial_Show = function(dialog)
    StaticPopup_SetUpPosition(dialog)
    dialog.shown = true
end
StaticPopupSpecial_Hide = function(dialog) dialog.shown = false end
hooksecurefunc = function(name, callback)
    local native = _G[name]
    _G[name] = function(...)
        local result = native(...)
        callback(...)
        return result
    end
end
assert(loadfile("Core/HUDTransientPolicy.lua"))("Offhand", addon)
assert(loadfile("Core/HUDTransientFrames.lua"))("Offhand", addon)
local function points(target, ...)
    local desired = {...}
    local same = #desired == #target.points
    for index, point in ipairs(desired) do
        for field = 1, 5 do
            if not target.points[index] or target.points[index][field] ~= point[field] then same = false end
        end
    end
    if same then return end
    target:ClearAllPoints()
    for _, point in ipairs(desired) do target:SetPoint(unpack(point)) end
end
local hud = {}
addon.HUDTransientFrames.Install(hud, {
    Points = points, Prepare = function() end,
    Anchor = function() error("native popup stack must retain its links") end,
})
hud:HookMainhandTransientFrames()

-- Total RP 3 (no offsets) and DungeonsForever (0,60) re-anchor right after Show.
local function showCentered(which, x, y)
    local dialog = StaticPopup_Show(which)
    dialog:ClearAllPoints()
    if x then
        dialog:SetPoint("CENTER", UIParent, "CENTER", x, y)
    else
        dialog:SetPoint("CENTER", UIParent, "CENTER")
    end
    return dialog
end
local function assertPoint(dialog, expected, message)
    local point = dialog.points[1]
    assert(#dialog.points == 1 and point[2] == expected[2], message)
    for _, field in ipairs({ 1, 3, 4, 5 }) do
        assert(point[field] == expected[field], message .. " (field " .. field .. ": "
            .. tostring(point[field]) .. " ~= " .. tostring(expected[field]) .. ")")
    end
end
local function addonCenter(y) return { "CENTER", UIParent, "CENTER", 0, y or 0 } end
local nativeTop = { "TOP", UIParent, "TOP", 0, -135 }

-- Both layouts: game centre (2925, 548.5) and (960, 540) in UIParent units.
local dialog = showCentered("TRP3_CONFIRM")
assertPoint(dialog, addonCenter(), "the addon anchor must stand until the native transaction settles")
flush()
assertPoint(dialog, { "CENTER", UIParent, "BOTTOMLEFT", 2925, 548.5 },
    "a re-centred popup must move to the centre of the game rectangle")
local writes = dialog.writes
hud:PositionPremadeGroupDialogs()
hud:PositionMainhandTransientFrames()
assert(dialog.writes == writes, "stable placement must be a no-op")
metrics.gameLeft, metrics.gameRight, metrics.gameTop = 0, 1920, 1080
hud:PositionPremadeGroupDialogs()
assertPoint(dialog, { "CENTER", UIParent, "BOTTOMLEFT", 960, 540 },
    "a layout change must translate the addon anchor, never the previous placement")
StaticPopup_Hide("TRP3_CONFIRM")
flush()
assertPoint(dialog, addonCenter(), "hiding must restore the addon's own anchor")

dialog = showCentered("DF_RELOAD_REQUIRED", 0, 60)
flush()
assertPoint(dialog, { "CENTER", UIParent, "BOTTOMLEFT", 960, 600 }, "the addon's offsets must be kept")
metrics.gameLeft, metrics.gameRight, metrics.gameTop = 1950, 3900, 1097
hud:PositionPremadeGroupDialogs()
assertPoint(dialog, { "CENTER", UIParent, "BOTTOMLEFT", 2925, 608.5 }, "the offsets follow every layout")

-- Unspanning releases the popup; spanning again takes it back.
metrics.isSpanned = false
hud:PositionPremadeGroupDialogs()
assertPoint(dialog, addonCenter(60), "unspanning must restore the addon's own anchor")
metrics.isSpanned = true
hud:PositionPremadeGroupDialogs()
assertPoint(dialog, { "CENTER", UIParent, "BOTTOMLEFT", 2925, 608.5 }, "spanning again must re-translate it")

-- Showing a second ordinary popup replaces even an already translated CENTER root with TOP.
local child = StaticPopup_Show("OTHER_POPUP")
assertPoint(dialog, nativeTop, "native restacking must replace the addon's centre")
flush()
local translatedTop = { "TOP", UIParent, "BOTTOMLEFT", 2925, 962 }
assertPoint(dialog, translatedTop, "the previous centred state must yield to the new native TOP root")
assertPoint(child, { "TOP", dialog, "BOTTOM", 0, 0 }, "the native child link must survive")
StaticPopup_Hide("DF_RELOAD_REQUIRED")
flush()
assertPoint(dialog, translatedTop, "a hidden root must stay while a visible child depends on it")
StaticPopup_Hide("OTHER_POPUP")
flush()
assertPoint(dialog, nativeTop, "release must restore the latest native anchor")
assertPoint(child, { "TOP", dialog, "BOTTOM", 0, 0 }, "releasing the root must preserve the child link")

-- A provider can re-centre its dialog after another popup has already joined the stack.
dialog = StaticPopup_Show("DF_RELOAD_REQUIRED")
child = StaticPopup_Show("OTHER_POPUP")
dialog:ClearAllPoints()
dialog:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
flush()
StaticPopup_Hide("DF_RELOAD_REQUIRED")
flush()
assertPoint(dialog, { "CENTER", UIParent, "BOTTOMLEFT", 2925, 608.5 },
    "a hidden centred root must stay while a visible child depends on it")
StaticPopup_Hide("OTHER_POPUP")
flush()
assertPoint(dialog, addonCenter(60), "the centred root must be restored once the chain is hidden")
assertPoint(child, { "TOP", dialog, "BOTTOM", 0, 0 }, "the native child link must never be written")

-- A frame reused before any pass saw it hide starts from Blizzard's anchor.
dialog = showCentered("TRP3_INFO")
flush()
dialog.shown = false
assert(StaticPopup_Show("PLAIN_POPUP") == dialog, "the native pool must reuse the frame")
flush()
assertPoint(dialog, { "TOP", UIParent, "BOTTOMLEFT", 2925, 962 },
    "a reused frame must be handled as a native stack root, not a stale centred popup")
StaticPopup_Hide("PLAIN_POPUP")
flush()
assertPoint(dialog, nativeTop, "the reused frame must be restored to its native anchor")

-- Offhand's own Daylight confirmation should never sample at the seam.
StaticPopupDialogs = {}
for _, which in ipairs({"OFFHAND_DAYLIGHTUI_APPLY", "OFFHAND_DAYLIGHTUI_RESET_MOVERS"}) do
    StaticPopupDialogs[which] = {offhandPlaceOnShow = true}
    dialog = StaticPopup_Show(which)
    assertPoint(dialog, { "TOP", UIParent, "BOTTOMLEFT", 2925, 962 }, "move before the next update")
    writes = dialog.writes
    flush()
    assert(dialog.writes == writes, "queued settlement must leave a correct position alone")
    StaticPopup_Hide(which)
    flush()
    assertPoint(dialog, nativeTop, "return the dismissed prompt to the pool")
end

-- TOP-rooted popups keep the existing rule, including yielding an offset root.
dialog = StaticPopup_Show("PLAIN_POPUP")
assertPoint(dialog, nativeTop, "external popup callers still finish before placement")
flush()
assertPoint(dialog, { "TOP", UIParent, "BOTTOMLEFT", 2925, 962 }, "a native TOP root must move as before")
StaticPopup_Hide("PLAIN_POPUP")
flush()
assertPoint(dialog, nativeTop, "a native TOP root must be restored as before")
dialog = StaticPopup_Show("PLAIN_POPUP")
dialog.points = {{"TOP", UIParent, "TOP", 40, -135}}
writes = dialog.writes
flush()
assert(dialog.writes == writes, "an offset TOP root must keep external ownership")
StaticPopup_Hide("PLAIN_POPUP")
flush()

dialog = showCentered("OTHER_POPUP", 40, 0)
writes = dialog.writes
flush()
assert(dialog.writes == writes, "a horizontally offset CENTER popup must keep external ownership")
StaticPopup_Hide("OTHER_POPUP")
flush()

-- Only the pooled StaticPopups qualify; user placement always yields.
GuildInviteFrame, SomeAddonDialog = frame(), frame()
for _, other in ipairs({ GuildInviteFrame, SomeAddonDialog }) do
    other.shown = true
    other:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
    writes = other.writes
    hud:PositionPremadeGroupDialogs()
    assert(other.writes == writes, "a centred frame outside the pool must be untouched")
    assertPoint(other, addonCenter(60), "a centred frame outside the pool must keep its anchor")
    other.shown = false
end
dialog = showCentered("TRP3_INFO")
dialog.userPlaced = true
writes = dialog.writes
flush()
assert(dialog.writes == writes, "a user-placed popup must be untouched")
StaticPopup_Hide("TRP3_INFO")
flush()
dialog.userPlaced = nil

-- Combat defers placement to the shared post-combat retry.
combat = true
local popup = StaticPopup_Show("TRP3_CONFIRM")
popup.points = {{"CENTER", UIParent, "CENTER", 0, 0}}
flush()
assertPoint(popup, addonCenter(), "combat must keep the addon anchor")
assert(combatWriteAttempts == 0 and #combatQueue == 1, "combat placement must defer once without writing")
leaveCombat()
assertPoint(popup, { "CENTER", UIParent, "BOTTOMLEFT", 2925, 548.5 }, "the popup must move after combat")
StaticPopup_Hide("TRP3_CONFIRM")
flush()
assertPoint(popup, addonCenter(), "the popup must be restored after combat placement")

-- A non-Forever client keeps the narrow rule.
local retail = { isRetail = true, db = addon.db, Viewport = addon.Viewport,
    HUDCompatibility = addon.HUDCompatibility }
assert(loadfile("Core/HUDTransientPolicy.lua"))("Offhand", retail)
assert(loadfile("Core/HUDTransientFrames.lua"))("Offhand", retail)
local retailHud = {}
retail.HUDTransientFrames.Install(retailHud, {
    Points = points, Prepare = function() end,
    Anchor = function() error("native popup stack must retain its links") end,
})
StaticPopup1.shown, StaticPopup1.points = true, {{"CENTER", UIParent, "CENTER", 0, 60}}
writes = StaticPopup1.writes
retailHud:PositionPremadeGroupDialogs()
assert(StaticPopup1.writes == writes, "a centred popup on another client must be untouched")
StaticPopup1.points = {{"TOP", UIParent, "TOP", 0, -135}}
retailHud:PositionPremadeGroupDialogs()
assertPoint(StaticPopup1, { "TOP", UIParent, "BOTTOMLEFT", 2925, 962 }, "another client keeps its TOP root rule")
StaticPopup1.shown = false
retailHud:PositionPremadeGroupDialogs()
assertPoint(StaticPopup1, nativeTop, "another client keeps its restore")

assert(combatWriteAttempts == 0 and nativeLifecycleAttempts == 0,
    "no addon path may write combat anchors, install native scripts, or change native visibility")
print("PASS: Forever addon-centred StaticPopups follow the game centre, restore, and yield")
