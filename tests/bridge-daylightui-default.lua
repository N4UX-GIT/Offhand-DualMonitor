-- Replay DaylightUI 3.0.2 / Forever 71542. The 2530x1353 single-window
-- measurements use UIParent 2243.902x1200 at 64% scale. In particular the
-- saved chat, tooltip and bank coordinates are outside the visible panel.
local setup = assert(loadfile("tests/bridge-daylightui-layout.lua"))("daylight-replay")
local width, height = 2243.90234375, 1200
local rect = {left = width, bottom = 0, right = 2 * width, top = height,
    screenWidth = 2 * width + .0001, screenHeight = height + .0001, isSpanned = true}
local window = {}
local genericRoll
function window.Place(f)
    local p = f.Setting("position")
    f:ClearAllPoints()
    if p then
        f:SetPoint(p.at, UIParent, "BOTTOMLEFT", p[1], p[2])
    else
        local d = f.defaultPoint
        f:SetPoint(d[1], UIParent, d[2], d[3], d[4])
    end
end
local bridge, env = setup({gameRect = rect, guardedProfiles = true, before = {function()
    UIParent.width, UIParent.height = rect.screenWidth, rect.screenHeight
    function UIParent:GetEffectiveScale() return .64 end
    local dui = DaylightUI
    dui.DB = { DEFAULT = "DPS/Tank", ActiveName = dui.Profiles.Current }
    dui.GetModule = function(_, name)
        if name == "Bags" then return { ns = { Window = window } } end
    end
    dui.Movers.DefaultSpot = function() end
    dui.Movers.PlaceHandle = function() end
    dui.Movers.DEFAULTS["unitframes.player"] = { -207.78, -303.89 }
    dui.GameMovers.RollSlot = function()
        if genericRoll then return width / 2, -360, 300, 100 end
        return 0, -150, 300, 100
    end
    local activeName
    dui.EditMode.IsActive = function(name) return activeName ~= nil and name == activeName end
    dui.EditMode.UseProfile = function(name) activeName = name; return true end
end}})
local movers = DaylightUI.Movers
local function box(w, h)
    local f = CreateFrame("Frame", nil, UIParent)
    f.width, f.height = w, h
    function f:GetEffectiveScale() return .64 end
    function f:GetCenter()
        local point, _, on, x, y = self:GetPoint()
        if point == "TOPLEFT" then return x + w / 2, y - h / 2 end
        if on == "CENTER" then return x + UIParent.width / 2, y + UIParent.height / 2 end
        return x, y
    end
    return f
end
-- The Offhand bridge rounds its published anchor deltas to tenths.
local function near(a, b) return math.abs(a - b) < .051 end
local function testCorner(key, point, x, y, corner)
    local f = box(200, 80)
    movers.Register(f, key, "", nil)
    f:SetPoint(point, UIParent, "CENTER", x, y)
    env.on.MoverApplied(key)
    env.on.MoverApplied(key)
    local p, owner, on, dx, dy = f:GetPoint()
    if corner then
        assert(p == corner and owner == bridge.area and on == corner and dx == 0 and dy == 0, key)
    else
        assert(p == point and owner == UIParent and on == "CENTER" and dx == x and dy == y, key)
    end
end
env.currentProfile, env.profiles, env.savedLayouts = "DPS/Tank", {"DPS/Tank"}, {}
env.spanned = false
UIParent.width, UIParent.height = width, height
local party = {"TOPLEFT", nil, "LEFT", 70, 177}
movers.Register(box(200, 250), "unitframes.party", "", party)
local function partyDefault() return movers.Get("unitframes.party").default end
assert(type(partyDefault()) == "table" and partyDefault()[2] == nil)
-- UnitFrames/Units.lua writes this on each refresh before it can park
-- the native player, cast and swing frames.
partyDefault()[5] = 176
assert(partyDefault()[5] == 176)
assert(movers.DEFAULTS["unitframes.player"][1] == -207.78)
testCorner("chat", "CENTER", -1264.41, -752.41)
testCorner("tooltip", "BOTTOMRIGHT", 1554.87, -994.46)

local function entry(id, index, point, x, y)
    return {system = id, systemIndex = index, isInDefaultPosition = true,
        anchorInfo = {point = point, relativePoint = point, relativeTo = "UIParent", offsetX = x, offsetY = y}}
end
local em, sys = DaylightUI.EditMode, Enum.EditModeSystem
sys.LootFrame, sys.LossOfControl, sys.AuraFrame, sys.UnitFrame = 10, 28, 6, 3
sys.CastBar, sys.CooldownViewer, sys.PersonalResourceDisplay, sys.SwingTimer = 1, 20, 21, 29
Enum.EditModeUnitFrameSystemIndices = {Player = 1, Target = 2, Focus = 3, Pet = 8}
Enum.EditModeCooldownViewerSystemIndices = {Utility = 2, BuffBar = 4}
local presetLoot = entry(10, nil, "TOPLEFT", 16, -116)
em.PresetSystem = function(id) if id == 10 then return presetLoot end end
local function bundled()
    local loot = entry(10, nil, "BOTTOM", 340, 502)
    loot.isInDefaultPosition = false
    return { systems = {loot, entry(28, nil, "CENTER", 0, 0), entry(6, 3, "TOP", 0, -25),
        entry(3, 1, "BOTTOM", -300, 250), entry(21, nil, "BOTTOM", -410, 380),
        entry(20, 4, "BOTTOM", 420, 430), entry(1, nil, "CENTER", 0, 0),
        entry(20, 2, "BOTTOM", 0, 240), entry(29, 1, "BOTTOM", 0, 450), entry(3, 8, "CENTER", 0, 0)} }
end
env.base = bundled()
local loot = em.Base().systems[1]
assert(loot.isInDefaultPosition and loot.anchorInfo.point == "TOPLEFT" and loot.anchorInfo.offsetX == 16)
assert(presetLoot.anchorInfo ~= loot.anchorInfo)

