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
-- 71542, DPP 0.8.7, 5120x1440. The same 70% HUD after /reload gave
-- Guild 14, General 12 and LAB 14/10/16 (not the inherited 12/10/14).
ChatFontNormal, DEFAULT_CHAT_FRAME = font(14), font(12)
local guild = font(24.385110855103)
guild.IsForbidden, guild.IsProtected, guild.hasOwnFontObject = no, no, true
CommunitiesFrame = {Chat = {MessageFrame = guild}}
function guild:SetFont(file, height, flags)
    assert(file == self.file and flags == "")
    self.height = height
    self.calls = (self.calls or 0) + 1
end

local version, native = "0.8.7", false
local options = {}
function options:Modules() return {{key = "actionbars", state = "enabled"}} end
function options:On(key, handler) self[key] = handler end
function options:Values() return {foreverBars = native} end
function options:Elements()
    if native then return {} end
    return {{key = "bar.main"}, {key = "bar.bottomleft"}, {key = "bar.custom1"}, {key = "bar.pet"}}
end
options.Trying, options.Unsaved, options.ReloadWanted = no, no, no
DefaultUIPlusPlus = {OptionsAPI = function() return options end}
C_AddOns = {GetAddOnMetadata = function() return version end}
NumberFontNormalSmallGray, NumberFontNormal, GameFontHighlightSmallOutline = font(12), font(14), font(10)
local function labButton(name)
    local b = {IsForbidden = no, config = {text = {}}}
    -- 71542 ActionButtonTemplate nests the key and count in this frame.
    b.TextOverlayContainer = {IsForbidden = no, GetParent = function() return b end}
    _G[name] = b
    function b:GetName() return name end
    local function label(object, slot, size, height)
        b.config.text[slot] = {font = {font = false, size = size, flags = "OUTLINE"}}
        local f = font(height)
        f.IsForbidden = no
        function f:GetParent() return slot == "macro" and b or b.TextOverlayContainer end
        function f:GetFontObject() return object end
        function f:GetFont() return self.file, self.height, self.flags or "OUTLINE" end
        function f:SetFontHeight(h)
            assert(not combat and not addon._displayGeometryTransitionActive)
            self.calls, self.height = (self.calls or 0) + 1, h
        end
        return f
    end
    b.HotKey = label(NumberFontNormalSmallGray, "hotkey", 14, 24.385110855103)
    b.Name = label(GameFontHighlightSmallOutline, "macro", 10, 17.417938232422)
    b.Count = label(NumberFontNormal, "count", 16, 27.868700027466)
    return b
end
local main = labButton("DefaultUIPlusPlusBarMainButton1")
local otherBar = labButton("DefaultUIPlusPlusBarBottomleftButton12")
local customBar = labButton("DefaultUIPlusPlusBarCustom1Button4")
local pet = labButton("DefaultUIPlusPlusBarPetButton1")
otherBar.Name.file, otherBar.Count.flags = "foreign", "THICKOUTLINE"
customBar.Name.GetFontObject = function() return GameFontNormal end
customBar.Count.height = 22
local foreign = labButton("DefaultUIPlusPlusBarMainButton2")
foreign.HotKey.GetParent = function() return main.TextOverlayContainer end
foreign.TextOverlayContainer.GetParent = function() return main end
local bridges = dofile("tests/support/core-bridges.lua").Load(addon, {"Bridges/DefaultUIPlusPlus/Bridge.lua"})
bridges:Refresh("load")
assert(not guild.calls and not main.HotKey.calls, "font writes outside resize")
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
assert(guild.height == 14 and DEFAULT_CHAT_FRAME.height == 12 and ChatFontNormal.height == 14,
    "Guild must regain its pre-resize copy without overwriting the General tab")
assert(main.HotKey.height == 14 and main.Count.height == 16 and main.Name.height == 10,
    "DPP labels must recover the configured LAB sizes")
assert(otherBar.HotKey.height == 14 and customBar.HotKey.height == 14 and not pet.HotKey.calls)
assert(not foreign.HotKey.calls and not foreign.Count.calls, "another button's overlay was changed")
assert(not otherBar.Name.calls and not otherBar.Count.calls and not customBar.Name.calls
    and not customBar.Count.calls and not next(bridges.errors), "unrelated button styling changed")
assert(home.text.height == 12 and region.text.height == 12 and pool.text.height == 12,
    "pre-opened and pooled map labels must inherit the stock font after resize")
assert(skin.text.height == 14 and skin.text.file == "skin" and not skin.text.object,
    "resize must retain the skin's own measured font")
assert(custom.text.height == drift and bound.text.height == drift and other.text.height == 16
    and locked.text.height == drift, "unrelated map styles were replaced")
