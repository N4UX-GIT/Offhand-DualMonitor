-- Dungeons Forever bridge (built into Offhand).
-- Dungeons Forever opens its windows on UIParent's centre, top or left edge, which with Offhand is
-- the seam between monitors or the far monitor:
-- - the handbook DungeonsForever_MainFrame (Core/MainFrame.lua: CENTER until the player drags it,
--   then the dragged spot saved in DungeonsForeverDB.ui.window), the settings window
--   DungeonsForeverSettingsFrame (Core/SettingsUI.lua: CENTER) and the dungeon map window
--   DungeonsForeverMapWindow (Core/MapWindow.lua: CENTER), and the scroll abbreviation window
--   DungeonsForeverScrollAbbrFrame (Core/SettingsUI.lua H.BuildScrollAbbr: CENTER 0,40),
-- - the mini map DungeonsForeverMapMiniShell (Core/MapWindow.lua MiniRestorePos: TOPLEFT 20,-20 on
--   every show until a click saves miniPos),
-- - bag cleanup DFBagCleanupPanel and its confirmation DFBagCleanupConfirm (Core/BagCleanupUI.lua:
--   CENTER on every open, CENTER 0,40), the blacklist DFZoneHintListPanel (Core/ZoneHintList.lua:
--   CENTER on every open), the instance log DFInstLogPanel and the boss loot panel DFBossLootPanel
--   (Core/ZoneOrb.lua: CENTER; the boss loot panel only when there is no orb to sit beside),
-- - the detached boss tracker window (Core/ZoneOrb.lua O.SetBossWin: CENTER 280,0 the first time
--   it opens in a session, unless a dragged spot is saved in bossWinPos). It has no global name;
--   this file takes it from DF_NS.ZoneOrb.EnsureBossWin() in a post-hook of O.SetBossWin, only
--   once O.__bossWinOn says the window was built, so the call never builds it,
-- - the zone orb DFZoneOrb (Core/ZoneOrb.lua ApplyPos: LEFT 12,0, the left edge of the whole screen),
-- - the gamepad warning card, the first child of DungeonsForeverGamepadWarn (Core/Core.lua: CENTER
--   0,40 on UIParent),
-- - from the load-on-demand modules: the class copy box DF_NS.ClassCombatUI.copy
--   (DungeonsForeverClass/Core/ClassCombatUI.lua: CENTER), the explore route tracker
--   DFExploreRouteTracker (DungeonsForeverExplore/Core/ExploreMap.lua: TOP 0,-140), the fee and
--   budget forms DungeonsForeverFeeForm and DungeonsForeverBudgetForm
--   (DungeonsForeverProf/Core/ProfessionUI.lua: CENTER 0,60), the follow HUD DFProfFollowHUD
--   (DungeonsForeverProf/Core/ProfFollow.lua: CENTER 340,60), the spell rank window
--   DungeonsForeverSpellRankFrame and card DungeonsForeverSpellRankCard
--   (DungeonsForeverSpell/Core/SpellRankUI.lua: CENTER 0,40; TOP 0,-180 on every refresh).
-- This file moves each of them to the same spot of the game rectangle while it still sits at the
-- addon's default (or where this file last put it). Saved positions take precedence. Clicking
-- the mini map to close or restore it keeps its unsaved default. The secure orb only moves out of combat.
-- Left alone: a window the player dragged; the gamepad warning's dim layer
-- DungeonsForeverGamepadWarn and the click catchers that fill UIParent (Core/ZoneOrb.lua
-- DFZoneOrbFoodCatch, Core/SettingsUI.lua, DungeonsForeverClass/Core/NativeTalentPage.lua,
-- DungeonsForeverGear/Core/GearUI.lua, DungeonsForeverSpell/Core/SpellRankUI.lua); everything that
-- hangs off the orb, its panel, the handbook, the world map, the spell book or a button; the two
-- StaticPopups the addon re-centres after StaticPopup_Show (Core/Core.lua, Core/SettingsUI.lua),
-- which are Blizzard frames; the chip calibration tool (Core/MainFrame.lua), held in a local. Side
-- choices made against the whole spanned width (the boss loot panel, orb options and food menu in
-- Core/ZoneOrb.lua, the quick dungeon popup in Core/SettingsUI.lua, the spell compare tooltip in
-- DungeonsForeverSpell/Core/NativeSpellBook.lua) are not changed: near the right edge of the game
-- monitor they open onto the next monitor instead of flipping left.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("DungeonsForever") then return end