-- Activate from Blizzard Modern with no Daylight layout. Add a copy and
-- preserve the stock profile. The fixture emulates the subsequent reload.
env.spanned = true
UIParent.width, UIParent.height = rect.screenWidth, rect.screenHeight
env.base = bundled()
do
    env.addon.isForever = true
    C_EditMode.GetLayouts = function() return {activeLayout = 1, layouts = {}} end
    local shown, state = true, "skipped"
    DaylightUI.Installer = {State = function() return state end}
    DaylightUI.InstallerUI = {IsShown = function() return shown end}
    assert(not bridge.layoutStale(), "respect a skipped Daylight setup")
    state = "installed"
    env.spanned = false
    assert(not bridge.layoutStale(), "fresh single-screen Modern stays untouched")
    env.spanned = true
    local function settleCheck()
        bridge.Check()
        while #env.timers > 0 do table.remove(env.timers, 1)() end
    end
    settleCheck()
    assert(not env.popup, "never cover the provider's setup guide")
    shown = false
    settleCheck()
    assert(env.popup == "OFFHAND_DAYLIGHTUI_APPLY" and #env.created == 0 and not env.assigned,
        "offer the first spanned copy on Modern after Daylight setup")
    DaylightUI.Installer, DaylightUI.InstallerUI = nil, nil
end
local bagPin = {120, 750, at = "TOPLEFT"}
bridge.DB().windowPins = { ["DPS/Tank"] = {bag = bagPin} }
SlashCmdList.OFFHANDDAYLIGHTUI("apply")
StaticPopupDialogs.OFFHAND_DAYLIGHTUI_APPLY.OnAccept()
assert(env.created[1] == "DPS/Tank Offhand" and env.assigned[2] == env.created[1])
assert(not env.replacedWith and not env.wrote and env.reloads == 1)
assert(bridge.standardProfile() == "DPS/Tank")
env.currentProfile = env.created[1]
assert(bridge.standardProfile() == env.created[1])
local rows = env.installed[1].systems
assert(near(rows[1].anchorInfo.offsetX, width + 16) and rows[1].anchorInfo.offsetY == -116)
assert(presetLoot.anchorInfo.offsetX == 16, "never write the preset")
for index, base in ipairs({0, 0, -300, -410, 420}) do
    local row = rows[index + 1]
    assert(not row.isInDefaultPosition and near(row.anchorInfo.offsetX, width / 2 + base))
end
for i = 7, 10 do assert(rows[i].isInDefaultPosition, "managed children retain their native registration") end
env.addon.isForever = true
local function hasRoots() return env.addon.Bridges:HasRole("hud.modernRoots") end
em.IsActive = function() return false end
assert(not hasRoots())
em.IsActive = function(name) return name == env.created[1] end
assert(hasRoots(), "selected copy requests managed-root fitting")
do
    local db = bridge.DB()
    local original, full = db.rect, "0.0:0.0:1920.0:1080.0:1920.0:1080.0"
    local function pending() return env.addon.Bridges:HasRole("hud.singleResource") end
    assert(not pending(), "a span copy is never a single-display resource source")
    db.rect = full
    assert(not pending(), "never claim an unregistered profile")
    db.profiles[full] = db.profiles[original]
    assert(pending(), "recorded and selected single-display copy")
    local oldViewer = EssentialCooldownViewer
    local function no() return false end
    local x = 0
    EssentialCooldownViewer = {IsForbidden=no, IsProtected=no, GetParent=function() return UIParent end,
        GetNumPoints=function() return 1 end,
        GetPoint=function() return "BOTTOM", UIParent, "BOTTOM", x, 182 end}
    assert(env.addon.Bridges:HasRole("hud.singleCooldown"))
    x = 1
    assert(not env.addon.Bridges:HasRole("hud.singleCooldown"), "honor custom viewer placement")
    EssentialCooldownViewer = oldViewer
    local oldIcons, y = BuffIconCooldownViewer, -299.99997
    BuffIconCooldownViewer = {IsForbidden=no, IsProtected=no, GetParent=function() return UIParent end,
        GetNumPoints=function() return 1 end,
        GetPoint=function() return "CENTER", UIParent, "CENTER", 0, y end}
    assert(env.addon.Bridges:HasRole("hud.singleBuffIcons"))
    y = -301
    assert(not env.addon.Bridges:HasRole("hud.singleBuffIcons"))
    BuffIconCooldownViewer = oldIcons
    db.rect, db.profiles[full] = original, nil
end
local copy = bridge.DB().windowPins[env.currentProfile]
assert(copy.bag ~= bagPin and copy.bag[1] == 120 and copy.bag.at == "TOPLEFT")
assert(near(movers.DEFAULTS["unitframes.player"][1], width / 2 - 207.78))
assert(partyDefault()[2] == bridge.AREA and partyDefault()[4] == 70)
for _, key in ipairs({"unitframes.raid20", "unitframes.raid40", "unitframes.raidPets"}) do
    local spot = {"CENTER", nil, "CENTER", 95, 305}
    movers.Register(box(200, 100), key, "", function() return spot end)
    assert(movers.Get(key).default() == spot, "raid size already follows the translated raid holder")
    local f = movers.Get(key).frame
    f:SetPoint("CENTER", UIParent, "CENTER", 95, 305)
    env.on.MoverApplied(key)
    assert(near(f:GetCenter(), width + 100), "wider spot only needs the five-unit edge clamp")
    spot = {"TOPLEFT", nil, "TOPLEFT", 20, -220}
    assert(movers.Get(key).default()[2] == bridge.AREA)
