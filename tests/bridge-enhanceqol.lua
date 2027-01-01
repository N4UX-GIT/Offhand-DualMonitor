-- Bridges/EnhanceQoL/Bridge.lua: Enhance QoL's Edit Mode trackers, alerts and anchors follow the
-- game rectangle while they are at Enhance QoL's defaults (also right after Edit Mode re-applies
-- them), the custom chat frame's windows are fitted from their open functions, the AFK screen fills
-- the game rectangle, dragged or attached frames are left alone, and the bridge is inert when not
-- active.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/EnhanceQoL/Bridge.lua"
local ID = "EnhanceQoL"
local FOLDER = "EnhanceQoL"

local function Registered()
    for _, id in ipairs(Client.addon.Bridges:List()) do
        if id == ID then return true end
    end
    return false
end

local function Inert(options, label)
    Client.Reset(options)
    Client.LoadOffhand()
    Client.Load(PATH)
    local frames, timers, tickers, slashes = Client.Counts()
    assert(frames == 0 and timers == 0 and tickers == 0 and slashes == 0,
        label .. ": the bridge must create no frame, timer, ticker or slash command")
    assert(not Registered(), label .. ": the bridge must not register")
end

local function Expect(frame, want, message)
    local got = Client.Point(frame)
    assert(got == want, string.format("%s: expected %s, got %s", message, want, got))
end

-- The mock Enhance QoL: Core/EditMode.lua keeps frames[id] = { frame, defaults } and ApplyLayout
-- puts the stored spot (seeded with the default) back with one anchor on UIParent.
local function NewAddon()
    local editMode = { frames = {}, stored = {} }
    function editMode:RegisterFrame(id, frame, point, x, y)
        self.frames[id] = { frame = frame, defaults = { point = point, x = x, y = y } }
        self.stored[id] = { point = point, x = x, y = y }
        self:ApplyLayout(id)
    end
    function editMode:ApplyLayout(id)
        local data = self.stored[id]
        local frame = self.frames[id].frame
        frame:ClearAllPoints()
        frame:SetPoint(data.point, UIParent, data.point, data.x, data.y)
    end
    EnhanceQoL = { EditMode = editMode, EditModeAnchors = { ui = {} } }
    return EnhanceQoL
end

