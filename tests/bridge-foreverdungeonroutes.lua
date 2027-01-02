-- Bridges/ForeverDungeonRoutes/Bridge.lua: inert loads, the six windows moved from their
-- default spots onto the game rectangle, the route window standing in for the world map on the
-- Offhand monitor inside a dungeon (placement, the map hidden and given back, the map key,
-- reloads, combat, dragged windows), Escape, the setting and the stand-down cases, an older
-- vendor without Window:GetFrame, and remembered rectangles that must not be used.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/ForeverDungeonRoutes/Bridge.lua"
local ID = "ForeverDungeonRoutes"
local FRAME = "ForeverDungeonRoutesFrame"
local CHAR = "Kintrok-Forever"
local CLICK = "CLICK OffhandDungeonRoutesMapKey:LeftButton"

local function Expect(frame, want, message)
    local got = Client.Point(frame)
    assert(got == want, string.format("%s: expected %s, got %s", message, want, got))
end

local function Size(frame, w, h, message)
    assert(frame:GetWidth() == w and frame:GetHeight() == h, string.format("%s: expected %sx%s, got %sx%s",
        message, w, h, tostring(frame:GetWidth()), tostring(frame:GetHeight())))
end

local function Listed()
    for _, id in ipairs(Client.addon.Bridges:List()) do
        if id == ID then return true end
    end
    return false
end

local function Diag(token, message)
    local text = Client.Diagnostics() or ""
    assert(string.find(text, token, 1, true), string.format("%s: expected %s in %s", message, token, text))
end

local function NoErrors(message)
    local id, problem = next(Client.Errors())
    assert(id == nil, message .. ": unexpected bridge error " .. tostring(id) .. ": " .. tostring(problem))
end

-- Frame methods the shared mock does not have.
Client.Reset()
local Methods = getmetatable(UIParent).__index
function Methods:IsVisible() return self.shown end
function Methods:GetRect() return self.left, self.bottom, self.width, self.height end
function Methods:RegisterForClicks(...) self.clicks = { ... } end
function Methods:Raise() end

-- The horizontal centre of a frame in UIParent units: from left/width when the test set
-- them (scaled), else from its single anchor on UIParent (5120 wide).
local function Fraction(point)
    if point:find("LEFT", 1, true) then return 0 elseif point:find("RIGHT", 1, true) then return 1 end
    return 0.5
end
local function CenterX(f)
    if f.left then return (f.left + f.width / 2) * f:GetEffectiveScale() end
    if #f.points ~= 1 then return nil end
    local p = f.points[1]
    return UIParent:GetWidth() * Fraction(p[3]) + p[4] + f.width * (0.5 - Fraction(p[1]))
end

-- ---------------------------------------------------------------------
-- The world: Offhand on the right half, the game on the left half
-- ---------------------------------------------------------------------

local now, base, overrides, counts
local DR, W, map