end
testCorner("chat", "CENTER", -1264.41, -752.41, "BOTTOMLEFT")
testCorner("tooltip", "BOTTOMRIGHT", 1554.87, -994.46, "BOTTOMRIGHT")
testCorner("chat", "CENTER", -800, -752.41)
testCorner("tooltip", "BOTTOMRIGHT", 1554.87, -300)
env.currentProfile = "Custom"
assert(not hasRoots())
env.base = bundled()
assert(em.Base().systems[1].anchorInfo.point == "BOTTOM", "custom Daylight layouts keep their loot anchor")
testCorner("tooltip", "BOTTOMRIGHT", 1554.87, -994.46)
env.currentProfile = env.created[1]
movers.unlocked = true
-- On Forever 71619 the timer is visible with no rect. The talking head
-- has a rect even when parked. Only the unsaved default handles move.
do
    local addon, gm = env.addon, DaylightUI.GameMovers
    local prior, read, saved = addon.isForever, gm.Spot
    gm.Spot = function() return saved end
    addon.isForever = true
    local timer, talking = box(220,30), box(570,155)
    timer.IsVisible = function() return true end
    timer.GetRect = function() end
    talking.IsVisible = function() return false end
    talking:SetPoint("TOPLEFT",UIParent,"TOPLEFT",0,0)
    local function preview(name, f, x, y)
        local h = box(f.width, f.height)
        h:SetPoint("CENTER",UIParent,"CENTER",x,y)
        movers.PlaceHandle({key="game."..name,proxy=true,frame=f,home=function() end},h)
        return h:GetCenter()
    end
    local function breath() return preview("MirrorTimerContainer",timer,0,height/2-115) end
    local function head() return preview("TalkingHeadFrame",talking,285-width,(height-155)/2) end
    assert(near(breath(),width*1.5))
    local x,y=head()
    assert(near(x,width*1.5) and near(y,96+155/2) and select(4,talking:GetPoint())==0)
    saved = 0
    assert(near(breath(),width) and near(head(),285))
    saved = nil
    timer.GetRect = function() return 0,0,220,30 end
    talking.IsVisible = function() return true end
    assert(near(breath(),width) and near(head(),285))
    addon.isForever, gm.Spot = prior, read
end
local alert = box(250, 50)
alert:SetPoint("CENTER", UIParent, "CENTER", 85, -15)
movers.PlaceHandle({proxy = true, key = "game.ChatAlertFrame"}, alert)
assert(near(alert:GetCenter(), width + 125))
-- LootFrame starts 16 units from Mainhand's edge, while its unlock
-- handle is 20 units wider on each side. Adjust only the handle.
local nativeLoot, lootHandle = box(220, 290), box(260, 300)
nativeLoot:SetPoint("TOPLEFT", UIParent, "TOPLEFT", width + 16, -116)
local lootEntry = {proxy = true, key = "game.LootFrame", frame = nativeLoot}
local function placeLootHandle()
    lootHandle:SetPoint("CENTER", UIParent, "BOTTOMLEFT", width + 126, 939)
    movers.PlaceHandle(lootEntry, lootHandle)
    local x, y = lootHandle:GetCenter()
    assert(y == 939 and select(4, nativeLoot:GetPoint()) == width + 16)
    return x
end
assert(near(placeLootHandle(), width + 130))
env.rollSpotSaved = {10, 20}
assert(near(placeLootHandle(), width + 126), "leave a saved loot spot alone")
env.rollSpotSaved, movers.unlocked = nil, false
assert(near(placeLootHandle(), width + 126), "no change while locked")
movers.unlocked = true
local x, y = DaylightUI.GameMovers.RollSlot()
assert(near(x, width / 2) and near(y, -150))
genericRoll = true
x, y = DaylightUI.GameMovers.RollSlot()
assert(near(x, width / 2) and near(y, -150), "the generic core anchor is not a manually saved position")
env.addon.db.groupLootPosition = {x = .75, y = .75}
x, y = DaylightUI.GameMovers.RollSlot()
assert(near(x, width * .75) and near(y, 300))

local function bag(kind, w, h, sx, sy)
    local f, key = box(w, h), "bags." .. kind
    local pos = {sx, sy, at = "TOPLEFT"}
    f.kind = kind
    f.Setting = function() return pos end
    f.Set = function(_, value) pos = value end
    f.defaultPoint = {"LEFT", "LEFT", 24, 60}
    movers.Register(f, key, "", nil, {proxy = true})
    window.Place(f)
    local handle = box(w, h)
    handle:SetPoint("CENTER", UIParent, "BOTTOMLEFT", sx + w / 2, sy - h / 2)
    movers.PlaceHandle({frame = f, key = key, proxy = true}, handle)
    local cx, cy = f:GetCenter()
    local hx, hy = handle:GetCenter()
    assert(near(cx, width + math.min(sx + w / 2, width - w / 2)) and near(cy, math.max(sy - h / 2, h / 2)))
    assert(near(hx, cx) and near(hy, cy) and pos[1] == sx and pos[2] == sy)
    f.Set("position", {120, 750, at = "TOPLEFT"})
    window.Place(f)
    assert(near(f:GetCenter(), 120 + w / 2), "keep explicitly parked workspace bag")
    f.Set("position", nil)
    window.Place(f)
    assert(select(2, f:GetPoint()) == bridge.area, "reset back to Mainhand")