local function Make(name)
    local frame = Client.Frame(name, UIParent)
    frame:SetSize(200, 40)
    return frame
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Enhance QoL is not loaded
Inert({}, "Enhance QoL not loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { [FOLDER] = true }, toc = 120107 }, "retail client")

-- 4. Active, game on the left half: CENTER, TOP and BOTTOM delta -1280,0;
-- TOPRIGHT delta 2560 - 5120 = -2560,0.
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
local eqol = NewAddon()
local E = eqol.EditMode
local buff = Make("EnhanceQoLCustomBuffFrameAnchor")
local debuff = Make("EnhanceQoLCustomDebuffFrameAnchor")
local tracker = Make("EQOL_ActionTrackerFrame")
local combat = Make("EQOL_CombatText")
local healer = Make("EQOLGroupToolsHealerMana")
local death = Make("EQOLGroupToolsDeathAlert")
local noTarget = Make("EQOLGroupToolsNoTarget")
local lootToast = Make("EnhanceQoL_LootToastAnchor")
local groupLoot = Make("EnhanceQoL_GroupLootAnchor")
local renown = Make("EnhanceQoL_MajorFactionsRenownToastAnchor")
local crosshair = Make("EnhanceQoL_MouseCrosshairFrame")
local durability = Make("EnhanceQoLDurabilityWarningFrame")
local ammo = Make("EQOLlowAmmoReminder")
local outOfCombat = Make("EQOL_ClassBuffReminderOutOfCombatFrame")
local totem = Make(nil)                                        -- Core/TotemVisibility.lua: unnamed
E:RegisterFrame("classBuffReminderOutOfCombat", outOfCombat, "CENTER", 0, 140)
E:RegisterFrame("totemFrameMover", totem, "CENTER", 0, -160)
E:RegisterFrame("buff", buff, "TOPRIGHT", -260, -120)
E:RegisterFrame("debuff", debuff, "TOPRIGHT", -260, -220)
E:RegisterFrame("actionTracker", tracker, "CENTER", 0, -200)
E:RegisterFrame("combatText", combat, "CENTER", 0, 120)
E:RegisterFrame("healerMana", healer, "CENTER", -100, 50)
E:RegisterFrame("deathAlert", death, "CENTER", 0, 200)
E:RegisterFrame("noTarget", noTarget, "CENTER", 0, 25)
E:RegisterFrame("lootToastAnchor", lootToast, "BOTTOM", 0, 240)
E:RegisterFrame("groupLootAnchor", groupLoot, "BOTTOM", 0, 300)
E:RegisterFrame("renownToastAnchor", renown, "TOP", 0, -250)
E:RegisterFrame("crosshair", crosshair, "CENTER", 0, 0)
E:RegisterFrame("durability", durability, "CENTER", 0, 180)
E:RegisterFrame("lowAmmoReminder", ammo, "CENTER", 0, 160)
Client.Load(PATH)
assert(Registered(), "the bridge must register when Enhance QoL is loaded on Forever")
local addons = Client.addon.Bridges:Get(ID).addons
assert(type(addons) == "table" and #addons == 5 and addons[1] == "EnhanceQoLClassBuffReminder"
    and addons[2] == "EnhanceQoLDungeonRaid" and addons[3] == "EnhanceQoLFlightTimer"
    and addons[4] == "EnhanceQoLObjectiveTracker" and addons[5] == "EnhanceQoLChatSocial",
    "the bridge must cover the feature folders its windows come from")
Client.Tick()
Expect(buff, "TOPRIGHT>TOPRIGHT -2820.0,-120.0", "the buff anchor must move off the far monitor")
Expect(debuff, "TOPRIGHT>TOPRIGHT -2820.0,-220.0", "the debuff anchor must move off the far monitor")
Expect(tracker, "CENTER>CENTER -1280.0,-200.0", "the action tracker must move")
Expect(combat, "CENTER>CENTER -1280.0,120.0", "combat text must move")
Expect(healer, "CENTER>CENTER -1380.0,50.0", "the healer mana indicator must move")
Expect(death, "CENTER>CENTER -1280.0,200.0", "the death alert must move")
Expect(noTarget, "CENTER>CENTER -1280.0,25.0", "the no-target indicator must move")
Expect(lootToast, "BOTTOM>BOTTOM -1280.0,240.0", "the loot toast anchor must move")
Expect(groupLoot, "BOTTOM>BOTTOM -1280.0,300.0", "the group loot anchor must move")
Expect(renown, "TOP>TOP -1280.0,-250.0", "the renown toast anchor must move")
Expect(crosshair, "CENTER>CENTER -1280.0,0.0", "the crosshair must move to the centre of the game")
Expect(durability, "CENTER>CENTER -1280.0,180.0", "the durability warning must move")
Expect(ammo, "CENTER>CENTER -1280.0,160.0", "the ammo reminder must move")
Expect(outOfCombat, "CENTER>CENTER -1280.0,140.0", "the out-of-combat class buff reminder must move")
Expect(totem, "CENTER>CENTER -1280.0,-160.0", "the totem frame mover must move through its get spot")
assert(Client.Diagnostics():find("EnhanceQoLEditMode=hooked", 1, true),
    "the Edit Mode hook must be installed, got " .. tostring(Client.Diagnostics()))

-- 8a. Edit Mode re-applies the stored default: the ApplyLayout hook moves it again at once.
E:ApplyLayout("combatText")
Expect(combat, "CENTER>CENTER -1280.0,120.0", "a re-applied default must be moved right after ApplyLayout")
E:ApplyLayout("buff")
Expect(buff, "TOPRIGHT>TOPRIGHT -2820.0,-120.0", "a re-applied buff anchor must be moved right after ApplyLayout")
E:ApplyLayout("totemFrameMover")
Expect(totem, "CENTER>CENTER -1280.0,-160.0", "a re-applied totem frame mover must be moved right after ApplyLayout")

-- 8b. The anchor window is reached through EnhanceQoL.EditModeAnchors.ui.window (a get spot).
local window = Client.Frame(nil, UIParent, { shown = false })
window:SetSize(420, 642)
window:SetPoint("CENTER", UIParent, "CENTER", 300, 0)
eqol.EditModeAnchors.ui.window = window
Client.Tick()
Expect(window, "CENTER>CENTER -980.0,0.0", "the anchor window must move through its get spot")

-- 8d. Feature folders loaded later: the loot method warning
-- (EnhanceQoLDungeonRaid/LootMethodWarning_Camelot.lua syncEnabled), the flight timer
-- (EnhanceQoLFlightTimer/Settings.lua RegisterEditMode), the objective tracker panel
-- (EnhanceQoLObjectiveTracker/Tracker.lua createPanel, InitialLayout) and its unnamed task banner
-- (Categories.lua createTaskBanner, kept as EnhanceQoL.ObjectiveTracker.taskBanner).
local lootWarning = Make("EQOLLootMethodWarning")
E:RegisterFrame("lootMethodWarning", lootWarning, "CENTER", 0, 160)
local flight = Make("EQOLFlightTimerFrame")
E:RegisterFrame("flightTimer", flight, "TOP", 0, -180)
local panel = Make("EQOLObjectiveTrackerPanel")
E:RegisterFrame("objectiveTrackerPanel", panel, "TOPRIGHT", -340, -240)
local banner = Client.Frame(nil, UIParent, { shown = false })
banner:SetSize(128, 128)
banner:SetPoint("TOP", UIParent, "TOP", 0, -170)
eqol.ObjectiveTracker = { taskBanner = banner }
-- Core/AFKScreen.lua getScreen: no parent, SetAllPoints(UIParent), scale = UIParent's.
local afk = Client.Frame("EQOLAFKScreen", nil, { shown = false })
afk:SetAllPoints(UIParent)
Client.Tick()
Expect(lootWarning, "CENTER>CENTER -1280.0,160.0", "the loot method warning must move")
Expect(flight, "TOP>TOP -1280.0,-180.0", "the flight timer must move")
Expect(panel, "TOPRIGHT>TOPRIGHT -2900.0,-240.0", "the objective tracker panel must move off the far monitor")
Expect(banner, "TOP>TOP -1280.0,-170.0", "the task banner must move through its get spot")
Expect(afk, "BOTTOMLEFT>BOTTOMLEFT 0.0,0.0 | TOPRIGHT>BOTTOMLEFT 2560.0,1440.0",
    "the AFK screen must fill the game rectangle")
-- A panel seeded from Blizzard's tracker (Tracker.lua InitialLayout) has other offsets: left alone.
local seeded = Make("EQOLObjectiveTrackerPanel")
E:RegisterFrame("objectiveTrackerPanel", seeded, "TOPRIGHT", -2600, -200)
Client.Tick()
Expect(seeded, "TOPRIGHT>TOPRIGHT -2600.0,-200.0", "a panel seeded from Blizzard's tracker must be left alone")

-- 8e. The custom chat frame (EnhanceQoLChatSocial, LoadOnDemand). ChatFrameEditors.lua:
-- OpenChatSettings creates the window at CENTER, then SnapSettingsWindow makes it absolute from
-- where it is; ChatFrameFeatures.lua: OpenCopyChat (CENTER, unnamed) and OpenDetachedTab
-- (BOTTOMLEFT on UIParent CENTER 24,24 until the tab has a saved place; windows pooled).
local chat = { linkReceiver = Client.Frame(nil, UIParent), detachedPool = {} }
function chat:CreateChatSettings()
    local settings = CreateFrame("Frame", "EQOLChatSettings", UIParent, "BackdropTemplate")
    settings:SetPoint("CENTER")
    self.settingsWindow = settings
end
function chat:SnapSettingsWindow()
    self.snappedFrom = Client.Point(self.settingsWindow)
    self.settingsWindow:ClearAllPoints()
    self.settingsWindow:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 855, 407)