-- Core/Core.lua BuildGpWarn: the card is the only frame made with the dim layer as its parent.
local function gamepadCard()
    local shade = _G.DungeonsForeverGamepadWarn
    if type(shade) ~= "table" or type(shade.GetChildren) ~= "function" then return nil end
    local card = shade:GetChildren()
    if type(card) ~= "table" or type(card.GetPoint) ~= "function" then return nil end
    return card
end

-- DungeonsForeverClass/Core/ClassCombatUI.lua BuildCopy: CU.copy, CU being DF_NS.ClassCombatUI.
local function classCopyBox()
    local ns = _G.DF_NS
    local cu = type(ns) == "table" and ns.ClassCombatUI
    local f = type(cu) == "table" and cu.copy
    if type(f) ~= "table" or type(f.GetPoint) ~= "function" then return nil end
    return f
end

-- Core/ZoneOrb.lua BossWinBuild: the detached boss tracker, set by the SetBossWin post-hook below.
local bossWin

-- frame name -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    DungeonsForever_MainFrame = { "CENTER", "CENTER", 0, 0 },                      -- Core/MainFrame.lua
    DungeonsForeverSettingsFrame = { "CENTER", "CENTER", 0, 0 },                   -- Core/SettingsUI.lua buildWindow
    DungeonsForeverMapWindow = { "CENTER", "CENTER", 0, 0 },                       -- Core/MapWindow.lua
    DungeonsForeverScrollAbbrFrame = { "CENTER", "CENTER", 0, 40 },                -- Core/SettingsUI.lua H.BuildScrollAbbr
    DungeonsForeverMapMiniShell = { "TOPLEFT", "TOPLEFT", 20, -20, refit = true }, -- Core/MapWindow.lua MiniRestorePos
    DFBagCleanupPanel = { "CENTER", "CENTER", 0, 0, refit = true },                -- Core/BagCleanupUI.lua ApplyPos
    DFBagCleanupConfirm = { "CENTER", "CENTER", 0, 40 },                           -- Core/BagCleanupUI.lua BuildConfirm
    DFZoneHintListPanel = { "CENTER", "CENTER", 0, 0, refit = true },              -- Core/ZoneHintList.lua ApplyPos
    DFZoneOrb = { "LEFT", "LEFT", 12, 0 },                                         -- Core/ZoneOrb.lua ApplyPos (secure)
    DFInstLogPanel = { "CENTER", "CENTER", 0, 0 },                                 -- Core/ZoneOrb.lua logBuild
    DFBossLootPanel = { "CENTER", "CENTER", 0, 0, refit = true },                  -- Core/ZoneOrb.lua O.PlaceBossLoot fallback
    ["Boss tracker window"] = { "CENTER", "CENTER", 280, 0, get = function() return bossWin end },   -- Core/ZoneOrb.lua O.SetBossWin
    ["Gamepad warning card"] = { "CENTER", "CENTER", 0, 40, get = gamepadCard },   -- Core/Core.lua BuildGpWarn
    ["DF_NS.ClassCombatUI.copy"] = { "CENTER", "CENTER", 0, 0, get = classCopyBox },   -- DungeonsForeverClass/Core/ClassCombatUI.lua
    DFExploreRouteTracker = { "TOP", "TOP", 0, -140 },                             -- DungeonsForeverExplore/Core/ExploreMap.lua
    DungeonsForeverFeeForm = { "CENTER", "CENTER", 0, 60 },                        -- DungeonsForeverProf/Core/ProfessionUI.lua
    DungeonsForeverBudgetForm = { "CENTER", "CENTER", 0, 60 },                     -- DungeonsForeverProf/Core/ProfessionUI.lua
    DFProfFollowHUD = { "CENTER", "CENTER", 340, 60 },                             -- DungeonsForeverProf/Core/ProfFollow.lua
    DungeonsForeverSpellRankFrame = { "CENTER", "CENTER", 0, 40 },                 -- DungeonsForeverSpell/Core/SpellRankUI.lua BuildWin
    DungeonsForeverSpellRankCard = { "TOP", "TOP", 0, -180, refit = true },        -- DungeonsForeverSpell/Core/SpellRankUI.lua
})
local bridge = {}