-- Forever Dungeon Routes 1.6.0 as far as the bridge reads it (Core.lua, Window.lua).
local function Vendor(options)
    local listeners = {}
    local dr = { db = { window = {}, lockWindow = false } }
    function dr:On(event, fn)
        listeners[event] = listeners[event] or {}
        table.insert(listeners[event], fn)
    end
    function dr:Fire(event, ...)
        for _, fn in ipairs(listeners[event] or {}) do fn(...) end
    end
    -- DR:OnZoneChanged: the key changes, then DUNGEON_CHANGED
    function dr:Enter(key)
        local previous = self.currentKey
        self.currentKey = key
        if key ~= previous then self:Fire("DUNGEON_CHANGED", key) end
    end
    local window = { opens = 0, refreshes = 0 }
    local frame, mini
    local backToMini = false
    local function applyLock()
        local at
        for i, name in ipairs(UISpecialFrames) do
            if name == FRAME then at = i end
        end
        if dr.db.lockWindow and at then
            table.remove(UISpecialFrames, at)
        elseif not dr.db.lockWindow and not at then
            table.insert(UISpecialFrames, FRAME)
        end
    end
    dr.SetLocked = function(self, on)
        self.db.lockWindow = on
        applyLock()
        self:Fire("SETTINGS_CHANGED", "lockWindow")
    end
    function window.Build()
        frame = Client.Frame(FRAME, UIParent, { shown = false })
        frame:SetFrameStrata("HIGH")   -- Window.lua: HIGH and toplevel
        frame.toplevel = true
        function frame:SetToplevel(on) self.toplevel = on end
        function frame:IsToplevel() return self.toplevel end
        local g = dr.db.window
        if g.point then
            frame:SetPoint(g.point, UIParent, g.relativePoint or g.point, g.x or 0, g.y or 0)
        else
            frame:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
        end
        frame:SetSize(math.max(520, g.width or 900), math.max(320, g.height or 480))
        frame:SetScript("OnHide", function()
            if backToMini and not frame:IsShown() then
                backToMini = false
                window:OpenMini(dr.currentKey)
            end
        end)
        applyLock()
    end
    function window:Open(key)
        if not frame then window.Build() end
        if self:IsMini() then
            backToMini = true
            mini:Hide()
        end
        self.opens = self.opens + 1
        self.key = key
        frame:Show()
    end
    function window:OpenMini()
        if not frame then window.Build() end
        if not mini then
            mini = Client.Frame("ForeverDungeonRoutesMini", UIParent, { shown = false })
            mini:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -24, -240)
            mini:SetSize(320, 236)
        end
        frame:Hide()
        backToMini = false
        mini:Show()
    end
    function window:IsMini() return mini ~= nil and mini:IsShown() end
    function window:CloseMini()
        if self:IsMini() then mini:Hide() end
    end
    function window:GetFrame() return frame end
    function window:Refresh() self.refreshes = self.refreshes + 1 end
    function window:Mini() return mini end
    if options.noGetFrame then window.GetFrame = nil end
    dr.Window = window
    return dr
end