resize()
assert(updates == 1, "matching fonts were reapplied")
assert(guild.calls == 1 and main.HotKey.calls == 1)
local shrink = 8.037691116333 / 14
guild.height, main.HotKey.height, main.Count.height = 14 * shrink, 8.037691116333, 9.1859321594238
scale = 1.4286
normal.height, highlight.height = 12 * scale * shrink, 12 * scale * shrink
local restored = navButton(12 * shrink)
bar.freeButtons = {restored}
combat = true
resize()
assert(updates == 1 and not restored.text.object)
assert(guild.calls == 1 and main.HotKey.calls == 1)
combat = false
event(nil, "PLAYER_REGEN_ENABLED")
assert(guild.height == 14 and main.HotKey.height == 14 and main.Count.height == 16 and main.Name.calls == 1)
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
addon._loggingOut, scale = false, 1
normal.height, highlight.height = 12, 12
guild.height, main.HotKey.height = 14 * drift / 12, 14 * drift / 12
resize()
assert(guild.calls == 2 and main.HotKey.calls == 2, "healthy stock fonts supplied a stale ratio")
local function testGuard()
    normal.height, highlight.height = drift, drift
    resize()
    assert(guild.calls == 2 and main.HotKey.calls == 2)
end
version, guild.file = "0.8.9", "replacement"
testGuard()
version, guild.file, guild.hasOwnFontObject = "0.8.5", "native", false
options.MODULE_STATE_CHANGED("actionbars", "disabled")
testGuard()
native, guild.hasOwnFontObject, guild.IsProtected = true, true, function() return true end
options.MODULE_STATE_CHANGED("actionbars", "enabled")
testGuard()
native, guild.IsProtected = false, no
options.MODULE_STATE_CHANGED("actionbars", "disabled")
options.MODULE_STATE_CHANGED("actionbars", "enabled")
guild.height, main.HotKey.height = 18, 22
testGuard()
guild.height, main.HotKey.height = 12 * drift / 12, 14 * drift / 12
normal.height, highlight.height = drift, drift
resize()
assert(guild.height == 12 and main.HotKey.height == 14 and writes == 0 and not next(bridges.errors))
-- A round trip alone can conceal both failures. Always start a span from
-- known single-screen values and assert the first result before restoring.
dofile("tests/support/core-bridges.lua").Load(addon, {
    "Bridges/EllesmereUI/Scale.lua", "Bridges/ElvUI/Editor.lua", "Bridges/ElvUI/Bags.lua",
    "Bridges/Formwise/Bridge.lua",
})
local width = 2530
GetPhysicalScreenSize = function() return width, 1353 end
local versions = {EllesmereUIActionBars = "10.2.2", ElvUI = "v16.04"}
C_AddOns.GetAddOnMetadata = function(id) return versions[id] end
-- Formwise's resource labels and shift counters drifted from 10/14 to
-- 26.61/37.25 when expanding a fresh single window to aligned aim on 71619.
do
    local function label(h)
        local f = font(h)
        f.appliedFont, f.SetFont = f.file, guild.SetFont
        return f
    end
    local value, percent, step, count = label(10), label(10), label(10), label(14)
    local stock, protected, custom = label(10), label(10), label(17)
    stock.appliedFont = false
    protected.IsProtected = function() return true end
    FormwiseFrame = {bars={rage={fontPath="native", text=value, percent=percent,
        number={steps={{text=step},{text=stock},{text=protected},{text=custom},{}}}}}}
    local icon = {size=24, layers={{fontKey="native24",text=count}}}
    FormwiseIcons = {shifts={bear=icon}}
    versions.Formwise = "1.7.0"
    addon.Viewport:RememberForeverFonts()
    local r = 2.661
    width, normal.height, highlight.height = 7680, 12*r, 12*r
    for _, f in ipairs({value,percent,step,count,stock,protected,custom}) do f.height = f.height*r end
    resize()
    assert(value.height==10 and percent.height==10 and step.height==10 and count.height==14)
    assert(not stock.calls and not protected.calls and not custom.calls)
    width, normal.height, highlight.height = 2530, 12/r, 12/r
    value.height, percent.height, count.height = 10/r, 10/r, 14/r
    percent.appliedFont, icon.size = "changed", 26
    resize()
    assert(value.height==10 and percent.height==10/r and count.height==14/r)
    versions.Formwise = "1.7.1"
    width, normal.height, highlight.height, value.height = 7680, 12*r, 12*r, 10*r
    resize()
    assert(value.height==10*r and not next(bridges.errors))
    FormwiseFrame, FormwiseIcons, width = nil, nil, 2530