end
bag("bag", 429, 582, 738.46, 577.26)
bag("bank", 540, 144, 1951.95, 907.28)
assert(bridge.DB().windowPins["DPS/Tank"].bag == bagPin)
env.spanned = false
UIParent.width, UIParent.height = width, height
assert(not hasRoots() and partyDefault()[2] == nil and partyDefault()[5] == 176 and party[2] == nil)
testCorner("chat", "CENTER", -1264.41, -752.41)
-- Daylight reports a successful OnLayoutAdded while the spanned row
-- remains active. Re-select by name only after the new slot is assigned,
-- and confirm again after delayed native selection events.
do
    local ns, mock = setup({guardedProfiles = true})
    local mode, origin = DaylightUI.EditMode, "Main Offhand"
    local selected, selections, refuse = origin, 0, false
    mode.IsActive = function(name) return selected == (name or mock.currentProfile) end
    mode.AnyActive = function() return true end
    mode.UseProfile = function(name)
        selections = selections + 1
        if selections == 1 then assert(mock.chosen == name, "slot assigned before native correction") end
        if not refuse then selected = name end
        return true
    end
    C_EditMode.OnLayoutAdded = function() end
    local function apply()
        SlashCmdList.OFFHANDDAYLIGHTUI("apply")
        StaticPopupDialogs.OFFHAND_DAYLIGHTUI_APPLY.OnAccept()
    end
    local function settle()
        local count = 0
        while #mock.timers > 0 do
            count = count + 1
            assert(count < 10, "bounded selection checks")
            table.remove(mock.timers, 1)()
        end
    end
    mock.currentProfile, mock.profiles = origin, {"Main", origin}
    mock.savedLayouts[origin] = true
    local split = ns.signature()
    local db = ns.DB()
    db.profiles, db.rect = {[split] = {Main = origin}}, split
    mock.spanned, mock.base = false, {systems = {}}
    UIParent.width, UIParent.height = 2243.902, 1200
    local full = ns.signature()
    apply()
    assert(mock.reloads == 0 and selected == "Main Offhand 2" and mock.chosen == selected)
    selected = origin -- OnLayoutAdded finished with the previous row still active.
    apply() -- double-click while awaiting confirmation
    settle()
    assert(mock.reloads == 1 and selections == 2 and selected == "Main Offhand 2" and #mock.created == 1)
    assert(db.rect == full and db.profiles[full].Main == selected)

    mock.currentProfile = mock.chosen
    mock.ours = {main = {anchorInfo = {point = "BOTTOM", relativePoint = "BOTTOM",
        relativeTo = "UIParent", offsetX = 0, offsetY = 26}}}
    selected = origin
    assert(ns.layoutStale(), "known Daylight copy with a mismatched active native row")
    apply()
    settle()
    assert(selected == mock.chosen and #mock.created == 1 and mock.reloads == 2)
    UIParent.width = 2244.0
    assert(ns.signature() ~= full and not ns.layoutStale(), "a maximized full-window layout still fits")
    apply()
    assert(#mock.created == 1 and mock.reloads == 2, "reuse an equivalent single-screen copy")
    assert(not ns.sameArea(split, full) and not ns.sameArea("0.0:0.0:800.0:600.0:800.0:1200.0", full))

    -- First settled check is quiet. A later actual span change must be
    -- detected without waiting for another PLAYER_ENTERING_WORLD.
    ns.inWorld, mock.popup = true, nil
    ns.RefreshLayout()
    settle()
    assert(not mock.popup)
    mock.spanned = true
    ns.RefreshLayout()
    settle()
    assert(mock.popup == "OFFHAND_DAYLIGHTUI_APPLY")
    mock.popup = nil
    ns.RefreshLayout()
    settle()
    assert(not mock.popup, "no repeated prompt for settled geometry")

    -- A provider returning success while refusing activation must not
    -- cause a reload or leave the wrong profile assigned.
    refuse = true
    local previous = selected
    apply()
    settle()
    assert(mock.chosen == previous and mock.reloads == 2 and db.rect == full)
    refuse = false

    -- After leaving a different suite on Forever the native selection
    -- can be Modern, while Daylight still has its single-screen copy.
    local registry = mock.addon.Bridges
    selected = nil
    mode.AnyActive = function() return false end
    local native = 1
    C_EditMode.GetLayouts = function() return {activeLayout = native, layouts = {}} end
    assert(not registry:HasRole("hud.layoutSignature") and not ns.layoutStale(), "Forever only")
    mock.addon.isForever = true
    assert(registry:FirstRoleOwner("hud.layoutSignature") == "DaylightUI")
    assert(registry:LayoutSuite("DaylightUI") == "DaylightUI" and not registry:HasRole("hud.modernRoots"))
    assert(ns.layoutStale(), "Modern with a recorded Daylight copy should offer alignment")
    native = 7
    assert(not ns.layoutStale(), "preserve unrelated custom layout")
    native = 1
    DaylightUI.DB = {PadUI = function() return true end}
    assert(not ns.layoutStale(), "skip Modern fallback for controllers")
    DaylightUI.DB = {Pick = function() return mock.chosen end}
    mock.currentProfile = "Main"
    assert(not ns.layoutStale(), "no automatic claim of an original profile")
    mock.currentProfile = previous
    mock.spanned, mock.popup = false, nil
    db.dismissedRect = full
    ns.RefreshLayout()
    settle()
    assert(not mock.popup, "honor Keep current when returning to the same area")
    mock.spanned = true
    ns.RefreshLayout()
    settle()
    assert(mock.popup == "OFFHAND_DAYLIGHTUI_APPLY")
    mock.addon.GetReloadUIFunction, ReloadUI = function() return function() mock.reloads = mock.reloads + 1 end end, nil
    apply()
    assert(mock.reloads == 3 and #mock.timers == 0, "verified reuse must reload during the Apply click")
    assert(mock.currentProfile == previous and mock.chosen == origin, "Current remains cached until reload")
    settle()
    assert(selected == origin and mock.chosen == origin and mock.reloads == 3)
end
-- Forever 71542 day47: IDs 4 to 8 fill the five account slots.
-- ID 7 is the Healer original, ID 8 its recorded right-hand span copy.
do
    local ns, mock = setup({guardedProfiles = true})
    local mode, db = DaylightUI.EditMode, ns.DB()
    local base, copy = "Healer", "Healer Offhand"
    local selected = copy
    mock.addon.isForever, mock.maxLayouts = true, 5
    mock.currentProfile = copy
    mock.profiles = {"DPS/Tank", "DPS/Tank Offhand", "DPS/Tank Offhand 2", base, copy}
    for i, name in ipairs(mock.profiles) do
        mock.layouts = mock.layouts or {}
        mock.layouts[i] = {layoutType = 1, layoutName = "DaylightUI - " .. name}
        mock.savedLayouts[name] = true
    end
    local split = ns.signature()
    db.profiles, db.rect = {[split] = {[base] = copy}}, split
    mock.spanned = false
    local single = ns.signature()
    DaylightUI.DB = {DEFAULT = "DPS/Tank", ActiveName = DaylightUI.Profiles.Current}
    DaylightUI.Profiles.PRESET_POSITIONS = {Healer = {}}
    Enum.EditModeSystem.RaidWarning = 17
    local function anchor(system, index, point, x, y)
        return {system = system, systemIndex = index, anchorInfo = {point = point,
            relativePoint = point, relativeTo = "UIParent", offsetX = x, offsetY = y}}
    end
    local function stock()
        return {anchor(0, 1, "BOTTOM", 0, 26), anchor(0, 2, "BOTTOM", 0, 59.5),
            anchor(17, nil, "TOP", 0, -100)}
    end
    local row = mock.layouts[4]
    row.systems = stock()
    mode.FindSystem = function(layout, sys, idx)
        for _, entry in ipairs(layout.systems) do
            if entry.system == sys and entry.systemIndex == idx then return entry end
        end
    end
    mode.Name = function(name) return "DaylightUI - " .. name end
    mode.BASE = "provider stock"
    mode.FromText = function(text) assert(text == mode.BASE); return {systems = stock()} end
    mode.Ours = function(name) if (name or mock.currentProfile) == base then return row end end
    mode.IsActive = function(name) return selected == (name or mock.currentProfile) end
    mode.UseProfile = function(name) selected = name; return true end
    local function apply()
        SlashCmdList.OFFHANDDAYLIGHTUI("apply")
        StaticPopupDialogs.OFFHAND_DAYLIGHTUI_APPLY.OnAccept()
        assert(#mock.created == 0 and not mock.installed and not mock.wrote and not mock.replacedWith)
    end
    local function decline()
        apply()
        assert(selected == copy and not mock.chosen and mock.reloads == 0)
        assert(db.rect == split and mock.chat[#mock.chat]:find("no room", 1, true))
    end
    row.systems[1].anchorInfo.offsetX = 1066.7
    decline()
    row.systems = stock()
    row.systems[2].anchorInfo.offsetX = 55
    decline()
    row.systems = stock()
    row.systems[3].anchorInfo.offsetY = -1300 -- bottom span with identical main bars
    decline()
    row.systems = stock()
    row.layoutType = 2
    mock.layouts[6] = {layoutType = 1}
    decline()
    row.layoutType, mock.layouts[6] = 1, nil
    db.profiles[split][base] = nil
    decline()
    db.profiles[split][base] = copy
    mock.addon.isForever = false
    decline()
    mock.addon.isForever = true
    DaylightUI.DB.PadUI = function() return true end
    decline()
    DaylightUI.DB.PadUI = nil
    apply()
    assert(mock.reloads == 1 and selected == base and mock.chosen == base)
    assert(db.rect == single and not db.profiles[single] and db.profiles[split][base] == copy)
    mock.currentProfile, db.rect = base, split
    apply()
    assert(mock.reloads == 1 and db.rect == single and not ns.layoutStale())
    -- An existing single-screen copy must still take priority.
    local other = "Healer Offhand 2"
    mock.currentProfile, mock.chosen, selected = copy, copy, copy
    mock.profiles[3], mock.savedLayouts[other] = other, true
    db.profiles[single] = {[base] = other}
    apply()
    assert(mock.reloads == 2 and selected == other and mock.chosen == other)
end
-- Wizard step 5 must own the only confirmation. Starting it after
-- Daylight's timer was queued or its popup was shown is equivalent.
do
    local ns, mock = setup({guardedProfiles = true, gameRect = rect, before = {function()
        local original = GetLocale
        GetLocale = function() return "frFR" end
        Offhand.L = {}
        assert(loadfile("Locales/frFR.lua"))("Offhand", Offhand)
        GetLocale = original
    end}})
    local addon, mode = mock.addon, DaylightUI.EditMode
    addon.isForever = true
    local wizard = addon.Bridges:GetRoleEntry("hud.layoutSignature", "DaylightUI").wizard
    assert(wizard and wizard.title and wizard.help and wizard.finish and wizard.apply)
    assert(wizard.title == addon.L.DAYLIGHT_WIZARD_TITLE and wizard.help == addon.L.DAYLIGHT_WIZARD_HELP
        and wizard.finish == addon.L.DAYLIGHT_WIZARD_FINISH and wizard.help:find(wizard.finish, 1, true),
        "Bridges/DaylightUI/Placement.lua must use the localized wizard instructions and button together")
    local setupOpen, active, installer, approved = false, nil, false, true
    local base, copy = "DPS/Tank", "DPS/Tank Offhand"
    local notifications, expectedReload = 0, true
    local reloadCard
    function addon:ShowPopup(key, name)
        assert(key == "OFFHAND_DAYLIGHTUI_HUD_RELOAD" and name == copy)
        reloadCard = assert(StaticPopupDialogs[key])
        assert(reloadCard.offhandSetupPopup and reloadCard.offhandAcceptBeforeHide and reloadCard.OnAccept)
        return reloadCard
    end
    local function ready(name, needsReload)
        assert(name == copy and needsReload == expectedReload)
        assert(active == name and DaylightUI.Profiles.Chosen(mock.slot) == name)
        notifications = notifications + 1
        return approved
    end
    mock.currentProfile, mock.profiles, mock.savedLayouts, mock.base = base, {base}, {}, {systems = {}}
    addon.API.IsHUDSetupOpen = function() return setupOpen end
    DaylightUI.DB = {DEFAULT = base, Pick = function() return mock.chosen or mock.currentProfile end}
    DaylightUI.Installer = {State = function() return "installed" end}
    DaylightUI.InstallerUI = {IsShown = function() return installer end}
    mode.IsActive = function(name) return active == (name or mock.currentProfile) end
    mode.UseProfile = function(name) active = name; return true end
    C_EditMode.GetLayouts = function() return {activeLayout = 1, layouts = {}} end
    C_EditMode.OnLayoutAdded = function() end
    local function settle()
        while #mock.timers > 0 do table.remove(mock.timers, 1)() end
    end
    local oldVisible, oldHide = StaticPopup_Visible, StaticPopup_Hide
    StaticPopup_Visible = function(key) return mock.popup == key end
    StaticPopup_Hide = function(key) assert(mock.popup == key); mock.popup = nil end
    ns.Check()
    table.remove(mock.timers, 1)()
    setupOpen = true
    settle()
    assert(not mock.popup, "the wizard appeared during the final settle delay")
    setupOpen = false
    ns.Check()
    settle()
    assert(mock.popup == "OFFHAND_DAYLIGHTUI_APPLY", "later alignment still available after cancelling")
    setupOpen = true
    ns.Check()
    assert(not mock.popup and #mock.timers == 0, "no standalone popup over the wizard")
    StaticPopup_Visible, StaticPopup_Hide = oldVisible, oldHide
    installer = true
    assert(not wizard.apply(ready))
    installer, mock.combat = false, true
    assert(not wizard.apply(ready))
    mock.combat, mock.installResult = false, true
    assert(#mock.created == 0)
    assert(wizard.apply(ready))
    assert(not wizard.apply(ready) and notifications == 0 and mock.reloads == 0)
    settle()
    assert(notifications == 1 and mock.reloads == 0 and #mock.created == 1)
    assert(reloadCard, "Forever cannot reload from a deferred layout confirmation")
    reloadCard.OnAccept()
    assert(mock.reloads == 1)
    reloadCard = nil
    assert(not mock.popup and not mock.replacedWith and not mock.wrote and ns.DB().rect == ns.signature())
    -- Post-reload setup can proceed immediately. Reactivating this
    -- profile on Modern should re-select its own account layout.
    mock.currentProfile, mock.ours, expectedReload = copy, {systems = {}}, false
    assert(wizard.apply(ready) and notifications == 2 and mock.reloads == 1)
    assert(not reloadCard, "already aligned")
    active, expectedReload = nil, true
    assert(wizard.apply(ready) and notifications == 3 and mock.reloads == 1)
    reloadCard.OnAccept()
    assert(mock.reloads == 2)
    assert(#mock.created == 1 and #mock.timers == 0)
    -- If the wizard is cancelled while waiting for the provider, its
    -- completion check must be allowed to decline the pending reload.
    mock.spanned, copy, approved = false, "DPS/Tank Offhand 2", false
    local oldRect = ns.DB().rect
    assert(wizard.apply(ready))
    settle()
    assert(notifications == 4 and mock.reloads == 2 and ns.DB().rect == oldRect)
    -- Restore then span again, selecting two existing copies. The profile
    -- reported by Current() stays on the single-screen copy until reload.
    mock.currentProfile = copy
    copy, mock.spanned, approved, reloadCard = "DPS/Tank Offhand", true, true, nil
    mode.AnyActive = function() return true end
    assert(wizard.apply(ready) and notifications == 5 and mock.reloads == 2)
    assert(reloadCard and mock.currentProfile ~= copy and ns.layoutStale())
    setupOpen = false
    ns.Check()
    settle()
    assert(not mock.popup, "no stale standalone offer while waiting for the wizard reload")
    reloadCard.OnAccept()
    assert(mock.reloads == 3)
    mock.spanned = false
    reloadCard.OnAccept()
    ns.Check()
    settle()
    assert(mock.reloads == 3 and mock.popup == "OFFHAND_DAYLIGHTUI_APPLY",
        "a changed geometry invalidates the old reload and permits the next offer")
end
-- A healthy span can be adopted as the preferred native layout. On
-- Restore Window its owner already offers a replacement for this screen.
do
    local ns, mock = setup({guardedProfiles = true, gameRect = rect})
    local addon, name = mock.addon, "DPS/Tank Offhand 3"
    local row = {layoutType = Enum.EditModeLayoutType.Account, layoutName = "DaylightUI - " .. name}
    local data = {activeLayout = 7, layouts = {{}, {}, {}, row}}
    local metrics = {isSpanned = true, topologyStatus = "READY", companionTopology = true}
    local prompts, hidden, selected = 0, 0, 0
    C_EditMode.GetLayouts = function() return data end
    C_EditMode.SetActiveLayout = function() selected = selected + 1 end
    mock.currentProfile, mock.ours = name, {systems = {}}
    DaylightUI.EditMode.IsActive = function() return mock.currentProfile == name end
    local split = ns.signature()
    ns.DB().profiles, ns.DB().rect = {[split] = {["DPS/Tank"] = name}}, split
    OffhandCharDB = {}
    addon.isForever, addon.HUD = true, {}
    addon.Viewport = {GetMetrics = function() return metrics end}
    addon.HUDCompatibility = {
        UsesNativeGamepadInterface = function() return false end,
        UsesForeverEditMode = function() return true end,
    }
    function addon:GetForeverLayoutKeys() return "preferredName", "preferredID" end
    function addon:ShowForeverLayoutRecoveryPrompt() prompts = prompts + 1 end
    function addon:HideForeverLayoutRecoveryPrompt() hidden = hidden + 1 end
    assert(loadfile("Core/HUDRecovery.lua"))("Offhand", addon)
    addon.HUDRecovery.Install(addon.HUD)
    local function restore()
        addon.HUD:UpdateForeverRecoveryLayout(metrics)
        ns.Check()
        while #mock.timers > 0 do table.remove(mock.timers, 1)() end
    end
    addon.HUD:UpdateForeverRecoveryLayout(metrics)
    assert(OffhandCharDB.preferredName == row.layoutName and OffhandCharDB.preferredID == 7)
    mock.spanned, metrics.isSpanned, metrics.topologyStatus = false, false, "MISMATCH"
    restore()
    assert(mock.popup == "OFFHAND_DAYLIGHTUI_APPLY" and prompts == 0 and not OffhandCharDB.foreverEditModeRecovery)
    -- A fallback from the previous version must be retired even if its
    -- cached prompt survived. A stale button cannot select Modern.
    addon.HUD.foreverRecoveryPromptShown = "fallback"
    OffhandCharDB.foreverEditModeRecovery = {
        restoreLayoutID = 7, restoreLayoutName = row.layoutName, fallbackLayoutID = 1, fallbackLayoutName = "Modern"}
    addon.HUD:ApplyForeverRecoveryChoice("fallback")
    restore()
    assert(selected == 0, "never select Modern over an active provider")
    assert(hidden == 1 and not addon.HUD.foreverRecoveryPromptShown and not OffhandCharDB.foreverEditModeRecovery)
    assert(OffhandCharDB.preferredName == row.layoutName and OffhandCharDB.preferredID == 7)
    -- Having the addon loaded is insufficient. A manually named layout
    -- still goes through Forever's own eight-second recovery check.
    ns.DB().profiles = {}
    restore()
    assert(prompts == 1 and OffhandCharDB.foreverEditModeRecovery)
end
do
    local _, mock = setup({noDaylightUI = true})
    local addon = mock.addon
    local entry = addon.Bridges:GetRoleEntry("hud.layoutSignature", "DaylightUI")
    local row = {layoutType = Enum.EditModeLayoutType.Account, layoutName = "DaylightUI - DPS/Tank Offhand 2"}
    local function known() return entry.ownsInactiveLayout(row) end
    addon.isForever, mock.loaded.DaylightUI = true, nil
    assert(not known(), "an Offhand suffix does not prove ownership")
    addon.API.GetBridgeStorage("DaylightUI").profiles = {
        span = {["DPS/Tank"] = "DPS/Tank Offhand"}, single = {["DPS/Tank"] = "DPS/Tank Offhand 2"}}
    assert(known(), "managed single copy survives profile reset")
    row.layoutName = "DaylightUI DPSTank Offhand"
    assert(known(), "plain alias for the managed span")
    mock.loaded.DaylightUI = true
    assert(not known(), "an enabled provider handles its own selection")
    mock.loaded.DaylightUI, addon.isForever = nil, false
    assert(not known(), "Forever only")
    addon.isForever, row.layoutType = true, 2
    assert(not known(), "ignore a matching character layout")
    row.layoutType = Enum.EditModeLayoutType.Account
    for _, name in ipairs({"DaylightUI - DPS/Tank", "DaylightUI - DPS/Tank Offhand 3", "My Offhand"}) do
        row.layoutName = name
        assert(not known(), "unrecorded layouts remain untouched")
    end
    assert(#mock.frames == 0 and #addon.Bridges:List() == 0)

    -- On the next login, a disabled suite's copy is still assigned in
    -- Blizzard Edit Mode. Only a fresh confirmation may select Modern.
    local metrics = {isSpanned = false, topologyStatus = "READY"}
    local data = {activeLayout = 6, layouts = {{}, {}, row}}
    local offer, count, selected, hidden, controller = nil, 0, 0, 0, false
    C_EditMode.GetLayouts = function() return data end
    C_EditMode.SetActiveLayout = function(id)
        assert(id == 1)
        selected, data.activeLayout = selected + 1, id
    end
    OffhandCharDB = {}
    addon.HUD, addon.Viewport = {}, {GetMetrics = function() return metrics end}
    addon.HUDCompatibility = {
        UsesControllerInterface = function() return controller end,
        UsesNativeGamepadInterface = function() return false end,
        UsesForeverEditMode = function() return true end,
    }
    function addon:GetForeverLayoutKeys() return "preferredName", "preferredID" end
    function addon:ShowForeverLayoutRecoveryPrompt(kind, name, fallback, _, session)
        assert(kind == "fallback" and name == row.layoutName and fallback == "Modern" and session.inactive)
        offer, count = {session = session}, count + 1
    end
    function addon:HideForeverLayoutRecoveryPrompt() hidden = hidden + 1 end
    assert(loadfile("Core/HUDRecovery.lua"))("Offhand", addon)
    addon.HUDRecovery.Install(addon.HUD)
    local function check() addon.HUD:UpdateForeverRecoveryLayout(metrics) end
    local function click(approval) addon.HUD:ApplyForeverRecoveryChoice("fallback", approval or offer) end
    check()
    assert(count == 0, "a manual layout stays selected without a prompt")
    row.layoutName = "DaylightUI - DPS/Tank Offhand 2"
    controller = true
    check()
    controller = false
    assert(count == 0)
    check()
    check()
    assert(count == 1 and selected == 0 and not OffhandCharDB.foreverEditModeRecovery)
    local expired = offer
    addon.HUD:CancelForeverRecoveryChoice("fallback", offer)
    check()
    click(expired)
    assert(count == 1 and selected == 0, "Keep Current Layout suppresses the repeated offer")
    data.activeLayout = 1
    check()
    data.activeLayout = 6
    check()
    click(expired)
    assert(count == 2 and selected == 0, "a previous card cannot act on a later offer")
    data.activeLayout = 4
    click()
    assert(selected == 0, "respect a layout switch during the prompt")
    data.activeLayout = 6
    check()
    mock.loaded.DaylightUI = true
    click()
    assert(selected == 0, "re-check ownership before selecting Modern")
    mock.loaded.DaylightUI = nil
    check()
    metrics.isSpanned = true
    check()
    click()
    assert(hidden == 1 and selected == 0, "the single-window offer expires on a span")
    metrics.isSpanned = false
    check()
    click()
    assert(selected == 1 and data.activeLayout == 1 and not next(OffhandCharDB),
        "Modern is selected on click without saving a restore ticket or changing preferences")
end
-- The same physical Mainhand at a taller combined canvas height can have
-- fewer UI units. Exercise both directions, the narrower Healer fit and
-- the UIParent-relative offsets that are independent of provider scale.
do
    local area = {isSpanned = true}
    local role = "Healer"
    local preset = {
        ["unitframes.player"] = {-351.8, -143.9}, ["unitframes.target"] = {351.8, -143.9},
        ["unitframes.pet"] = {-576.3, -143.9}, ["unitframes.targettarget"] = {304.5, -208.5},
        ["unitframes.party"] = {0, -253}, ["unitframes.raid"] = {0, -253},
    }
    local ns, mock = setup({gameRect = area, guardedProfiles = true, before = {function()
        function UIParent:GetEffectiveScale() return .64 end
        local dui = DaylightUI
        dui.DB = {DEFAULT = "DPS/Tank", ActiveName = function() return role end}
        dui.Profiles.PRESET_POSITIONS = {Healer = preset}
        dui.Profiles.PRESET_SCREEN = {1705.6, 1066}
        dui.Profiles.PRESET_OVER = {Healer = {under = "unitframes.raid", rise = 228,
            keys = {"unitframes.player", "unitframes.target", "unitframes.pet", "unitframes.targettarget"}}}
        dui.Movers.DefaultSpot = function() end
        dui.Movers.DEFAULTS["unitframes.focus"] = {687.78, -176.11}
        dui.Movers.DEFAULTS["buffs.buff"] = {496.11, 543.89}
        dui.GameMovers.RollSlot = function() return 0, -150, 300, 100 end
    end}})
    Enum.EditModeSystem.LossOfControl = 28
    local function mover(key, x, y, anchor)
        local f = box(200, 80)
        DaylightUI.Movers.Register(f, key, "", nil)
        f:SetPoint(anchor or "CENTER", UIParent, "CENTER", x, y)
        mock.on.MoverApplied(key)
        mock.on.MoverApplied(key)
        return f
    end
    -- Movers.Apply replays saved positions against UIParent even if the
    -- stored offset matches a mover's original centre position exactly.
    local function checkOverlay(key, x, y, k)
        local f = box(640, 640)
        function f:GetEffectiveScale() return UIParent:GetEffectiveScale() * k end
        local orig = {"CENTER", nil, "CENTER", x, y}
        DaylightUI.Movers.Register(f, key, "", orig)
        local e = DaylightUI.Movers.Get(key)
        assert(e.default[2] == ns.AREA and not orig[2])
        local function replay(u, v, parent)
            f:ClearAllPoints()
            f:SetPoint("CENTER", UIParent, "CENTER", u/k, v/k)
            mock.on.MoverApplied(key)
            mock.on.MoverApplied(key)
            local _, rel, _, ox, oy = f:GetPoint()
            assert(rel == parent and near(ox*k, u) and near(oy*k, v), key)
        end
        replay(x, y, ns.area)
        replay(x+52, y-35, UIParent) -- manual offset
        mock.combat = true
        replay(x, y, UIParent)
        mock.combat = false
        e.suspended = true
        replay(x, y, UIParent)
        e.suspended = nil
        f.moving = true
        replay(x, y, UIParent)
        f.moving = nil
        function f:IsForbidden() return true end
        replay(x, y, UIParent)
        function f:IsForbidden() return false end
        mock.spanned = false
        replay(x, y, UIParent)
        mock.spanned = true
        assert(not orig[2] and orig[4] == x and orig[5] == y)
    end
    local function span(l, b, w, h, sw, sh)
        local r, t = l + w, b + h
        area.left, area.right, area.bottom, area.top = l, r, b, t
        area.width, area.height, area.screenWidth, area.screenHeight = w, h, sw, sh
        UIParent.width, UIParent.height = sw, sh
        local dx, dy = (l + r - sw) / 2, (b + t - sh) / 2
        for _, name in ipairs({"DPS/Tank", "Healer"}) do
            role = name
            mock.base = {systems = {entry(28, nil, "CENTER", 0, 0)}}
            local center = DaylightUI.EditMode.Base().systems[1].anchorInfo
            assert(near(center.offsetX, dx) and near(center.offsetY, dy))
            local x, y = DaylightUI.GameMovers.RollSlot()
            assert(near(x, dx) and near(y, dy - 150))
            checkOverlay("procs.anchor", 0, 0, 1.2)
            checkOverlay("combattext.hits", -190, 30, .7)
            checkOverlay("combattext.heals", 190, 30, .7)
            checkOverlay("combattext.notes", 0, 210, .7)
            checkOverlay("qol.bgcount", 0, 180, 1)
            checkOverlay("buffs.reminders", 0, 200, .95)
            checkOverlay("welcome", 0, 150, 1)
            local chat = mover("chat", -1264.41, -752.41)
            local tip = mover("tooltip", 1554.87, -994.46, "BOTTOMRIGHT")
            assert(select(2, chat:GetPoint()) == ns.area and select(2, tip:GetPoint()) == ns.area)
            for _, key in ipairs({"unitframes.focus", "buffs.buff"}) do
                local spot = DaylightUI.Movers.DEFAULTS[key]
                local f = mover(key, spot[1], spot[2])
                local ax, ay = f:GetCenter()
                assert(near(ax, math.min(r - 100, sw / 2 + spot[1])), "already translated " .. key)
                assert(near(ay, math.min(t - 40, sh / 2 + spot[2])), "vertical clamp " .. key)
            end
        end
        for key, spot in pairs(preset) do
            local f = mover(key, spot[1], spot[2])
            local _, relative, _, x, y = f:GetPoint()
            local raised = w < 1704.6 and key ~= "unitframes.party" and key ~= "unitframes.raid"
            assert(relative == ns.area and near(x, spot[1] * math.min(1, w / 1705.6)), key)
            assert(near(y, spot[2] + math.max(0, 1066 - h) / 2 + (raised and 118.9 or 0)), key)
        end
        local edit = mover("unitframes.player", dx + 39, dy - 7)
        assert(select(2, edit:GetPoint()) == UIParent and near(select(4, edit:GetPoint()), dx + 39))
        role = "Custom"
        mock.base = {systems = {entry(28, nil, "CENTER", 0, 0)}}
        assert(DaylightUI.EditMode.Base().systems[1].isInDefaultPosition)
    end
    span(0, 0, 2133, 1200, 4266, 1200)
    span(2133, 0, 2133, 1200, 4266, 1200)
    span(0, 262.5, 1200, 675, 1875, 1200)
    span(675, 525, 1200, 675, 1875, 1200)
    span(0, 0, 1200, 675, 1875, 1200)
    span(0, 1200, 2133, 1200, 2133, 2400)
    span(0, 0, 2133, 1200, 2133, 2400)
    mock.addon.isForever, mock.currentProfile, role = true, "Healer", "Healer"
    DaylightUI.Installer = { State = function() return "installed" end }
    DaylightUI.EditMode.IsActive = function() return false end
    C_EditMode.GetLayouts = function() return {activeLayout = 1, layouts = {}} end
    assert(ns.layoutStale(), "offer first Healer alignment when the guide left Modern selected")
    mock.spanned, role = false, "Healer"
    assert(not ns.layoutStale(), "no Healer alignment offer for fresh single-screen Modern")
    local f = mover("unitframes.player", -351.8, -143.9)
    assert(select(2, f:GetPoint()) == UIParent and select(4, f:GetPoint()) == -351.8)
end
print("PASS: DaylightUI 3.0.2 DPS/Tank and Healer projection, unlock, restore, setup, activation and ownership")