end
function chat:OpenChatSettings()
    if not self.settingsWindow then self:CreateChatSettings() end
    self:SnapSettingsWindow()
    self.settingsWindow:Show()
end
function chat:OpenDetachedTab(tab)
    self.detachedWindows = self.detachedWindows or {}
    local view = self.detachedWindows[tab]
    if not view then
        view = table.remove(self.detachedPool) or CreateFrame("Frame", nil, self.linkReceiver)
        self.detachedWindows[tab] = view
        view:ClearAllPoints()
        local saved = tab.detached
        if saved.x and saved.y then
            view:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", saved.x, saved.y)
        else
            view:SetPoint("BOTTOMLEFT", UIParent, "CENTER", 24, 24)
        end
    end
    view:Show()
end
eqol.ChatFramePrototype = chat
Client.Tick()
chat:OpenChatSettings()
assert(chat.snappedFrom == "CENTER>CENTER -1280.0,0.0",
    "the settings window must be fitted before it is snapped, got " .. tostring(chat.snappedFrom))
Expect(chat.settingsWindow, "BOTTOMLEFT>BOTTOMLEFT 855.0,407.0", "the snapped settings window is Enhance QoL's own")
local copyWindow = Client.Frame(nil, UIParent, { shown = false })
copyWindow:SetSize(570, 335)
copyWindow:SetPoint("CENTER")
chat.copyWindow = copyWindow
Client.Tick()
Expect(copyWindow, "CENTER>CENTER -1280.0,0.0", "the copy chat window must move through its get spot")
local tabA, tabB, tabC = { detached = {} }, { detached = {} }, { detached = { x = 300, y = 500 } }
chat:OpenDetachedTab(tabA)
chat:OpenDetachedTab(tabB)
chat:OpenDetachedTab(tabC)
local detachedA, detachedB, detachedC = chat.detachedWindows[tabA], chat.detachedWindows[tabB], chat.detachedWindows[tabC]
assert(detachedA ~= detachedB, "each detached tab has its own window")
Expect(detachedA, "BOTTOMLEFT>CENTER -1256.0,24.0", "the first detached window must move as it opens")
Expect(detachedB, "BOTTOMLEFT>CENTER -1256.0,24.0", "the second detached window must move as it opens")
Expect(detachedC, "BOTTOMLEFT>BOTTOMLEFT 300.0,500.0", "a detached window with a saved place must be left alone")
local spots = Client.addon.Bridges:Get(ID).defaultAnchors
assert(spots["Detached chat 1"] and spots["Detached chat 2"] and spots["Detached chat 3"]
    and spots["Detached chat 4"] == nil, "one spot per detached window")