-- options: mapShown (true), mapScale (1), combat, storage (this character's stored table),
-- noGetFrame, currentKey (before the bridge loads), enabled (true), keepOpen (true).
local function Setup(options)
    options = options or {}
    Client.Reset({ loaded = { ForeverDungeonRoutes = true }, combat = options.combat })
    local addon = Client.LoadOffhand()
    addon.db = { enabled = options.enabled ~= false }
    if options.keepOpen == false then addon.db.persistentWorkspacePanels = false end
    addon.Viewport = { GetMetrics = function()
        return { isSpanned = Client.spanned, workspaceLeft = 2560, workspaceRight = 5120,
            workspaceBottom = 0, workspaceTop = 1440 }
    end }
    addon.Canvas = { IsFrameOnWorkspace = function(f)
        local x = CenterX(f)
        return Client.spanned and x ~= nil and x >= 2560
    end }
    addon.printed = {}
    function addon:Print(fmt, ...) self.printed[#self.printed + 1] = string.format(fmt, ...) end
    OffhandDB = options.storage and { bridges = { [ID] = { [CHAR] = options.storage } } } or nil
    UnitName = function() return "Kintrok" end
    GetRealmName = function() return "Forever" end
    now = 100
    GetTime = function() return now end
    UISpecialFrames = { "SomeOtherFrame" }
    base = { M = "TOGGLEWORLDMAP", ["SHIFT-M"] = "TOGGLEWORLDMAP", ESCAPE = "TOGGLEGAMEMENU", PADBACK = "TOGGLEWORLDMAP" }
    overrides = {}
    counts = { set = 0, clear = 0, open = 0, toggle = 0, hidePanel = 0 }
    GetBindingKey = function(action)
        if action == "TOGGLEWORLDMAP" then return "M", "ESCAPE", "PADBACK", "SHIFT-M" end
    end
    GetBindingAction = function(key, override)
        if override and overrides[key] then return overrides[key] end
        return base[key]
    end
    SetOverrideBindingClick = function(_, priority, key, name, button)
        assert(not Client.combat, "bindings must not be written in combat")
        assert(priority == true, "the override binding must have priority")
        assert(key ~= "ESCAPE" and key ~= "PADBACK", "ESCAPE and PAD keys must never be bound")
        overrides[key] = "CLICK " .. name .. ":" .. button
        counts.set = counts.set + 1
    end
    ClearOverrideBindings = function()
        assert(not Client.combat, "bindings must not be cleared in combat")
        overrides = {}
        counts.clear = counts.clear + 1
    end
    HideUIPanel = function(f)
        counts.hidePanel = counts.hidePanel + 1
        f:Hide()
    end
    ToggleWorldMap = function()
        counts.toggle = counts.toggle + 1
        if map:IsShown() then map:Hide() else map:Show() end
    end
    C_Map = { OpenWorldMap = function()
        counts.open = counts.open + 1
        map:Show()
    end }
    map = Client.Frame("WorldMapFrame", UIParent, { shown = options.mapShown ~= false, scale = options.mapScale or 1 })
    map.left, map.bottom, map.width, map.height = 3000, 300, 1000, 700
    map:SetFrameStrata("MEDIUM")
    function map:IsToplevel() return false end
    DR = Vendor(options)
    W = DR.Window
    DR.currentKey = options.currentKey
    ForeverDungeonRoutes = DR
    Client.Load(PATH)
    return addon
end

local function Store()
    return Client.addon.API.GetBridgeStorage(ID)[CHAR]
end

local function Route() return _G[FRAME] end

local function PressMap()
    now = now + 1
    _G.OffhandDungeonRoutesMapKey:GetScript("OnClick")(_G.OffhandDungeonRoutesMapKey, "LeftButton", true)
end

local function Occurrences(name)
    local n = 0
    for _, entry in ipairs(UISpecialFrames) do
        if entry == name then n = n + 1 end
    end
    return n
end

-- 0. Forbidden strings; inert without the addon and off Forever
Client.ForbiddenStrings(PATH)
for _, options in ipairs({ {}, { loaded = { ForeverDungeonRoutes = true }, toc = 120107 } }) do
    Client.Reset(options)
    Client.LoadOffhand()
    Client.Load(PATH)
    local frames, timers, tickers, slashes = Client.Counts()
    assert(frames == 0 and timers == 0 and tickers == 0 and slashes == 0,
        "inert: the bridge must create no frame, timer, ticker or slash command")
    assert(not Listed(), "inert: the bridge must not register")
end

-- 1. Default anchors: every window at its default moves to the game rectangle, back unspanned,
-- a dragged one stays
Setup({ mapShown = false })
assert(Listed(), "the bridge must register when Forever Dungeon Routes is loaded on Forever")
W.Build()
W:OpenMini()
local tracker = Client.Frame("ForeverDungeonRoutesTracker", UIParent)
tracker:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -40, -260)
local dialog = Client.Frame("ForeverDungeonRoutesDialog", UIParent)
dialog:SetPoint("CENTER", 0, 120)
local weekly = Client.Frame("ForeverDungeonRoutesWeekly", UIParent)
weekly:SetPoint("TOP", UIParent, "TOP", 0, -10)
-- 1.8.0: the boss talk pop-up (BoardTools.lua buildToast, parent-relative SetPoint) and the mark
-- bar, which the addon puts under its own window (MarkBar.lua place).
local talk = Client.Frame("ForeverDungeonRoutesTalk", UIParent)
talk:SetPoint("TOP", 0, -150)
local marks = Client.Frame("ForeverDungeonRoutesMarks", UIParent)
marks:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", 2560, 300)
-- 1.9.0: the design chooser (LookChoice.lua build), which opens by itself once after login.
local looks = Client.Frame("ForeverDungeonRoutesLooks", UIParent)
looks:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
local mini = W:Mini()
Client.Tick()
Expect(Route(), "CENTER>CENTER -1280.0,40.0", "the route window must move to the game monitor")
Expect(mini, "TOPRIGHT>TOPRIGHT -2584.0,-240.0", "the small map must move to the game monitor")
Expect(tracker, "TOPRIGHT>TOPRIGHT -2600.0,-260.0", "the tracker must move to the game monitor")
Expect(dialog, "CENTER>CENTER -1280.0,120.0", "the dialog (parent-relative SetPoint) must move to the game monitor")
Expect(weekly, "TOP>TOP -1280.0,-10.0", "the weekly display must move to the game monitor")
Expect(talk, "TOP>TOP -1280.0,-150.0", "the boss talk pop-up must move to the game monitor")
Expect(marks, "BOTTOM>BOTTOMLEFT 2560.0,300.0", "the mark bar follows the route window and must be left alone")
Expect(looks, "CENTER>CENTER -1280.0,20.0", "the design chooser must move to the game monitor")
Diag("ForeverDungeonRoutesAnchors=7/7", "diagnostics must count seven moved windows")
Diag("DungeonRoutesMap=idle", "outside a dungeon the stand-in is idle")
weekly:ClearAllPoints()
weekly:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 300, 900)
Client.spanned = false
Client.Tick()
Expect(Route(), "CENTER>CENTER 0.0,40.0", "unspanned, the route window must go back to its default")
Expect(tracker, "TOPRIGHT>TOPRIGHT -40.0,-260.0", "unspanned, the tracker must go back to its default")
Expect(dialog, "CENTER>CENTER 0.0,120.0", "unspanned, the dialog must go back to its default")
Expect(talk, "TOP>TOP 0.0,-150.0", "unspanned, the boss talk pop-up must go back to its default")
Expect(looks, "CENTER>CENTER 0.0,20.0", "unspanned, the design chooser must go back to its default")
Expect(weekly, "TOPLEFT>BOTTOMLEFT 300.0,900.0", "a dragged window must be left alone")
NoErrors("default anchors")

