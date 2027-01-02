-- Bridges/DungeonsForever/Bridge.lua: inert loads, the windows moved from their default spots onto
-- the game rectangle on the left and right halves, windows the addon re-anchors on every open, the
-- secure zone orb (no hook, never in combat), the gamepad card and class copy box reached through
-- tables (and their absence), the dim layer left filling UIParent, late module windows, dragged and
-- saved spots, unspanned, windows fitted from their public openers, and the detached boss tracker
-- taken from DF_NS.ZoneOrb in a SetBossWin post-hook (never built by the bridge).
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/DungeonsForever/Bridge.lua"
local ID = "DungeonsForever"

local function Expect(frame, want, message)
    local got = Client.Point(frame)
    assert(got == want, string.format("%s: expected %s, got %s", message, want, got))
end

local function Listed()
    for _, id in ipairs(Client.addon.Bridges:List()) do
        if id == ID then return true end
    end
    return false
end

local function Inert(options, message)
    Client.Reset(options)
    Client.LoadOffhand()
    Client.Load(PATH)
    local frames, timers, tickers, slashes = Client.Counts()
    assert(frames == 0 and timers == 0 and tickers == 0 and slashes == 0,
        message .. ": the bridge must create no frame, timer, ticker or slash command")
    assert(not Listed(), message .. ": the bridge must not register")
end

local function Diag(token, message)
    local text = Client.Diagnostics() or ""
    assert(string.find(text, token, 1, true), string.format("%s: expected %s in %s", message, token, text))
end

-- A frame on UIParent at the addon's own single anchor.
local function Make(name, point, x, y, options)
    local f = Client.Frame(name, UIParent, options)
    f:SetPoint(point, UIParent, point, x, y)
    return f
end

-- Core/Core.lua BuildGpWarn: the dim layer fills UIParent, the card hangs from UIParent's centre.
local function GamepadWarn()
    local shade = Client.Frame("DungeonsForeverGamepadWarn", UIParent, { kind = "Button" })
    shade:SetAllPoints(UIParent)
    local card = Client.Frame(nil, shade)
    card:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    return shade, card
end

-- DungeonsForeverClass/Core/ClassCombatUI.lua BuildCopy: unnamed, kept in DF_NS.ClassCombatUI.copy.
local function ClassCopy()
    local f = Client.Frame(nil, UIParent, { shown = false })
    f:SetPoint("CENTER")
    _G.DF_NS = { ClassCombatUI = { copy = f } }
    return f
end

-- The addon re-anchoring a frame as it opens or refreshes (ApplyPos, MiniRestorePos, the card refresh).
local function Reanchor(f, point, rel, x, y)
    f:ClearAllPoints()
    f:SetPoint(point, UIParent, rel, x, y)
end

local FILL = "TOPLEFT>TOPLEFT 0.0,0.0 | BOTTOMRIGHT>BOTTOMRIGHT 0.0,0.0"

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Dungeons Forever is not loaded (even with a module folder loaded)
_G.DF_NS = nil
Inert({ loaded = { DungeonsForeverClass = true } }, "without DungeonsForever")