chat:OpenDetachedTab(tabA)
Expect(detachedA, "BOTTOMLEFT>CENTER -1256.0,24.0", "re-opening a detached tab keeps its window where it is")

-- 5. A frame created after the bridge loaded is picked up by the next tick
local talents = Make("EQOLunspentTalentReminder")
E:RegisterFrame("talentReminder", talents, "CENTER", 0, 220)
local reload = Make("ReloadUIPopup")
reload:SetPoint("TOP", UIParent, "TOP", 0, -200)
Client.Tick()
Expect(talents, "CENTER>CENTER -1280.0,220.0", "a reminder made later must be moved by the next tick")
Expect(reload, "TOP>TOP -1280.0,-200.0", "the reload prompt must be moved by the next tick")

-- 6. Dragged in Edit Mode, or attached to another frame: left alone. Unspanned puts moved frames back.
E.stored.actionTracker = { point = "CENTER", x = 400, y = -50 }
E:ApplyLayout("actionTracker")
Expect(tracker, "CENTER>CENTER 400.0,-50.0", "a tracker dragged in Edit Mode must be left alone")
combat:ClearAllPoints()
combat:SetPoint("BOTTOM", tracker, "TOP", 0, 4)                -- a dynamic anchor to another frame
Client.Tick()
Expect(combat, "BOTTOM>TOP@EQOL_ActionTrackerFrame 0.0,4.0", "combat text attached to a frame must be left alone")
Client.spanned = false
Client.Tick()
Expect(buff, "TOPRIGHT>TOPRIGHT -260.0,-120.0", "unspanned must put the buff anchor back")
Expect(crosshair, "CENTER>CENTER 0.0,0.0", "unspanned must put the crosshair back")
Expect(totem, "CENTER>CENTER 0.0,-160.0", "unspanned must put the totem frame mover back")
Expect(tracker, "CENTER>CENTER 400.0,-50.0", "unspanned must leave the dragged tracker alone")
Expect(afk, "TOPLEFT>TOPLEFT 0.0,0.0 | BOTTOMRIGHT>BOTTOMRIGHT 0.0,0.0", "unspanned must give the AFK screen UIParent back")
Expect(copyWindow, "CENTER>CENTER 0.0,0.0", "unspanned must put the copy chat window back")