-- 2. Entering with the world map open on the workspace (map scale 0.8): the route window takes
-- the map's rectangle, the map hides, the small map closes first
Setup({ mapScale = 0.8 })
Client.Tick()
W:OpenMini()
mini = W:Mini()
assert(mini:IsShown(), "precondition: the small map is showing")
DR:Enter("deadmines")
assert(Route():IsShown(), "entering must open the route window")
Expect(Route(), "TOPLEFT>BOTTOMLEFT 2400.0,800.0", "the route window must take the map's rectangle in UIParent units")
Size(Route(), 800, 560, "the route window must take the map's size")
assert(not map:IsShown() and counts.hidePanel == 0, "the world map must be hidden with a plain Hide, never HideUIPanel")
assert(Store().open == true, "the open flag must be set")
assert(Route():GetFrameStrata() == "MEDIUM" and Route():IsToplevel() == false,
    "the held route window must take the world map's layer, so bags can sit over it")
assert(not mini:IsShown(), "the small map must be closed")
assert(W.refreshes >= 1, "the route window must be refreshed after placement")
assert(overrides.M == CLICK and overrides["SHIFT-M"] == CLICK, "the map keys must be bound in the dungeon")
Client.RunTimers()
Client.Tick()
Client.Tick()
Expect(Route(), "TOPLEFT>BOTTOMLEFT 2400.0,800.0", "the placement must hold over ticks")
Diag("DungeonRoutesMap=shown Key=2", "diagnostics must show the stand-in and two bound keys")