-- In 2.2.42 both right-click close and left-click restore hide the mini map after saving its
-- rounded coordinates. A drag leaves the mini map shown.
local watchedMini
local function watchMiniClicks()
    local mini, shell = _G.DungeonsForeverMapMini, _G.DungeonsForeverMapMiniShell
    if not mini or mini == watchedMini or not shell or not mini.HookScript or mini:GetParent() ~= shell then return end
    local store, pressed, left, top
    mini:HookScript("OnMouseDown", function(_, button)
        store = nil
        local db = _G.DungeonsForeverDB
        local dungeon = type(db) == "table" and db.dungeon
        if type(dungeon) ~= "table" or dungeon.miniPos ~= nil then return end
        local held = fitter.moved[shell]
        if not held or (button ~= "LeftButton" and button ~= "RightButton") then return end
        local x, y = shell:GetLeft(), shell:GetTop()
        if type(x) ~= "number" or type(y) ~= "number" then return end
        -- The provider already called StartMoving on left mouse-down. It can change the anchor
        -- tuple immediately. Compare the physical location with our last TOPLEFT offset instead.
        local scale = shell:GetEffectiveScale()
        if not (scale > 0) then return end
        local factor = UIParent:GetEffectiveScale() / scale
        local expectedX = UIParent:GetLeft() * factor + held[1]
        local expectedY = UIParent:GetTop() * factor + held[2]
        left, top = math.floor(x + 0.5), math.floor(y + 0.5)
        if left ~= math.floor(expectedX + 0.5) or top ~= math.floor(expectedY + 0.5) then return end
        store, pressed = dungeon, button
    end)
    mini:HookScript("OnMouseUp", function(_, button)
        local pos = store and store.miniPos
        if button == pressed and not mini:IsShown() and type(pos) == "table" and pos[1] == left and pos[2] == top then
            store.miniPos = nil
        end
        store = nil
    end)
    watchedMini = mini
end

-- These windows are constructed inside Open (or SetBossWin). Their first OnShow precedes
-- discovery by the normal refresh, so fit at the return of each public opener. The settings
-- button opens the abbreviation window through a file-local function (Core/SettingsUI.lua
-- H.OpenScrollAbbr); from there its first show is fitted by the next refresh.
local function discoverWindows()
    local df = _G.DF_NS
    if type(df) ~= "table" then return end
    Shared.HookOnce(df, "Open", "DungeonsForever:Main", function()
        fitter:Watch("DungeonsForever_MainFrame")
    end)
    if type(df.SettingsWindow) == "table" then
        Shared.HookOnce(df.SettingsWindow, "Open", "DungeonsForever:Settings", function()
            fitter:Watch("DungeonsForeverSettingsFrame")
        end)
    end
    if type(df.ZoneHintList) == "table" then
        Shared.HookOnce(df.ZoneHintList, "Open", "DungeonsForever:List", function()
            fitter:Watch("DFZoneHintListPanel")
        end)
    end
    if type(df.ScrollAbbrUI) == "table" then
        Shared.HookOnce(df.ScrollAbbrUI, "Open", "DungeonsForever:ScrollAbbr", function()
            fitter:Watch("DungeonsForeverScrollAbbrFrame")
        end)
    end
    local orb = df.ZoneOrb
    if type(orb) == "table" then
        Shared.HookOnce(orb, "SetBossWin", "DungeonsForever:BossWin", function()
            if orb.__bossWinOn ~= true or type(orb.EnsureBossWin) ~= "function" then return end
            local frame = orb.EnsureBossWin()
            if type(frame) == "table" and type(frame.GetPoint) == "function" then bossWin = frame end
            fitter:Watch("Boss tracker window")
        end)
    end
end

function bridge:Refresh(reason)
    API.CallBridgeFeature("DungeonsForever", "windows", discoverWindows)
    fitter:Refresh()
    watchMiniClicks()
end

function bridge:GetDiagnostics()
    return Shared.Describe("DungeonsForeverAnchors", fitter)
end

Shared.Start("DungeonsForever", bridge, fitter,
    { "DungeonsForeverClass", "DungeonsForeverExplore", "DungeonsForeverProf", "DungeonsForeverSpell" })