-- 7. The game on the right half: CENTER, TOP and BOTTOM delta 1280,0, TOPRIGHT delta 0
Client.spanned = true
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(buff, "TOPRIGHT>TOPRIGHT -260.0,-120.0", "the buff anchor is already on the right game monitor")
Expect(lootToast, "BOTTOM>BOTTOM 1280.0,240.0", "the loot toast anchor must follow the game to the right half")
Expect(crosshair, "CENTER>CENTER 1280.0,0.0", "the crosshair must follow the game to the right half")
Expect(totem, "CENTER>CENTER 1280.0,-160.0", "the totem frame mover must follow the game to the right half")
Expect(outOfCombat, "CENTER>CENTER 1280.0,140.0", "the out-of-combat reminder must follow the game to the right half")
Expect(flight, "TOP>TOP 1280.0,-180.0", "the flight timer must follow the game to the right half")
Expect(banner, "TOP>TOP 1280.0,-170.0", "the task banner must follow the game to the right half")
Expect(detachedA, "BOTTOMLEFT>CENTER 1304.0,24.0", "a detached window must follow the game to the right half")
Expect(afk, "BOTTOMLEFT>BOTTOMLEFT 2560.0,0.0 | TOPRIGHT>BOTTOMLEFT 5120.0,1440.0",
    "the AFK screen must follow the game to the right half")

-- A totem frame mover dragged in Edit Mode is left alone.
E.stored.totemFrameMover = { point = "CENTER", x = -300, y = -100 }
E:ApplyLayout("totemFrameMover")
Expect(totem, "CENTER>CENTER -300.0,-100.0", "a totem frame mover dragged in Edit Mode must be left alone")

-- 8c. Without the Edit Mode table nothing is hooked and nothing errors.
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
EnhanceQoL = nil
local late = Make("EQOL_CombatText")
late:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
Client.Load(PATH)
Client.Tick()
Expect(late, "CENTER>CENTER -1280.0,120.0", "named frames are fitted without the Edit Mode table")
assert(Client.Diagnostics():find("EnhanceQoLEditMode=-", 1, true), "no hook without the Edit Mode table")
NewAddon()
Client.Tick()
assert(Client.Diagnostics():find("EnhanceQoLEditMode=hooked", 1, true), "the hook must go in once the table exists")

-- 9. Diagnostics and errors
local diag = Client.Diagnostics()
assert(type(diag) == "string" and diag:find("EnhanceQoLAnchors=1/24", 1, true)
    and diag:find("EnhanceQoLAFKScreen=- EnhanceQoLFills=0", 1, true),
    "diagnostics must show EnhanceQoLAnchors and the AFK screen, got " .. tostring(diag))
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: EnhanceQoL bridge (inert load, Edit Mode frame fit, ApplyLayout hook, get spots, AFK screen, chat windows, dragged/attached frames, right half)")