-- 3. Leaving: route window hidden, vendor default geometry back, the world map opened once
DR:Enter(nil)
assert(not Route():IsShown(), "leaving must hide the route window")
assert(Route():GetFrameStrata() == "HIGH" and Route():IsToplevel() == true, "leaving must give the addon's own layer back")
Expect(Route(), "CENTER>CENTER 0.0,40.0", "leaving must put the vendor's default anchor back")
Size(Route(), 900, 480, "leaving must put the vendor's default size back")
assert(counts.open == 1 and map:IsShown(), "leaving must open the world map once")
assert(Store().open == false, "leaving must clear the open flag")
assert(not mini:IsShown(), "the small map must not come back when the route window closes")
assert(next(overrides) == nil, "outside the dungeon the map keys must be unbound")
Client.Tick()
Client.Tick()
assert(counts.open == 1, "the world map must be opened only once")
-- again, with a geometry the player saved in the addon
DR.db.window = { point = "TOPLEFT", relativePoint = "TOPLEFT", x = 100, y = -100, width = 1000, height = 600 }
DR:Enter("deadmines")
Expect(Route(), "TOPLEFT>BOTTOMLEFT 2400.0,800.0", "re-entering must place the route window again")
DR:Enter(nil)
Expect(Route(), "TOPLEFT>TOPLEFT 100.0,-100.0", "leaving must put the addon's saved anchor back")
Size(Route(), 1000, 600, "leaving must put the addon's saved size back")
assert(counts.open == 2, "the world map must be given back after the second visit too")
NoErrors("enter and leave")

-- 4. Entering without the world map: nothing opens or hides; M opens the route window at the
-- vendor geometry without a remembered rectangle, at the remembered one with it
Setup({ mapShown = false })
Client.Tick()
DR:Enter("deadmines")
Client.Tick()
assert(W.opens == 0 and counts.hidePanel == 0, "without the world map nothing must open or hide")
assert(overrides.M == CLICK, "the map key must be bound in the dungeon")
assert(_G.OffhandDungeonRoutesMapKey.clicks[1] == "AnyDown", "the key button must click on key down")
Diag("DungeonRoutesMap=dungeon", "diagnostics must show the dungeon state")
PressMap()
assert(Route():IsShown(), "M must open the route window")
Expect(Route(), "CENTER>CENTER 0.0,40.0", "without a remembered rectangle the route window keeps the vendor geometry")
assert(Store().open == true, "the route window opened by M stands in for the map")
Setup({ mapShown = false, storage = { rect = { left = 3000, bottom = 300, width = 1000, height = 700, scale = 1 } } })
DR:Enter("deadmines")
assert(W.opens == 0, "a remembered rectangle alone must open nothing")
PressMap()
Expect(Route(), "TOPLEFT>BOTTOMLEFT 3000.0,1000.0", "M must open the route window at the remembered rectangle")
Size(Route(), 1000, 700, "M must use the remembered size")

-- 5. M toggles; a close by M clears the flag, so leaving does not open the world map; keys
-- outside the dungeon are cleared, ESCAPE and PAD keys never bound
_G.OffhandDungeonRoutesMapKey:GetScript("OnClick")(_G.OffhandDungeonRoutesMapKey)
assert(Route():IsShown(), "a second press within 0.2 s must be ignored")
PressMap()
assert(not Route():IsShown(), "M must close the route window")
assert(Store().open == false, "closing by M must clear the open flag")
PressMap()
assert(Route():IsShown(), "M must open it again")
PressMap()
DR:Enter(nil)
assert(counts.open == 0 and not map:IsShown(), "leaving after a close by M must not open the world map")
assert(counts.clear >= 1 and next(overrides) == nil, "leaving must clear the override bindings")
assert(overrides.ESCAPE == nil and overrides.PADBACK == nil, "ESCAPE and PAD keys must never be bound")
Diag("Key=0", "no key must be bound outside the dungeon")
NoErrors("map key")

-- 6. Reload inside the dungeon with the flag set: the route window reopens; login outside with
-- the flag set: the world map comes back and the flag clears
Setup({ mapShown = false, currentKey = "deadmines",
    storage = { open = true, rect = { left = 3000, bottom = 300, width = 1000, height = 700, scale = 1 } } })
assert(Route() and Route():IsShown(), "a reload inside must reopen the route window")
Expect(Route(), "TOPLEFT>BOTTOMLEFT 3000.0,1000.0", "the reopened route window must take the remembered rectangle")
assert(Store().open == true, "the flag must stay set inside")
Setup({ mapShown = false, storage = { open = true } })
assert(counts.open == 1 and map:IsShown(), "a login outside with the flag set must open the world map")
assert(Store().open == false, "the flag must clear")
NoErrors("reload")