end
local function suiteButton(name, size)
    local button = labButton(name)
    for _, slot in pairs(button.config.text) do slot.font.size = size end
    button.HotKey.height, button.Count.height, button.Name.height = size, size, size
    return button
end
local eab = suiteButton("EABButton1", 12)
local barStyle = {keybindFontSize=12, macroFontSize=12, countFontSize=12}
EllesmereUI = {_ModuleNS = {EllesmereUIActionBars = {
    barButtons = {MainBar = {eab}}, EAB = {db = {profile = {bars = {MainBar=barStyle}}}},
}}}
-- The native Guild message frame copied Arial before both other chat
-- sources were skinned. Preserve the copy even if they also drift.
guild.file, guild.height = "Arial", 14
event(nil, "ADDON_LOADED", "Blizzard_Communities")
addon.Viewport:RememberForeverFonts()
local r = drift / 12
width, normal.height, highlight.height = 5120, drift, drift
guild.height, ChatFontNormal.height = 14*r, 14*r
eab.HotKey.height, eab.Name.height, eab.Count.height = drift, drift, drift
resize()
assert(guild.height == 14 and guild.file == "Arial" and ChatFontNormal.height == 14*r)
assert(eab.HotKey.height == 12 and eab.Count.height == 12 and eab.Name.height == 12)
width, normal.height, highlight.height = 2530, 12/r, 12/r
eab.HotKey.height, eab.Name.height, eab.Count.height = 12/r, 12/r, 12/r
eab.Name.file, barStyle.countFontSize = "new skin", 13
resize()
assert(eab.HotKey.height == 12 and eab.Name.height == 12/r and eab.Count.height == 12/r)
-- On 71619 the 10.2.5 labels followed both accessibility fonts from
-- 12 to 21.731674... without a change to the configured font sizes.
for _, version in ipairs({"10.2.5", "unreviewed", "10.2.6", "future", "mixed", "reparented"}) do
    versions.EllesmereUIActionBars = version
    versions.EllesmereUI = version == "mixed" and "10.2.5" or version
    EABBar_MainBar = {}
    eab.GetParent=function() return version~="reparented" and EABBar_MainBar or nil end
    if version=="unreviewed" then EABBar_MainBar=nil end
    width, normal.height, highlight.height = 2405, 12, 12
    barStyle.keybindFontSize, barStyle.macroFontSize, barStyle.countFontSize = 12, 10, 14
    eab.HotKey.height, eab.Name.height, eab.Count.height = 12, 10, 14
    addon.Viewport:RememberForeverFonts()
    local factor = 21.731674194336/12
    width, normal.height, highlight.height = 5120, 12*factor, 12*factor
    eab.HotKey.height, eab.Name.height, eab.Count.height = 12*factor, 10*factor, 14*factor
    resize()
    local expected = (version=="10.2.5" or version=="10.2.6" or version=="future") and 1 or factor
    assert(eab.HotKey.height == 12*expected and eab.Name.height == 10*expected
        and eab.Count.height == 14*expected, "EllesmereUI label resize " .. version)
end
EllesmereUI, width = nil, 2530
local elv = suiteButton("ElvUI_Bar1Button1", 10)
ElvUI_Bar1 = {buttons = {elv}, IsForbidden = no}
elv.GetParent = function() return ElvUI_Bar1 end
elv.HotKey.GetParent = function() return elv end
ElvUI = {{private={general={replaceBlizzFonts=true}}, db={general={fontSize=11}},
    media={normFont="Expressway"}, GetModule=function()
        return {handledBars={bar1 = ElvUI_Bar1}}
    end}}
for _, f in ipairs({normal, highlight}) do
    f.file, f.height = "Expressway", 11
    f.SetFont = guild.SetFont
end
local stockUpdates = updates
addon.Viewport:RememberForeverFonts()
local function elvResize(w, factor)
    width, normal.height, highlight.height = w, 11*factor, 11*factor
    elv.HotKey.height, elv.Name.height, elv.Count.height = 10*factor, 10*factor, 10*factor
    resize()
    assert(updates == stockUpdates, "must not reset the custom font family")
end
elvResize(5120, r)
assert(normal.height == 11 and highlight.height == 11 and elv.HotKey.height == 10
    and elv.Name.height == 10 and elv.Count.height == 10 and not next(bridges.errors))
elvResize(2530, 1/r)
assert(normal.height == 11 and elv.HotKey.height == 10)
scale = 1.25
elvResize(5120, 1.25)
assert(normal.height == 13.75 and elv.HotKey.height == 12.5, "accessibility change was mistaken for drift")

-- First login at ElvUI's automatic 40% can leave Blizzard's accessibility
-- copies at 12 while their parents and the tracker are already at 11.
local function elvFont(n)
    local f = font(n)
    f.file, f.SetFont = "Expressway", guild.SetFont
    return f
