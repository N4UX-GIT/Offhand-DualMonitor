-- Forever 1.60.1.71542 after a display resize. The accessibility font
-- heights drifted together while UIParent, their parents and userFontScale
-- stayed unchanged. Exercise the production event and deferred resize paths.
StaticPopupDialogs, SlashCmdList = {}, {}
GetBuildInfo = function() return "1.60.1", "71542", "", 16001 end
local event, timer, combat
CreateFrame = function(_, name)
    return {RegisterEvent = function() end, SetScript = function(_, script, fn)
        if script == "OnEvent" and name == "OffhandEventFrame" then event = fn end
    end}
end
InCombatLockdown = function() return combat end
C_Timer = {NewTimer = function(_, fn)
    timer = {run = fn, Cancel = function() end}
    return timer
end}
local writes = 0
SetCVar = function() writes = writes + 1 end
C_CVar = {SetCVar = SetCVar}
UIParent = {GetEffectiveScale = function() return .64 end}
local function font(height)
    return {height = height, file = "native", GetFont = function(self)
        return self.file, self.height, ""
    end}
end
GameFontNormal, GameFontHighlight = font(12), font(12)
local normal, highlight = font(12), font(12)
UserScaledFontGameNormal, UserScaledFontGameHighlight = normal, highlight
local scale, updates, offers = 1, 0, 0
local manager = {
    GetScale = function() return scale end,
    GetFontBaseHeight = function(_, name)
        if name == "UserScaledFontGameNormal" or name == "UserScaledFontGameHighlight" then return 12 end
        return 0
    end,
    UpdateFonts = function(_, value)
        assert(value == nil, "let Blizzard use the current accessibility preference")
        updates = updates + 1
        normal.height, highlight.height = 12 * scale, 12 * scale
    end,
}
TextSizeManager = manager
local addon = {}
assert(loadfile("Core/Init.lua"))("Offhand", addon)
local callbacks = {}
EventRegistry = {RegisterCallback=function(_,event,callback) callbacks[event]=callback end}
addon.isForever = true
assert(loadfile("Core/Viewport.lua"))("Offhand", addon)
addon.isForever, addon.db = true, {enabled = true}
addon.db.workspaceMapScale = 2.03
WorldMapFrame = {SetScale = function() writes = writes + 1 end}
addon.ApplyFullLayout = function() end
addon.RefreshCompanionNoticeState = function() end
addon.Viewport.GetMetrics = function() return {isSpanned = true} end
addon.HUD = {UpdateForeverRecoveryLayout = function() offers = offers + 1 end}
local function resize()
    event(nil, "DISPLAY_SIZE_CHANGED")
    timer.run()
end
local drift = 20.90100860595703
local function no() return false end
local bar = {template="NavButtonTemplate", IsForbidden=no, IsProtected=no}
WorldMapFrame.NavBar, WorldMapFrame.IsForbidden, WorldMapFrame.IsProtected = bar, no, no
local function navButton(height)
    local text = font(height)
    function text:IsForbidden() return false end
    function text:GetFontObject() return self.object end
    function text:SetFontObject(value)
        assert(value == GameFontNormal)
        self.object, self.height = value, value.height
    end
    return {text=text, GetParent=function() return bar end, IsForbidden=no, IsProtected=no}
end
local home, region, pool = navButton(drift), navButton(drift), navButton(drift)
local custom, bound, other, locked = navButton(drift), navButton(drift), navButton(16), navButton(drift)
custom.text.file, bound.text.object, locked.IsProtected = "custom", {}, function() return true end
bar.navList, bar.freeButtons = {home, region, locked, custom, bound, other}, {pool}
local skin = navButton(14)
skin.text.file = "skin"
function skin.text:SetFontHeight(h) self.height = h end
table.insert(bar.navList, skin)
callbacks.WorldMapOnHide()
skin.text.height = 14 * drift / 12
normal.height, highlight.height = drift, drift
event(nil, "DISPLAY_SIZE_CHANGED")
local stale = timer
event(nil, "UI_SCALE_CHANGED")
stale.run()
assert(updates == 0 and offers == 0)
timer.run()
assert(updates == 1 and normal.height == 12 and highlight.height == 12 and offers == 1,
    "the settled display must refresh drifted Blizzard fonts")
assert(home.text.height == 12 and region.text.height == 12 and pool.text.height == 12,
    "pre-opened and pooled map labels must inherit the stock font after resize")
assert(skin.text.height == 14 and skin.text.file == "skin" and not skin.text.object,
    "resize must retain the skin's own measured font")
assert(custom.text.height == drift and bound.text.height == drift and other.text.height == 16
    and locked.text.height == drift, "unrelated map styles were replaced")
resize()
assert(updates == 1, "matching fonts were reapplied")
scale = 1.4286
normal.height, highlight.height = 12 * scale / 1.74, 12 * scale / 1.74
local restored = navButton(12 / 1.74)
bar.freeButtons = {restored}
combat = true
resize()
assert(updates == 1 and not restored.text.object)
combat = false
event(nil, "PLAYER_REGEN_ENABLED")
assert(restored.text.object == GameFontNormal, "map labels use stock size independently of accessibility scale")
assert(updates == 2 and normal.height == 12 * scale and highlight.height == 12 * scale,
    "a smaller restored display lost the player's text size")

normal.height = drift
resize()
highlight.height, highlight.file = drift, "replacement"
resize()
highlight.file = "native"
local getter = normal.GetFont
normal.GetFont = function() error("unavailable font") end
local previousOffers = offers
resize()
assert(offers == previousOffers + 1, "font failure interrupted display recovery")
normal.GetFont = getter
issecretvalue = function(value) return value == drift end
resize()
issecretvalue, TextSizeManager = nil, nil
resize()
TextSizeManager, addon.isForever = manager, false
resize()
addon.isForever, addon.db.enabled = true, false
resize()
addon.db.enabled, addon._loggingOut = true, true
event(nil, "DISPLAY_SIZE_CHANGED")
assert(updates == 2 and writes == 0 and addon.db.workspaceMapScale == 2.03,
    "an unrelated font, client, map preference or CVar was changed")
print("PASS: Forever resize, accessibility font drift, provider isolation and combat deferral")