-- 7. Combat: nothing until combat ends, then the swap within the window; no binding in combat
Setup({ combat = true })
Client.Tick()
DR:Enter("deadmines")
Client.Tick()
assert(W.opens == 0 and map:IsShown(), "in combat nothing must swap")
assert(next(overrides) == nil and counts.set == 0, "in combat no binding must be written")
now = now + 3
Client.combat = false
Client.Tick()
assert(Route():IsShown() and not map:IsShown(), "after combat the swap must happen within the window")
assert(overrides.M == CLICK, "after combat the map key must be bound")
-- a binding left from combat falls back to the world map
Client.combat = true
DR:Enter(nil)
assert(overrides.M == CLICK, "the binding stays while in combat")
local toggles = counts.toggle
PressMap()
assert(counts.toggle == toggles + 1, "a stale binding outside the dungeon must toggle the world map")
Client.combat = false
Client.Tick()
assert(next(overrides) == nil, "after combat the stale binding must be cleared")
-- too late: combat ends after the swap window
Setup({ combat = true })
Client.Tick()
DR:Enter("deadmines")
now = now + 9
Client.Tick()
Client.combat = false
Client.Tick()
assert(W.opens == 0 and map:IsShown(), "after the swap window nothing must swap")
NoErrors("combat")

-- 8. The player drags or resizes the route window: not moved back, not overwritten on leaving
-- (built before entering, so the bridge's OnShow hook queues an adoption that runs after the drag)
Setup()
W.Build()
Client.Tick()
DR:Enter("deadmines")
Route():ClearAllPoints()
Route():SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 3100, 900)
Client.RunTimers()
Client.Tick()
Expect(Route(), "TOPLEFT>BOTTOMLEFT 3100.0,900.0", "a dragged route window must not be moved back")
DR:Enter(nil)
assert(not Route():IsShown(), "leaving must still hide the dragged route window")
Expect(Route(), "TOPLEFT>BOTTOMLEFT 3100.0,900.0", "leaving must not overwrite a dragged route window")
Setup()
Client.Tick()
DR:Enter("deadmines")
Route():SetSize(1100, 700)
Client.Tick()
DR:Enter(nil)
Expect(Route(), "TOPLEFT>BOTTOMLEFT 3000.0,1000.0", "leaving must not move a resized route window")
Size(Route(), 1100, 700, "leaving must keep the player's size")
NoErrors("dragged")