-- 3. Inert on a non-Forever client
Inert({ loaded = { DungeonsForever = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active, game on the left half: CENTER and TOP delta -1280,0; LEFT and TOPLEFT delta 0,0
Client.Reset({ loaded = { DungeonsForever = true } })
Client.LoadOffhand()
local main = Make("DungeonsForever_MainFrame", "CENTER", 0, 0, { shown = false })
local settings = Make("DungeonsForeverSettingsFrame", "CENTER", 0, 0)
local map = Make("DungeonsForeverMapWindow", "CENTER", 0, 0)
local mini = Make("DungeonsForeverMapMiniShell", "TOPLEFT", 20, -20)
local miniMap = Client.Frame("DungeonsForeverMapMini", mini)
local dungeon = {}
_G.DungeonsForeverDB = { dungeon = dungeon }
-- MapWindow.lua in 2.2.42 starts moving on left press and saves before right-click close
-- or left-click restore. Model StartMoving changing the anchor but keeping its rectangle.
local cursorX, downX = 0
miniMap:SetScript("OnMouseDown", function(_, button)
    if button ~= "LeftButton" then return end
    downX = cursorX
    Reanchor(mini, "TOPLEFT", "BOTTOMLEFT", mini:GetLeft(), mini:GetTop())
end)
miniMap:SetScript("OnMouseUp", function(self, button)
    dungeon.miniPos = { math.floor(mini:GetLeft() + 0.5), math.floor(mini:GetTop() + 0.5) }
    if button == "RightButton" or (button == "LeftButton" and math.abs(cursorX - downX) < 5) then self:Hide() end
end)
local function miniMouse(script, button)
    local handler = miniMap:GetScript(script)
    if handler then handler(miniMap, button) end
    for _, hook in ipairs(miniMap.hooks[script] or {}) do hook(miniMap, button) end
end
local bag = Make("DFBagCleanupPanel", "CENTER", 0, 0)
local confirm = Make("DFBagCleanupConfirm", "CENTER", 0, 40)
local hints = Make("DFZoneHintListPanel", "CENTER", 0, 0)
local abbr = Make("DungeonsForeverScrollAbbrFrame", "CENTER", 0, 40)
local orb = Make("DFZoneOrb", "LEFT", 12, 0, { kind = "Button", protected = true })
local log = Make("DFInstLogPanel", "CENTER", 0, 0)
local loot = Make("DFBossLootPanel", "CENTER", 0, 0)
local shade, card = GamepadWarn()
local tracker = Make("DFExploreRouteTracker", "TOP", 0, -140)
local follow = Make("DFProfFollowHUD", "CENTER", 340, 60)
local rank = Make("DungeonsForeverSpellRankFrame", "CENTER", 0, 40)
local rankCard = Make("DungeonsForeverSpellRankCard", "TOP", 0, -180)
Client.Load(PATH)
assert(Listed(), "the bridge must register when DungeonsForever is loaded on Forever")
local covers = Client.addon.Bridges:Get(ID).addons
assert(type(covers) == "table" and #covers == 4 and covers[1] == "DungeonsForeverClass"
    and covers[4] == "DungeonsForeverSpell", "the bridge must cover the four load-on-demand module folders")
Client.Tick()
Expect(main, "CENTER>CENTER -1280.0,0.0", "the handbook must move to the game monitor")
Expect(settings, "CENTER>CENTER -1280.0,0.0", "the settings window must move to the game monitor")
Expect(map, "CENTER>CENTER -1280.0,0.0", "the map window must move to the game monitor")
Expect(bag, "CENTER>CENTER -1280.0,0.0", "bag cleanup must move to the game monitor")
Expect(confirm, "CENTER>CENTER -1280.0,40.0", "the bag cleanup confirmation must move to the game monitor")
Expect(hints, "CENTER>CENTER -1280.0,0.0", "the blacklist must move to the game monitor")
Expect(abbr, "CENTER>CENTER -1280.0,40.0", "the abbreviation window must move to the game monitor")
Expect(log, "CENTER>CENTER -1280.0,0.0", "the instance log must move to the game monitor")
Expect(loot, "CENTER>CENTER -1280.0,0.0", "the boss loot fallback must move to the game monitor")
Expect(card, "CENTER>CENTER -1280.0,40.0", "the gamepad warning card must move to the game monitor")
Expect(shade, FILL, "the gamepad warning's dim layer must keep filling UIParent")
Expect(tracker, "TOP>TOP -1280.0,-140.0", "the route tracker must move to the game monitor")
Expect(follow, "CENTER>CENTER -940.0,60.0", "the follow HUD must move to the game monitor")
Expect(rank, "CENTER>CENTER -1280.0,40.0", "the spell rank window must move to the game monitor")
Expect(rankCard, "TOP>TOP -1280.0,-180.0", "the spell rank card must move to the game monitor")
Expect(mini, "TOPLEFT>TOPLEFT 20.0,-20.0", "the mini map is already on the leftmost game monitor")
Expect(orb, "LEFT>LEFT 12.0,0.0", "the orb is already on the leftmost game monitor")
Diag("DungeonsForeverAnchors=14/20", "diagnostics must count fourteen moved windows")

-- 5. Re-anchored on every open or refresh: refitted at once
Reanchor(bag, "CENTER", "CENTER", 0, 0)
Expect(bag, "CENTER>CENTER -1280.0,0.0", "bag cleanup re-anchored by ApplyPos must be refitted at once")
Reanchor(hints, "CENTER", "CENTER", 0, 0)
Expect(hints, "CENTER>CENTER -1280.0,0.0", "the blacklist re-anchored by ApplyPos must be refitted at once")
Reanchor(rankCard, "TOP", "TOP", 0, -180)
Expect(rankCard, "TOP>TOP -1280.0,-180.0", "the spell rank card re-anchored on refresh must be refitted at once")
Reanchor(loot, "CENTER", "CENTER", 0, 0)
Expect(loot, "CENTER>CENTER -1280.0,0.0", "the boss loot fallback must be refitted at once")
Reanchor(loot, "TOPLEFT", "BOTTOMLEFT", 600, 900)
Expect(loot, "TOPLEFT>BOTTOMLEFT 600.0,900.0", "the boss loot panel placed beside the orb must be left alone")

-- 6. Module windows made after the bridge loaded (load-on-demand) are picked up by the next tick
local fee = Make("DungeonsForeverFeeForm", "CENTER", 0, 60)
local budget = Make("DungeonsForeverBudgetForm", "CENTER", 0, 60)
local copy = ClassCopy()
Client.Tick()
Expect(fee, "CENTER>CENTER -1280.0,60.0", "the fee form made later must move to the game monitor")
Expect(budget, "CENTER>CENTER -1280.0,60.0", "the budget form made later must move to the game monitor")
Expect(copy, "CENTER>CENTER -1280.0,0.0", "the class copy box reached through DF_NS must move to the game monitor")

-- 7. The game on the right half, in combat: everything follows but the secure orb
Client.rect = { 2560, 0, 5120, 1440 }
Client.combat = true
Client.Tick()
Expect(settings, "CENTER>CENTER 1280.0,0.0", "the settings window must follow the game to the right half")
Expect(card, "CENTER>CENTER 1280.0,40.0", "the gamepad card must follow the game to the right half")
Expect(copy, "CENTER>CENTER 1280.0,0.0", "the class copy box must follow the game to the right half")
Expect(follow, "CENTER>CENTER 1620.0,60.0", "the follow HUD must follow the game to the right half")
Expect(tracker, "TOP>TOP 1280.0,-140.0", "the route tracker must follow the game to the right half")
Expect(mini, "TOPLEFT>TOPLEFT 2580.0,-20.0", "the mini map must move to the game monitor's top-left corner")
Expect(orb, "LEFT>LEFT 12.0,0.0", "the secure orb must not be moved in combat")
assert(orb.hooks.OnShow == nil and rawget(orb, "SetPoint") == nil, "the secure orb must get no hook")

-- 8. Out of combat the next tick moves the orb
Client.combat = false
Client.Tick()
Expect(orb, "LEFT>LEFT 2572.0,0.0", "out of combat the orb must move to the game monitor's left edge")
Reanchor(mini, "TOPLEFT", "TOPLEFT", 20, -20)
Expect(mini, "TOPLEFT>TOPLEFT 2580.0,-20.0", "the mini map re-anchored by MiniRestorePos must be refitted at once")

UIParent.left, UIParent.top = 0, UIParent:GetHeight()
mini.left, mini.top = 2580.2, 1419.6
miniMouse("OnMouseDown", "RightButton")
miniMouse("OnMouseUp", "RightButton")
assert(not miniMap:IsShown() and dungeon.miniPos == nil, "closing the translated default must leave miniPos unset")
Client.spanned = false
Client.Tick()
miniMap:Show()
Reanchor(mini, "TOPLEFT", "TOPLEFT", 20, -20)
Expect(mini, "TOPLEFT>TOPLEFT 20.0,-20.0", "reopening unspanned must use the native default")
Client.spanned = true
Client.Tick()
assert(#miniMap.hooks.OnMouseDown == 1 and #miniMap.hooks.OnMouseUp == 1, "repeated refreshes must hook only once")
miniMouse("OnMouseDown", "LeftButton")
Expect(mini, "TOPLEFT>BOTTOMLEFT 2580.2,1419.6", "StartMoving must have replaced the anchor before our post-hook")
miniMouse("OnMouseUp", "LeftButton")
assert(not miniMap:IsShown() and dungeon.miniPos == nil, "restoring the main map must leave the unmoved default unsaved")
miniMap:Show()
Reanchor(mini, "TOPLEFT", "TOPLEFT", 20, -20)
dungeon.miniPos = { 2580, 1420 }
miniMouse("OnMouseDown", "RightButton")
miniMouse("OnMouseUp", "RightButton")
assert(dungeon.miniPos[1] == 2580 and dungeon.miniPos[2] == 1420, "a close must preserve a pre-existing save")

-- 9. A dragged window and a saved mini map spot are left alone; unspanned puts the others back
settings:ClearAllPoints()
settings:SetPoint("CENTER", UIParent, "CENTER", 400, 80)
miniMap:Show()
dungeon.miniPos = nil
miniMouse("OnMouseDown", "LeftButton")
cursorX = 200
mini.left, mini.top = 300, 900
Reanchor(mini, "TOPLEFT", "BOTTOMLEFT", 300, 900)
miniMouse("OnMouseUp", "LeftButton")
assert(dungeon.miniPos[1] == 300 and dungeon.miniPos[2] == 900, "dragging the mini map must save its new position")
Client.Tick()
Expect(settings, "CENTER>CENTER 400.0,80.0", "a dragged settings window must be left alone")
Expect(mini, "TOPLEFT>BOTTOMLEFT 300.0,900.0", "a mini map restored from miniPos must be left alone")
Client.spanned = false
Client.Tick()
Expect(main, "CENTER>CENTER 0.0,0.0", "unspanned, the handbook must go back to its default")
Expect(orb, "LEFT>LEFT 12.0,0.0", "unspanned, the orb must go back to its default")
Expect(card, "CENTER>CENTER 0.0,40.0", "unspanned, the gamepad card must go back to its default")
Expect(copy, "CENTER>CENTER 0.0,0.0", "unspanned, the class copy box must go back to its default")
Expect(settings, "CENTER>CENTER 400.0,80.0", "unspanned, a dragged settings window must stay where the player put it")
Expect(shade, FILL, "the dim layer must still fill UIParent")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 10. The tables behind the get spots absent or partial: nothing found, no error
Client.Reset({ loaded = { DungeonsForever = true } })
Client.LoadOffhand()
_G.DF_NS = nil
Client.Load(PATH)
Client.Tick()
_G.DF_NS = {}
Client.Tick()
_G.DF_NS = { ClassCombatUI = {} }
Client.Tick()
_G.DF_NS = { ClassCombatUI = { copy = true } }
Client.Frame("DungeonsForeverGamepadWarn", UIParent, { kind = "Button" }):SetAllPoints(UIParent)
Client.Tick()
Diag("DungeonsForeverAnchors=0/20", "diagnostics must count no moved windows")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")
_G.DF_NS = nil
_G.DungeonsForeverDB = nil


Client.Reset({ loaded = { DungeonsForever = true } })
Client.LoadOffhand()
local function lazy(name, x)
    return function()
        local f = Client.Frame(name, UIParent)
        f:SetPoint("CENTER", UIParent, "CENTER", x, 0)
    end
end
DF_NS = { Open = lazy("DungeonsForever_MainFrame", 0),
    SettingsWindow = { Open = lazy("DungeonsForeverSettingsFrame", 0) },
    ZoneHintList = { Open = lazy("DFZoneHintListPanel", 78) } }
Client.Load(PATH)
DF_NS.Open()
DF_NS.SettingsWindow.Open()
DF_NS.ZoneHintList.Open()
Expect(DungeonsForever_MainFrame, "CENTER>CENTER -1280.0,0.0", "first open before tick")
Expect(DungeonsForeverSettingsFrame, "CENTER>CENTER -1280.0,0.0", "first settings before tick")
Expect(DFZoneHintListPanel, "CENTER>CENTER 78.0,0.0", "keep custom list placement")
assert(next(Client.Errors()) == nil)

-- 12. The abbreviation window built inside DF_NS.ScrollAbbrUI.Open and the detached boss tracker
-- taken from DF_NS.ZoneOrb in a post-hook of SetBossWin, both fitted before any tick.
Client.Reset({ loaded = { DungeonsForever = true } })
Client.LoadOffhand()
-- Core/SettingsUI.lua H.OpenScrollAbbr: builds the window on first open, then shows it.
local abbrWin
local function OpenScrollAbbr()
    if not abbrWin then
        abbrWin = Client.Frame("DungeonsForeverScrollAbbrFrame", UIParent, { shown = false })
        abbrWin:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    end
    abbrWin:Show()
end
-- Core/ZoneOrb.lua BossWinBuild, O.EnsureBossWin and O.SetBossWin: the unnamed card on UIParent,
-- placed once per session at CENTER 280,0 or at the saved bossWinPos.
local bossCard, instCardOff, savedPos
local ZoneOrb = {}
ZoneOrb.EnsureBossWin = function()
    if not bossCard then bossCard = Client.Frame(nil, UIParent, { shown = false }) end
    return bossCard
end
ZoneOrb.SetBossWin = function(on)
    on = (on ~= false)
    if on and instCardOff then on = false end
    if on then
        ZoneOrb.__bossWinOn = true
        ZoneOrb.EnsureBossWin()
        if not bossCard.__placed then
            bossCard.__placed = true
            if savedPos then
                bossCard:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", savedPos[1], savedPos[2])
            else
                bossCard:SetPoint("CENTER", UIParent, "CENTER", 280, 0)
            end
        end
        bossCard:Show()
    else
        ZoneOrb.__bossWinOn = false
        if bossCard then bossCard:Hide() end
    end
end
DF_NS = { ScrollAbbrUI = { Open = OpenScrollAbbr }, ZoneOrb = ZoneOrb }
Client.Load(PATH)
Client.Tick()
assert(bossCard == nil, "a refresh must not build the boss tracker")
instCardOff = true
DF_NS.ZoneOrb.SetBossWin(true)
assert(bossCard == nil, "the hook must not build the boss tracker while the addon keeps it off")
instCardOff = false
DF_NS.ScrollAbbrUI.Open()
Expect(abbrWin, "CENTER>CENTER -1280.0,40.0", "the abbreviation window must be fitted as it first opens")
DF_NS.ZoneOrb.SetBossWin(true)
Expect(bossCard, "CENTER>CENTER -1000.0,0.0", "the boss tracker must be fitted as it first opens")
Diag("DungeonsForeverAnchors=2/20", "diagnostics must count the two windows")
DF_NS.ZoneOrb.SetBossWin(false)
DF_NS.ZoneOrb.SetBossWin(true)
Expect(bossCard, "CENTER>CENTER -1000.0,0.0", "the reopened boss tracker must stay on the game monitor")
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(bossCard, "CENTER>CENTER 1560.0,0.0", "the boss tracker must follow the game to the right half")
Client.rect = { 0, 0, 2560, 1440 }
bossCard:ClearAllPoints()
bossCard:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 700, 900)   -- OnDragStop, O.SaveBossWinPos
Client.Tick()
Expect(bossCard, "TOPLEFT>BOTTOMLEFT 700.0,900.0", "a dragged boss tracker must be left alone")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")
DF_NS = nil

print("PASS: DungeonsForever bridge (inert loads, windows fit, refit, secure orb, get spots, boss tracker hook, dim layer, late modules, dragged, saved, unspanned, right half)")