end
ObjectiveTrackerLineFont, ObjectiveTrackerHeaderFont = elvFont(11), elvFont(11)
SystemFont_Shadow_Small, Game15Font_Shadow = elvFont(9.9), elvFont(12.1)
local engine = ElvUI[1]
engine.Modern, engine.texts = true, {}
local header = {IsSkinned=true, IsForbidden=no, IsProtected=no}
local title = elvFont(16)
title.GetParent = function() return header end
title.GetFontObject = function() return Game15Font_Shadow end
title.SetFontHeight = function(self,h) self.height = h end
title.IsForbidden, header.ButtonText = no, title
engine.texts[title] = {fontSize=16}
local function baseline()
    scale, width = 1, 2530
    normal.height, highlight.height, elv.HotKey.height = 12, 12, 10
    addon.Viewport:RememberForeverFonts()
end
baseline()
-- The map can first open after the login sample.
QuestScrollFrame = {headerFramePool={EnumerateActive=function() return pairs({[header]=true}) end}}
width, normal.height, highlight.height = 5120, 12*r, 12*r
title.height = 16*r
resize()
assert(normal.height == 12*r and title.height == 16*r, "unconfirmed accessibility drift")
baseline()
width, normal.height, highlight.height, elv.HotKey.height = 5120, 12*r, 12*r, 10*r
ObjectiveTrackerLineFont.height, ObjectiveTrackerHeaderFont.height = 11*r, 11*r
SystemFont_Shadow_Small.height, Game15Font_Shadow.height = 9.9*r, 12.1*r
resize()
assert(normal.height == 12 and highlight.height == 12 and elv.HotKey.height == 10, "cold login drift")
assert(ObjectiveTrackerLineFont.height == 11 and ObjectiveTrackerHeaderFont.height == 11)
assert(SystemFont_Shadow_Small.height == 9.9 and Game15Font_Shadow.height == 12.1)
assert(title.height == 16 and updates == stockUpdates, "ElvUI map header or font owner")
engine.texts[title].fontName = "Custom"
title.height, ObjectiveTrackerLineFont.height = 16/r, 11/r
width, normal.height, highlight.height, elv.HotKey.height = 2530, 12/r, 12/r, 10/r
resize()
assert(title.height == 16/r and ObjectiveTrackerLineFont.height == 11 and elv.HotKey.height == 10)
-- The tracker caches line heights before the display debounce. Only the
-- reviewed tracker fonts should be ready when the first layout measures them.
local function trackerStep(w, total, step)
    width = w
    normal.height, highlight.height = 12*total, 12*total
    elv.HotKey.height = 10*total
    ObjectiveTrackerLineFont.height = 11*step
    ObjectiveTrackerHeaderFont.height = 11*step
    event(nil, "DISPLAY_SIZE_CHANGED")
end
baseline()
trackerStep(4000, r, r)
assert(ObjectiveTrackerLineFont.height == 11 and ObjectiveTrackerHeaderFont.height == 11, "early tracker layout")
assert(normal.height == 12*r and elv.HotKey.height == 10*r, "unrelated early correction")
event(nil, "UI_SCALE_CHANGED")
assert(ObjectiveTrackerHeaderFont.height == 11)
trackerStep(5120, r*1.1, 1.1)
assert(ObjectiveTrackerLineFont.height == 11, "successive display sizes")
timer.run()
assert(normal.height == 12 and elv.HotKey.height == 10)
trackerStep(2530, 1/r, 1/r)
assert(ObjectiveTrackerHeaderFont.height == 11, "restore before native row measurement")
timer.run()
baseline()
trackerStep(4000, r, r)
trackerStep(2530, 1, 1/r)
assert(ObjectiveTrackerLineFont.height == 11, "resize burst returned to its starting size")
timer.run()
baseline()
trackerStep(5120, r, 1.15)
assert(ObjectiveTrackerLineFont.height == 11*1.15, "independent tracker font choice")
ObjectiveTrackerLineFont.height, ObjectiveTrackerHeaderFont.height = 11, 11
baseline()
scale = 1.25
trackerStep(5120, r, r)
assert(ObjectiveTrackerLineFont.height == 11*r, "player text scale changed")
ObjectiveTrackerLineFont.height, ObjectiveTrackerHeaderFont.height = 11, 11
baseline()
combat = true
trackerStep(5120, r, r)
assert(ObjectiveTrackerLineFont.height == 11*r, "early write in combat")
combat = false
assert(not next(bridges.errors))
print("PASS: Forever resize, accessibility font drift, provider isolation and combat deferral")