-- 9. Escape: out of UISpecialFrames while shown on the workspace, back otherwise; the vendor's
-- lock keeps it out; never duplicated; other entries untouched
Setup()
Client.Tick()
DR:Enter("deadmines")
Client.Tick()
assert(Occurrences(FRAME) == 0, "shown on the workspace, Escape must not close the route window")
assert(Occurrences("SomeOtherFrame") == 1, "other entries must stay")
PressMap()
Client.Tick()
assert(Occurrences(FRAME) == 1, "hidden, the route window must be back in UISpecialFrames")
Route():ClearAllPoints()
Route():SetPoint("CENTER", UIParent, "CENTER", -1280, 40)
Route():Show()
Client.Tick()
assert(Occurrences(FRAME) == 1, "on Mainhand, Escape must close the route window")
Route():ClearAllPoints()
Route():SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 3000, 1000)
Client.Tick()
assert(Occurrences(FRAME) == 0, "back on the workspace it must leave again")
Client.addon.db.persistentWorkspacePanels = false
Client.Tick()
assert(Occurrences(FRAME) == 1, "without Escape persistence it must be back")
Client.addon.db.persistentWorkspacePanels = nil
Client.Tick()
assert(Occurrences(FRAME) == 0, "with persistence again it must leave")
Route():Hide()
DR:SetLocked(true)
Client.Tick()
assert(Occurrences(FRAME) == 0, "the vendor's lock must keep it out of UISpecialFrames")
DR:SetLocked(false)
Client.Tick()
assert(Occurrences(FRAME) == 1, "unlocked and hidden it must be listed exactly once")
assert(Occurrences("SomeOtherFrame") == 1 and #UISpecialFrames == 2, "nothing else must change")
NoErrors("escape")

-- 10. Setting off, not spanned, Offhand disabled, a controller owner: no swap, no binding,
-- placement released; Escape still handled
local function NoSwap(message)
    DR:Enter("deadmines")
    Client.Tick()
    assert(W.opens == 0 and map:IsShown(), message .. ": nothing must swap")
    assert(next(overrides) == nil and counts.set == 0, message .. ": nothing must be bound")
    DR:Enter(nil)
end
Setup()
Client.addon.Bridges:RunSlashCommand("dungeonmap", "off")
assert(Client.addon.db.dungeonRoutesReplaceMap == false, "the slash command must store the setting")
assert(Client.addon.printed[#Client.addon.printed]:find("off", 1, true), "the slash command must print the state")
Diag("DungeonRoutesMap=off", "diagnostics must show the setting off")
NoSwap("setting off")
W:Open()
Route():ClearAllPoints()
Route():SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 3000, 1000)
Client.Tick()
assert(Occurrences(FRAME) == 0, "with the setting off Escape must still be handled")
Client.addon.Bridges:RunSlashCommand("dungeonmap", "")
assert(Client.addon.printed[#Client.addon.printed]:find("off", 1, true), "a bare command must print the state")
Client.addon.Bridges:RunSlashCommand("dungeonmap", "on")
assert(Client.addon.db.dungeonRoutesReplaceMap == true, "the slash command must turn the setting back on")
Setup()
Client.spanned = false
NoSwap("not spanned")
Setup({ enabled = false })
NoSwap("Offhand disabled")
Setup()
Client.addon.API.RegisterAddonData("SomePad", { ownership = { { role = "hud.controller", name = "SomePad" } } })
NoSwap("controller owner")
-- placement released when the stand-in stops
Setup()
Client.Tick()
DR:Enter("deadmines")
Expect(Route(), "TOPLEFT>BOTTOMLEFT 3000.0,1000.0", "precondition: placed")
Client.addon.Bridges:RunSlashCommand("dungeonmap", "off")
Expect(Route(), "CENTER>CENTER 0.0,40.0", "turning the setting off must release the placement")
assert(next(overrides) == nil, "turning the setting off must clear the bindings")
Client.Tick()
Expect(Route(), "CENTER>CENTER -1280.0,40.0", "released, the route window is a default-anchor window again")
Setup()
Client.Tick()
DR:Enter("deadmines")
Client.spanned = false
Client.Tick()
Expect(Route(), "CENTER>CENTER 0.0,40.0", "unspanned, the placement must be released")
NoErrors("stand-down")

-- 11. An older vendor without Window:GetFrame: no error, anchors still work, inert
Setup({ noGetFrame = true })
W.Build()
Client.Tick()
DR:Enter("deadmines")
Client.Tick()
Expect(Route(), "CENTER>CENTER -1280.0,40.0", "without GetFrame the default anchors must still work")
assert(W.opens == 0 and map:IsShown() and next(overrides) == nil, "without GetFrame nothing must swap or bind")
Diag("DungeonRoutesMap=inert", "diagnostics must say inert")
NoErrors("older vendor")

-- 12. A remembered rectangle from another UI scale, or off every workspace rectangle: not used
Setup({ mapShown = false, storage = { rect = { left = 3000, bottom = 300, width = 1000, height = 700, scale = 0.9 } } })
DR:Enter("deadmines")
PressMap()
Expect(Route(), "CENTER>CENTER 0.0,40.0", "a rectangle from another UI scale must not be used")
Setup({ mapShown = false, storage = { rect = { left = 100, bottom = 300, width = 1000, height = 700, scale = 1 } } })
DR:Enter("deadmines")
PressMap()
Expect(Route(), "CENTER>CENTER 0.0,40.0", "a rectangle on Mainhand must not be used")
NoErrors("unusable rectangles")

print("PASS: ForeverDungeonRoutes bridge")
