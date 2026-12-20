-- Built-in Bridges/DaylightUI layout, Edit Mode (2.2.1, 2.2.3 & 2.8.6 profiles), scenes,
-- catalog/edit-mode bridge integration, legacy stand-down, and inert load.

local DIR = "Bridges/DaylightUI/"
local FILES = { "Core.lua", "Placement.lua", "Scenes.lua", "Map.lua", "Bags.lua", "Windows.lua", "Init.lua" }

local function ReadFile(path)
    local h = assert(io.open(path, "rb"), "missing " .. path)
    local text = h:read("*a")
    h:close()
    return text
end

for _, name in ipairs(FILES) do
    assert(loadfile(DIR .. name), name .. " must parse")
    local source = ReadFile(DIR .. name)
    for _, forbidden in ipairs({ 'CreateFrame("Frame", "DaylightOffhandArea"', "SLASH_DAYLIGHTOFFHAND",
        "DAYLIGHTOFFHAND_APPLY", "Offhand.db", "Offhand.Viewport", "Offhand.Canvas", "Offhand.isForever" }) do
        assert(not source:find(forbidden, 1, true), name .. " must not contain " .. forbidden)
    end
end

-- ---------------------------------------------------------------------
-- Mock client
-- ---------------------------------------------------------------------

local W, H = 5120, 1440
local env

local function Frame(name, parent)
    local f = { name = name, parent = parent, points = {}, scripts = {}, hooked = {} }
    function f:GetName() return self.name end
    function f:IsForbidden() return false end
    function f:IsProtected() return self.protected end
    function f:GetParent() return self.parent end
    function f:GetNumPoints() return #self.points end
    function f:GetPoint(i)
        local p = self.points[i or 1]
        if p then return p[1], p[2], p[3], p[4], p[5] end
    end
    function f:SetPoint(point, rel, relPoint, x, y)
        if type(rel) == "string" then rel = _G[rel] end
        for i, p in ipairs(self.points) do
            if p[1] == point then table.remove(self.points, i); break end
        end
        self.points[#self.points + 1] = { point, rel or UIParent, relPoint or point, x or 0, y or 0 }
    end
    function f:ClearAllPoints() self.points, self.all = {}, nil end
    function f:SetAllPoints(target)
        self.points = { { "TOPLEFT", target, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", target, "BOTTOMRIGHT", 0, 0 } }
        self.all = target
    end
    function f:SetWidth(v) self.width = v end
    function f:GetWidth() return self.width or 0 end
    function f:GetHeight() return self.height or 0 end
    function f:HookScript(script, fn) self.hooked[script] = fn end
    function f:SetScript(script, fn) self.scripts[script] = fn end
    function f:RegisterEvent() end
    return f
end

local function Setup(options)
    options = options or {}
    env = { frames = {}, timers = {}, chat = {}, registered = {}, spanned = true, geometry = {},
        loaded = { DaylightUI = true }, reloads = 0, flushes = 0 }
    UIParent = Frame("UIParent")
    UIParent.width, UIParent.height = W, H
    _G.UIParent = UIParent
    _G.OffhandDB = { profiles = {} }
    _G.OffhandDaylightUIDB, _G.DaylightOffhandDB, _G.DaylightOffhandArea = nil, nil, nil
    _G.OffhandDaylightUIArea = nil
    _G.SlashCmdList, _G.StaticPopupDialogs = {}, {}
    _G.SLASH_OFFHANDDAYLIGHTUI1 = nil
    StaticPopup_Show = function(key) env.popup = key end
    ReloadUI = function() env.reloads = env.reloads + 1 end
    DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) env.chat[#env.chat + 1] = text end }
    InCombatLockdown = function() return env.combat end
    C_Timer = { After = function(_, fn) env.timers[#env.timers + 1] = fn end }
    C_AddOns = { IsAddOnLoaded = function(name) return env.loaded[name] == true end }
    C_EditMode = { ConvertLayoutInfoToString = function() return "SHARE_LAYOUT_STRING" end }
    Enum = { EditModeSystem = { ActionBar = 0 }, EditModeActionBarSystemIndices = { MainBar = 1 },
        EditModeLayoutType = { Account = 1 } }
    CreateFrame = function(_, name, parent)
        local f = Frame(name, parent)
        env.frames[#env.frames + 1] = f
        if name then _G[name] = f end
        return f
    end
    hooksecurefunc = function(target, method, hook)
        if type(target) == "string" then
            local original = _G[target]
            _G[target] = function(...)
                local a, b, c, d, e = original(...)
                method(...)
                return a, b, c, d, e
            end
            return
        end
        local original = target[method]
        target[method] = function(...)
            local a, b, c, d, e = original(...)
            hook(...)
            return a, b, c, d, e
        end
    end
    EnumerateFrames = function(previous)
        if not previous then return env.frames[1] end
        for i, f in ipairs(env.frames) do
            if f == previous then return env.frames[i + 1] end
        end
    end

    if options.noDaylightUI then
        DaylightUI = nil
    else
        env.mapMover = { Start = function() end, Scale = function() return 1 end, Apply = function() end }
        local skins = { enabled = true, db = {}, ns = { MapMove = env.mapMover } }
        DaylightUI = {
            loggedIn = true,
            NotifyStyleChanged = function() env.styled = (env.styled or 0) + 1 end,
            On = function(event, fn) env.on = env.on or {}; env.on[event] = fn end,
            Fade = {},
            GetModule = function(_, name) if name == "Skins" then return skins end end,
            Movers = {
                unlocked = false,
                DEFAULTS = { box = { 100, 50 }, named = "x", pinned = { at = "TOPLEFT", ax = 10, ay = -20 },
                    odd = { at = "TOP", ax = "left" }, bad = { "left", 2 } },
                Register = function(frame, key, label, default, opts)
                    env.registered[key] = { frame = frame, default = default, opts = opts, proxy = opts and opts.proxy }
                end,
                Get = function(key) return env.registered[key] end,
                Keys = function()
                    local keys = {}
                    for key in pairs(env.registered) do keys[#keys + 1] = key end
                    return keys
                end,
                LockButton = function() end,
            },
            EditMode = {
                Anchor = function(entry, point, relPoint, x, y, relativeTo) return point, relPoint, x, y, relativeTo end,
                Base = function() return env.base, true end,
                IsActive = function() return true end,
                Ours = function() return env.ours end,
                FindSystem = function(layout, system, index)
                    if system == 0 and index == 1 then return layout.main end
                end,
                Replace = function(text) env.replacedWith = text; return true end,
                Write = function() env.wrote = (env.wrote or 0) + 1; return true end,
                Name = function() return "Daylight" end,
            },
            GameMovers = {
                RollSlot = function() return 5, 6, 200, 100 end,
                Spot = function() return env.rollSpotSaved end,
                Key = function() return "rolls" end,
            },
        }
        if options.legacyImportLayout then
            DaylightUI.EditMode.Replace = nil
            DaylightUI.EditMode.ImportLayout = function(text) env.importedWith = text; return true end
        end
        if options.guardedProfiles then
            -- DaylightUI 2.8.6: profiles a plugin may add but never replace.
            local EM = DaylightUI.EditMode
            env.profiles, env.currentProfile, env.slot = { "Main" }, "Main", 2
            env.created, env.installResult, env.savedLayouts = {}, true, { Main = true }
            DaylightUI.Plugins = { KeepsProfiles = function() return nil end }
            DaylightUI.Profiles = {
                MAX_NAME = 32,
                Current = function() return env.currentProfile end,
                Names = function() return env.profiles end,
                CheckName = function(name)
                    if #name > 32 then return nil, "that name is too long" end
                    for _, saved in ipairs(env.profiles) do
                        if saved:lower() == name:lower() then return nil, "that name is already taken" end
                    end
                    return name
                end,
                Create = function(name)
                    if env.createFails then return nil, env.createFails end
                    env.created[#env.created + 1] = name
                    env.profiles[#env.profiles + 1] = name
                    return name
                end,
                CurrentSlot = function() return env.slot end,
                Assign = function(slot, name)
                    env.assigned = { slot, name }
                    env.chosen = name
                end,
                Chosen = function(slot)
                    if slot == "pad" then return env.pad or "none" end
                    return env.chosen or env.currentProfile
                end,
            }
            EM.Exists = function(profile) return env.savedLayouts[profile] == true end
            EM.Install = function(base, profile)
                if env.installResult then env.savedLayouts[profile] = true end
                env.installed = { base, profile }
                return env.installResult, env.installWhy
            end
            EM.UseProfile = function(profile) env.usedProfile = profile; return true end
            EM.MaxLayouts = function() return env.maxLayouts end
            EM.Replace = function(text)
                env.replacedWith = text
                return false, "a plugin can add a profile, never replace or delete one"
            end
            C_EditMode.GetLayouts = function() return { layouts = env.layouts or {} } end
        end
        env.register = DaylightUI.Movers.Register
    end

    local addon = { db = { enabled = true }, AddonWindowCatalog = {} }
    addon.GetReloadUIFunction = function() return ReloadUI end
    addon.ForeverPersistence = { SaveProfileSnapshot = function(_, inc) if inc then env.flushes = env.flushes + 1 end end }
    addon.MainhandGeometry = { GetCurrentRect = function()
        if env.spanned then
            if options.gameRect then return options.gameRect end
            return { left = 0, bottom = 0, right = 2560, top = 1440, width = 2560, height = 1440,
                screenWidth = W, screenHeight = H, isSpanned = true }
        end
        return { left = 0, bottom = 0, right = W, top = H, width = W, height = H,
            screenWidth = W, screenHeight = H, isSpanned = false }
    end }
    assert(loadfile("Core/AddonResilience.lua"))("Offhand", addon)
    assert(loadfile("Core/Bridges.lua"))("Offhand", addon)
    addon.API.RegisterGeometryCallback = function(owner, callback) env.geometry[owner] = callback end
    env.addon = addon
    local targetOffhand = options.offhand or addon
    _G.Offhand = targetOffhand

    for _, f in ipairs(options.before or {}) do f() end
    -- Load the exact way Offhand*.toc loads built-in bridges ("Offhand", Offhand)
    for _, name in ipairs(FILES) do
        assert(loadfile(DIR .. name))("Offhand", targetOffhand)
    end
    env.ns = targetOffhand.API and targetOffhand.API.GetBridgeNamespace
        and targetOffhand.API.GetBridgeNamespace("DaylightUI") or {}
    return env.ns
end

-- Share the mock client with the optional, hash-checked provider replay.
if ... == "daylight-replay" then
    return function(options)
        local bridge = Setup(options)
        return bridge, env
    end
end

local function PointOf(frame, index)
    local p = frame.points[index or 1]
    return p and p[1], p and p[2], p and p[3], p and p[4], p and p[5]
end

local function Fire(event, ...)
    for _, f in ipairs(env.frames) do
        if f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
    end
end

-- ---------------------------------------------------------------------
-- Without DaylightUI installed: completely inert, zero hooks or frames.
-- ---------------------------------------------------------------------

local inert = Setup({ noDaylightUI = true })
assert(inert.active == false and _G.OffhandDaylightUIArea == nil)
assert(#env.frames == 0 and SlashCmdList.OFFHANDDAYLIGHTUI == nil and #env.addon.Bridges:List() == 0,
    "built-in bridge must stay completely inert when DaylightUI is absent")

-- ---------------------------------------------------------------------
-- Spanned: everything goes onto the left monitor.
-- ---------------------------------------------------------------------

local ns = Setup({ before = { function()
    local early = CreateFrame("Frame", "DaylightUIEarly", UIParent)
    early:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -10, -10)
    env.early = early
end } })
local addon, area = env.addon, _G.OffhandDaylightUIArea
assert(ns.active == true and ns.contract == true and ns.layout == true and ns.area == area and area)
assert(addon.Bridges:Get("DaylightUI"), "the bridge must register")
assert(addon.AddonWindowCatalog.DaylightUI and addon.AddonWindowCatalog.DaylightUI.suitePrefix == "daylightui_",
    "the bridge must register its suite catalog into AddonWindowCatalog")
assert(env.geometry[ns], "the bridge must follow geometry changes")
addon.Bridges:Refresh("tick")
assert(next(addon.Bridges.errors) == nil, "refresh must not fail: " .. tostring(next(addon.Bridges.errors)))
local p, rel, rp, x, y = PointOf(area, 1)
assert(p == "BOTTOMLEFT" and rel == UIParent and rp == "BOTTOMLEFT" and x == 0 and y == 0)
p, rel, rp, x, y = PointOf(area, 2)
assert(p == "TOPRIGHT" and rel == UIParent and rp == "BOTTOMLEFT" and x == 2560 and y == 1440)

-- Bridge reports DaylightUI unlock mode and DaylightUIOptions learn opt-in
assert(addon.Bridges:IsEditModeActive() == false)
DaylightUI.Movers.unlocked = true
assert(addon.Bridges:IsEditModeActive() == true)
DaylightUI.Movers.unlocked = false
local dlOpts = Frame("DaylightUIOptions", UIParent)
assert(addon.Bridges:CanLearnPlacement(dlOpts, "DaylightUIOptions", "DaylightUI", "options/panel.lua") == true)
assert(addon.Bridges:CanLearnPlacement(dlOpts, "DaylightUIInfoPanel", "DaylightUI", "panel.lua") == false)

-- Load-time sweep moved a frame placed before the bridge loaded.
p, rel, rp, x, y = PointOf(env.early)
assert(p == "TOPRIGHT" and rel == area and rp == "TOPRIGHT" and x == -10 and y == -10, "sweep must redirect early frames")
ns.Sweep(); ns.Sweep()
assert(#env.early.points == 1 and env.early.points[1][2] == area, "the sweep must be idempotent")

-- Mover defaults.
local Movers = DaylightUI.Movers
assert(Movers.DEFAULTS.box[1] == 100 - 1280 and Movers.DEFAULTS.box[2] == 50)
assert(Movers.DEFAULTS.named == "x")
local pinned = Movers.DEFAULTS.pinned
assert(pinned.at == "TOPLEFT" and pinned.ax == 10 - 1280 and pinned.ay == -20 and pinned[1] == nil,
    "a 2.6 { at, ax, ay } default shifts its offset from the screen's centre")
local odd = Movers.DEFAULTS.odd
assert(odd.at == "TOP" and odd.ax == "left", "a default of neither form is handed back unchanged")
local bad = Movers.DEFAULTS.bad
assert(bad[1] == "left" and bad[2] == 2, "an array default without two numbers is handed back unchanged")
Movers.Register(CreateFrame("Frame"), "screen", "Screen", { "BOTTOM", nil, "BOTTOM", 0, 10 })
local d = env.registered.screen.default
assert(d[1] == "BOTTOM" and d[2] == "OffhandDaylightUIArea" and d[3] == "BOTTOM" and d[5] == 10)
Movers.Register(CreateFrame("Frame"), "named", "Named", { "TOP", "UIParent", "TOP", 0, 0 })
assert(env.registered.named.default[2] == "OffhandDaylightUIArea")
local other = { "TOP", "SomeFrame", "BOTTOM", 0, 0 }
Movers.Register(CreateFrame("Frame"), "other", "Other", other)
assert(env.registered.other.default == other, "a default against another frame is left alone")
Movers.Register(CreateFrame("Frame"), "given", "Given", function() return { "LEFT", nil, "LEFT", 4, 0 } end)
assert(env.registered.given.default()[2] == "OffhandDaylightUIArea", "a function default must be wrapped")
Movers.Register({}, "actionbars.bar1", "Bar 1", nil, { proxy = true, home = function() return 10, 20 end })
local hx, hy = env.registered["actionbars.bar1"].opts.home()
assert(hx == 10 - 1280 and hy == 20, "an action bar's default spot shifts from BOTTOM")

-- EditMode Anchor & Base shifting
local EditMode = DaylightUI.EditMode
local _, _, ax, ay = EditMode.Anchor({}, "BOTTOM", "BOTTOM", 0, 12, nil)
assert(ax == -1280 and ay == 12)
env.base = { systems = {
    { isInDefaultPosition = false, anchorInfo = { relativeTo = "UIParent", relativePoint = "RIGHT", offsetX = 5, offsetY = 1 } },
    { isInDefaultPosition = true, anchorInfo = { relativeTo = "UIParent", relativePoint = "RIGHT", offsetX = 5, offsetY = 1 } },
} }
local layout = EditMode.Base()
assert(layout.systems[1].anchorInfo.offsetX == 5 - 2560 and layout.systems[2].anchorInfo.offsetX == 5)

-- Frames made after load: the CreateFrame hook.
local late = CreateFrame("Frame", "DaylightUILate", UIParent)
late:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -1, -1)
assert(late.points[1][2] == area)
local edge = CreateFrame("Frame", "DaylightUIEdge", UIParent)
edge:SetPoint("CENTER", UIParent, "TOP", 0, -100)
assert(edge.points[1][2] == UIParent, "plain screen offsets are left alone")
local banner = CreateFrame("Frame", "DaylightUIZoneTitle", UIParent)
banner:SetPoint("CENTER", UIParent, "TOP", 0, -100)
assert(banner.points[1][2] == area, "banners always hang from the area")
local placedFrame = CreateFrame("Frame", "DaylightUIPlaced", UIParent)
Movers.Register(placedFrame, "placed", "Placed", { "CENTER", nil, "CENTER", 0, 0 })
placedFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
assert(placedFrame.points[1][2] == UIParent, "a mover's own frame is left alone")
local afk = CreateFrame("Frame", "DaylightUIAfkScreen", UIParent)
afk:SetAllPoints(UIParent)
assert(afk.all == area, "the AFK screen must cover the area")

-- Protected frames placed before load wait for the end of combat.
env.combat = true
local guarded = CreateFrame("Frame", "DaylightUIGuarded", UIParent)
guarded.protected = true
guarded.points = { { "TOP", UIParent, "TOP", 0, 0 } }
ns.Sweep()
assert(guarded.points[1][2] == UIParent and ns.sweepPending)
env.combat = false
Fire("PLAYER_REGEN_ENABLED")
assert(guarded.points[1][2] == area and not ns.sweepPending)

-- Loot rolls.
local GameMovers = DaylightUI.GameMovers
local rx, ry, rw, rh = GameMovers.RollSlot()
assert(rx == 1280 - W / 2 and ry == 190 + 50 - H / 2 and rw == 200 and rh == 100, "rolls hang at Offhand's spot")
env.rollSpotSaved = true
rx, ry = GameMovers.RollSlot()
assert(rx == 5 and ry == 6, "a spot of DaylightUI's handle is kept")
env.rollSpotSaved = nil

-- Layout staleness & OffhandDB.bridges.DaylightUI persistence
local main = { anchorInfo = { point = "BOTTOM", relativePoint = "BOTTOM", offsetX = -1280, offsetY = 0 } }
env.ours = { main = main }
local db = ns.DB()
assert(db == _G.OffhandDB.bridges.DaylightUI, "built-in bridge must persist under OffhandDB.bridges.DaylightUI")
db.rect = ns.signature()
assert(ns.layoutStale() == false)
db.rect = "elsewhere"
assert(ns.layoutStale() == true)
db.rect = nil
assert(ns.layoutStale() == false and db.rect == ns.signature(), "a layout already moved over is kept and remembered")
db.rect, main.anchorInfo.offsetX = nil, 0
assert(ns.layoutStale() == true and db.rect == nil)
main.anchorInfo = nil
assert(ns.layoutStale() == true, "an unreadable main bar keeps the old answer")

-- Slash status, Apply prompt, and DaylightUI 2.2.3 EditMode.Replace + FlushDB + ReloadUI
SlashCmdList.OFFHANDDAYLIGHTUI("")
assert(env.chat[#env.chat]:find("/ohdaylight apply", 1, true))
SlashCmdList.OFFHANDDAYLIGHTUI("apply")
assert(env.popup == "OFFHAND_DAYLIGHTUI_APPLY" and StaticPopupDialogs.OFFHAND_DAYLIGHTUI_APPLY)
StaticPopupDialogs.OFFHAND_DAYLIGHTUI_APPLY.OnAccept()
assert(env.replacedWith == "SHARE_LAYOUT_STRING" and env.wrote == 1 and env.flushes == 1 and env.reloads == 1,
    "Apply must use DaylightUI 2.2.3 EditMode.Replace, flush storage, and reload")
assert(_G.OffhandDB.bridges.DaylightUI.rect == ns.signature())

-- Unspanned: the area is the whole screen and DaylightUI's own roll spot.
env.spanned = false
assert(env.geometry[ns]() == true)
p, rel, rp, x, y = PointOf(area, 2)
assert(x == W and y == H, "unspanned must cover the whole screen")
rx, ry = GameMovers.RollSlot()
assert(rx == 5 and ry == 6)
assert(Movers.DEFAULTS.box[1] == 100)
assert(Movers.DEFAULTS.pinned.ax == 10 and Movers.DEFAULTS.pinned.ay == -20)

-- DaylightUI 2.2.1 EditMode.ImportLayout fallback
ns = Setup({ legacyImportLayout = true })
env.base = { systems = {} }
SlashCmdList.OFFHANDDAYLIGHTUI("apply")
StaticPopupDialogs.OFFHAND_DAYLIGHTUI_APPLY.OnAccept()
assert(env.importedWith == "SHARE_LAYOUT_STRING" and env.wrote == 1 and env.reloads == 1,
    "Apply must still fall back to DaylightUI 2.2.1 EditMode.ImportLayout")
local UNGUARDED_TEXT = "DaylightUI's action bars and game frames are laid out for a different screen area than Offhand's game monitor. Move them onto it? (Rebuilds the DaylightUI Edit Mode layout and reloads.)"
assert(StaticPopupDialogs.OFFHAND_DAYLIGHTUI_APPLY.text == UNGUARDED_TEXT,
    "without DaylightUI's profile guard the prompt text must stay as it was")

-- DaylightUI 2.8.6 refuses Replace from other addons: Apply adds a profile.
local function said(text)
    for _, line in ipairs(env.chat) do
        if line:find(text, 1, true) then return true end
    end
    return false
end
local function guardedApply()
    SlashCmdList.OFFHANDDAYLIGHTUI("apply")
    StaticPopupDialogs.OFFHAND_DAYLIGHTUI_APPLY.OnAccept()
end

ns = Setup({ guardedProfiles = true })
env.base = { systems = {} }
SlashCmdList.OFFHANDDAYLIGHTUI("apply")
assert(StaticPopupDialogs.OFFHAND_DAYLIGHTUI_APPLY.text:find("profile", 1, true)
    and StaticPopupDialogs.OFFHAND_DAYLIGHTUI_APPLY.text ~= UNGUARDED_TEXT,
    "with DaylightUI's profile guard the prompt must say it adds a profile")
StaticPopupDialogs.OFFHAND_DAYLIGHTUI_APPLY.OnAccept()
db = ns.DB()
assert(#env.created == 1 and env.created[1] == "Main Offhand", "a guarded apply must create \"Main Offhand\" from \"Main\"")
assert(env.installed and env.installed[1] == env.base and env.installed[2] == "Main Offhand",
    "Install must get the layout table from Base and the new profile")
assert(env.assigned and env.assigned[1] == 2 and env.assigned[2] == "Main Offhand",
    "the character's current slot must be assigned the new profile")
assert(env.replacedWith == nil and not env.wrote, "a guarded apply must neither Replace nor Write")
assert(env.flushes == 1 and env.reloads == 1, "a guarded apply must flush and reload once")
assert(db.rect == ns.signature() and db.profiles[ns.signature()].Main == "Main Offhand",
    "a guarded apply must remember the rect and the profile made for it")
assert(said("Your profile Main is unchanged"), "a guarded apply must say the old profile is unchanged")

-- Again on the same monitor setup: the profile made earlier is used again.
env.assigned, env.installed, env.chosen = nil, nil, nil
guardedApply()
assert(#env.created == 1, "applying again must not create a second profile")
assert(env.assigned and env.assigned[1] == 2 and env.assigned[2] == "Main Offhand" and env.usedProfile == "Main Offhand",
    "applying again must switch to the profile made earlier and activate its layout")
assert(env.installed == nil and env.replacedWith == nil and not env.wrote and env.reloads == 2,
    "reusing the profile installs and writes nothing, then reloads")

-- Already on the earlier profile with its layout in place: nothing happens.
env.currentProfile = "Main Offhand"
env.ours = {}
assert(ns.layoutStale() == false)
guardedApply()
assert(#env.created == 1 and env.reloads == 2 and not env.wrote and said("nothing to move"),
    "already on the profile made for this monitor setup, an apply must add nothing and not reload")
-- Already on the earlier profile but its layout stale: a numbered one is made.
db.rect = "another rectangle"
assert(ns.layoutStale() == true)
guardedApply()
assert(#env.created == 2 and env.created[2] == "Main Offhand 2" and env.installed[2] == "Main Offhand 2",
    "on the earlier profile a stale apply must create \"Main Offhand 2\"")
assert(db.profiles[ns.signature()].Main == "Main Offhand 2", "the new profile replaces the remembered one")
-- No profile remembered (another monitor setup): the base name is "Main" again.
db.profiles = { previous = db.profiles[ns.signature()] }
env.currentProfile = "Main Offhand 2"
guardedApply()
assert(#env.created == 3 and env.created[3] == "Main Offhand 3",
    "a profile made for another monitor setup must take the next free number from its base name")
assert(env.replacedWith == nil and not env.wrote and env.reloads == 4)

-- Write rewrites every registered part of the current layout. The prompt
-- only authorized adding a copy, even when Create or Install fails.
local function guardedSetup()
    local bridge = Setup({ guardedProfiles = true })
    env.base = { systems = {} }
    return bridge
end

local function unchanged(bridge)
    assert(env.reloads == 0 and env.flushes == 0 and not env.wrote and not env.replacedWith)
    assert(not bridge.DB().rect and not said("switched this character"))
end

ns = guardedSetup()
env.maxLayouts, env.layouts = 1, { { layoutType = 1, layoutName = "Daylight" } }
guardedApply()
assert(#env.created == 0 and said("no room"))
unchanged(ns)

ns = guardedSetup()
env.createFails = "nope"
guardedApply()
assert(said("nope") and env.installed == nil)
unchanged(ns)

ns = guardedSetup()
env.installResult, env.installWhy = false, "refused"
guardedApply()
assert(said("refused") and env.assigned == nil and not ns.DB().profiles)
unchanged(ns)

for _, fail in ipairs({ function() return false end, function() error("assignment failed") end,
    function() end }) do
    ns = guardedSetup()
    local profiles = DaylightUI.Profiles
    local assign = profiles.Assign
    profiles.Assign = fail
    guardedApply()
    unchanged(ns)
    assert(env.usedProfile == "Main" and said("couldn't switch"))
    profiles.Assign = assign
    guardedApply()
    assert(#env.created == 1 and env.reloads == 1, "retry should reuse a successfully installed layout")
end

ns = guardedSetup()
DaylightUI.DB = { Pick = function() return "Main" end }
guardedApply()
unchanged(ns)
assert(env.chosen == "Main", "restore the previous assignment if it would not take effect after reload")

ns = guardedSetup()
DaylightUI.Profiles.CurrentSlot = function() error("unavailable") end
guardedApply()
assert(env.assigned == nil and #env.created == 0)
unchanged(ns)

ns = guardedSetup()
DaylightUI.DB = { PadUI = function() return true end }
env.pad = "Main"
guardedApply()
assert(env.assigned[1] == "pad", "leave the spec selection alone when using the controller profile")

ns = guardedSetup()
guardedApply()
env.assigned, env.chosen, env.chat, env.reloads, env.flushes = nil, nil, {}, 0, 0
ns.DB().rect = nil
DaylightUI.EditMode.UseProfile = function() return false, "unavailable" end
guardedApply()
assert(not env.assigned and said("unavailable"))
unchanged(ns)

ns = guardedSetup()
env.savedLayouts["Main Offhand"] = true
guardedApply()
assert(env.created[1] == "Main Offhand 2", "Install would just activate the orphaned layout")
env.savedLayouts["Main Offhand 2"], env.chosen = nil, nil
guardedApply()
assert(env.created[2] == "Main Offhand 3" and not env.usedProfile,
    "a missing saved layout must not be synthesized from the active one")

ns = guardedSetup()
env.currentProfile = "Custom Offhand 2"
guardedApply()
assert(env.created[1] == "Custom Offhand 2 Offhand", "a user-selected suffix is part of the original name")

-- A long profile name is cut so the new one fits.
ns = Setup({ guardedProfiles = true })
env.base = { systems = {} }
env.currentProfile = string.rep("a", 32)
env.profiles = { env.currentProfile }
guardedApply()
local long = env.created[1]
assert(type(long) == "string" and #long <= 32 and long:sub(-8) == " Offhand",
    "a profile made from a 32-character name must fit in 32 bytes and end in \" Offhand\"")

env.currentProfile, env.ours = long, {}
guardedApply()
assert(#env.created == 1 and env.reloads == 1, "repeat apply after truncation should do nothing")

ns = guardedSetup()
env.currentProfile = string.rep("a", 23) .. string.char(195, 169) .. "abcdef"
guardedApply()
assert(env.created[1] == string.rep("a", 23) .. " Offhand", "never split a UTF-8 code point")

-- The older DaylightOffhand addon still enabled: stand aside.
ns = Setup({ before = { function() _G.DaylightOffhandArea = Frame("DaylightOffhandArea") end } })
assert(ns.layout == false and ns.legacy == true)
assert(DaylightUI.Movers.Register == env.register, "the legacy addon's wraps must not be doubled")
assert(_G.OffhandDaylightUIArea == nil)
assert(env.addon.Bridges:Get("DaylightUI"))
env.addon.Bridges:Refresh("tick")
assert(next(env.addon.Bridges.errors) == nil)
assert(ns.Map:GetDiagnostics() == "DaylightMap=DaylightUI")
Fire("PLAYER_LOGIN")
assert(env.chat[#env.chat]:find("older DaylightOffhand addon", 1, true))
SlashCmdList.OFFHANDDAYLIGHTUI("")
assert(env.chat[#env.chat]:find("world map: DaylightMap=DaylightUI", 1, true))

-- The legacy rectangle is taken over once into OffhandDB.bridges.DaylightUI.
_G.OffhandDB.bridges = nil
_G.DaylightOffhandDB = { rect = "legacy" }
assert(ns.DB().rect == "legacy")

-- An Offhand without the bridge contract: inert.
ns = Setup({ offhand = {} })
assert(DaylightUI.Movers.Register == env.register and _G.OffhandDaylightUIArea == nil)
assert(SlashCmdList.OFFHANDDAYLIGHTUI == nil and #env.addon.Bridges:List() == 0)

-- ---------------------------------------------------------------------
-- DaylightUI 2.2.6 Unlock bar (pill + tab) & Cooldown Manager on L-shaped span
-- ---------------------------------------------------------------------
W, H = 4000, 2560
local lShapeRoot = {}
local lShapeCdmOpen = false
local lShapeGuides = {}
local lShapeChooser
ns = Setup({ before = { function()
    env.addon.MainhandGeometry = { GetCurrentRect = function()
        return { left = 1440, bottom = 6, right = 4000, top = 1446, width = 2560, height = 1440,
            screenWidth = 4000, screenHeight = 2560, isSpanned = true }
    end }
    env.addon.Viewport = { GetMetrics = function()
        return { isSpanned = true, workspaceLeft = 0, workspaceBottom = 0, workspaceRight = 1440, workspaceTop = 2560 }
    end }
    DaylightUI.DB = { Root = function() return lShapeRoot end }
    env.cdmEditor = {
        IsOpen = function() return lShapeCdmOpen end,
        Cursor = function() return 720, -554 end,
        Chooser = function() return lShapeChooser end,
        Draw = function() end,
    }
    env.cdmTether = {
        PointAt = function() return 720, -554 end,
    }
    local actionBars = { enabled = true, ns = { CdmEditor = env.cdmEditor, CdmTether = env.cdmTether } }
    local origGetModule = DaylightUI.GetModule
    DaylightUI.GetModule = function(self, name)
        if name == "ActionBars" then return actionBars end
        return origGetModule(self, name)
    end
    DaylightUI.Movers.FrameRects = function()
        return {
            { l = 2400, r = 2600, b = 500, t = 560 },
            { l = 2000, r = 2000, b = 1280, t = 1280 },
        }
    end
    DaylightUI.Movers.ShowGuides = function(gx, gy) lShapeGuides = { gx, gy } end
end } })
area = _G.OffhandDaylightUIArea
env.addon.Bridges:Refresh("layout")

-- Unlock bar pill (2.2.6): keeps Lock button attached to bar, redirects bar & tab onto area
local bar = CreateFrame("Frame", nil, UIParent)
bar:SetPoint("TOP", UIParent, "TOP", 0, -16)
local tab = CreateFrame("Frame", nil, UIParent)
tab:SetPoint("TOP", UIParent, "TOP", 0, -4)
local lockBtn = CreateFrame("Frame", nil, bar)
lockBtn:SetPoint("LEFT", bar, "LEFT", 8, 0)
lockBtn.bar, lockBtn.tab = bar, tab
DaylightUI.Movers.LockButton = function() return lockBtn end
env.on.UnlockChanged(true)
local lp, lrel, lrp, lx, ly = PointOf(lockBtn)
assert(lp == "LEFT" and lrel == bar and lrp == "LEFT" and lx == 8 and ly == 0,
    "Lock button must stay anchored inside b.bar on DaylightUI 2.2.6")
local bp, brel, brp, bx, by = PointOf(bar)
assert(bp == "TOP" and brel == area and brp == "TOP" and bx == 0 and by == -16,
    "default unlock bar must anchor to game area TOP (0, -16)")
local tp, trel, trp, tx, ty = PointOf(tab)
assert(tp == "TOP" and trel == area and trp == "TOP" and tx == 0 and ty == -4,
    "folded Show tab must anchor to game area TOP (0, -4)")

-- Dragged unlock bar onto Mainhand or Offhand stays at exact UIParent spot; dead-void spot is rescued
lShapeRoot.unlockBarSpot = { 720, -1660 } -- (2720, 900) inside Mainhand
bar:SetPoint("TOP", UIParent, "TOP", 720, -1660)
bp, brel, brp, bx, by = PointOf(bar)
assert(brel == UIParent and bx == 720 and by == -1660,
    "unlock bar dragged onto Mainhand must keep its exact UIParent drop position")
lShapeRoot.unlockBarSpot = { -1280, -560 } -- (720, 2000) inside Offhand
bar:SetPoint("TOP", UIParent, "TOP", -1280, -560)
bp, brel, brp, bx, by = PointOf(bar)
assert(brel == UIParent and bx == -1280 and by == -560,
    "unlock bar dragged onto Offhand must keep its exact UIParent drop position")
lShapeRoot.unlockBarSpot = { 0, -16 } -- (2000, 2544) inside L-shaped void above Mainhand!
bar:SetPoint("TOP", UIParent, "TOP", 0, -16)
bp, brel, brp, bx, by = PointOf(bar)
assert(brel == area and bx == 0 and by == -16,
    "unlock bar saved in L-shaped dead void must rescue to game area TOP (0, -16)")
lShapeRoot.unlockBarSpot = nil

-- Legacy 2.2.1 Lock button without b.bar still anchors to area
local legacyBtn = CreateFrame("Frame", nil, UIParent)
legacyBtn:SetPoint("TOP", UIParent, "TOP", 0, -16)
DaylightUI.Movers.LockButton = function() return legacyBtn end
env.on.UnlockChanged(true)
lp, lrel, lrp, lx, ly = PointOf(legacyBtn)
assert(lp == "TOP" and lrel == area and lrp == "TOP" and lx == 0 and ly == -16,
    "legacy 2.2.1 standalone Lock button must still anchor to game area")

-- Cooldown Manager editor overlay, Cursor, Tether.PointAt, FrameRects, ShowGuides, Chooser, IsEditModeActive
local cdmOverlay = CreateFrame("Frame", "DaylightUICdmEditor", UIParent)
cdmOverlay:SetAllPoints(UIParent)
assert(cdmOverlay.all == area, "DaylightUICdmEditor must cover the game area so pill/banner/tray stay on Mainhand")
cdmOverlay.shown = true
function cdmOverlay:IsShown() return self.shown end
assert(env.addon.Bridges:IsEditModeActive() == true, "IsEditModeActive must pause generic selection during CDM editor")
cdmOverlay.shown = false
assert(env.addon.Bridges:IsEditModeActive() == false)

local cx, cy = env.cdmEditor.Cursor()
assert(cx == 0 and cy == 0, "CdmEditor.Cursor must shift from UIParent center to Mainhand center")
local tx2, ty2 = env.cdmTether.PointAt()
assert(tx2 == 0 and ty2 == 0, "CdmTether.PointAt must shift from UIParent center to Mainhand center")
local rects = DaylightUI.Movers.FrameRects()
assert(rects[1].l == 2400 - 720 and rects[1].r == 2600 - 720 and rects[1].b == 500 + 554 and rects[1].t == 560 + 554,
    "Movers.FrameRects must shift frame rects into CdmEditor's Mainhand offset space")
assert(rects[2].l == 2000 and rects[2].r == 2000 and rects[2].b == 1280 and rects[2].t == 1280,
    "Movers.FrameRects center crosshair must map to Mainhand center")
lShapeCdmOpen = false
DaylightUI.Movers.ShowGuides(1680, 1054)
assert(lShapeGuides[1] == 1680 and lShapeGuides[2] == 1054,
    "ShowGuides must stay unshifted while CDM editor is closed")
lShapeCdmOpen = true
DaylightUI.Movers.ShowGuides(1680, 1054)
assert(lShapeGuides[1] == 2400 and lShapeGuides[2] == 500,
    "ShowGuides must shift back to screen coordinates while CDM editor is open")

lShapeChooser = CreateFrame("Frame", nil, cdmOverlay)
lShapeChooser:SetPoint("TOP", cdmOverlay, "CENTER", 0, -700)
env.cdmEditor.Draw()
local chp, chrel, chrp, chx, chy = PointOf(lShapeChooser)
assert(chp == "TOP" and chrel == cdmOverlay and chrp == "CENTER" and chx == 0 and chy == -720 + 136,
    "CDM Icon/Bar chooser must clamp inside game area height when clicking bottom tray spells")

-- Bridge HUD alignment & reset actions for Offhand Settings
local resetAllCalls = 0
DaylightUI.Movers.ResetAll = function() resetAllCalls = resetAllCalls + 1 end
local hudActions = env.addon.Bridges:GetHUDLayoutActions()
assert(type(hudActions) == "table" and #hudActions == 1 and hudActions[1].id == "DaylightUI",
    "DaylightUI bridge must expose HUD alignment actions when layout support is active")
assert(type(hudActions[1].onPrimary) == "function" and type(hudActions[1].onSecondary) == "function")
hudActions[1].onSecondary()
assert(StaticPopupDialogs.OFFHAND_DAYLIGHTUI_RESET_MOVERS and StaticPopupDialogs.OFFHAND_DAYLIGHTUI_RESET_MOVERS.OnAccept,
    "Reset DaylightUI positions action must open confirmation popup")
StaticPopupDialogs.OFFHAND_DAYLIGHTUI_RESET_MOVERS.OnAccept()
assert(resetAllCalls == 1, "Confirming Reset DaylightUI positions must call DaylightUI.Movers.ResetAll()")

-- DaylightUI_ActionBars 2.2.6 and 2.2.7 register the holders while loading.
-- Exercise both stacked arrangements and the full-screen center coordinates
-- DaylightUI reapplies when it saves a drag or a typed position.
for _, bottom in ipairs({ 0, H / 3 }) do
    local bar, proxyFrame
    local ns = Setup({
        gameRect = { left = 0, bottom = bottom, right = W, top = bottom + H * 2 / 3,
            screenWidth = W, screenHeight = H, isSpanned = true },
        before = { function()
            bar = CreateFrame("Frame", "DaylightUIBar1", UIParent)
            bar.protected = true
            DaylightUI.Movers.Register(bar, "actionbars.main", "Action Bar 1",
                function() return { "BOTTOM", "UIParent", "BOTTOM", 0, 20 } end)
            bar:SetPoint("CENTER", UIParent, "CENTER", 0, -180)
            proxyFrame = CreateFrame("Frame", "DaylightUIProxyMover", UIParent)
            DaylightUI.Movers.Register(proxyFrame, "proxy.custom", "Proxy Mover", nil, { proxy = true })
            proxyFrame:SetPoint("CENTER", UIParent, "CENTER", 12, -44)
        end },
    })
    local point, relativeTo, relativePoint, x, y = PointOf(bar)
    assert(point == "CENTER" and relativeTo == UIParent and relativePoint == "CENTER" and x == 0 and y == -180,
        "the load-time sweep must preserve the saved position of an already registered action bar")
    local _, proxyAnchor, _, px, py = PointOf(proxyFrame)
    assert(proxyAnchor == UIParent and px == 12 and py == -44,
        "pre-registered proxy movers must not be redirected by Sweep")
    local lateProxy = CreateFrame("Frame", "DaylightUILateProxy", UIParent)
    DaylightUI.Movers.Register(lateProxy, "proxy.late", "Late Proxy", nil, { proxy = true })
    lateProxy:SetPoint("CENTER", UIParent, "CENTER", -18, 22)
    local _, lateAnchor, _, lpx, lpy = PointOf(lateProxy)
    assert(lateAnchor == UIParent and lpx == -18 and lpy == 22,
        "runtime-registered proxy movers must stay in UIParent coordinates")
    local default = DaylightUI.Movers.Get("actionbars.main").default()
    assert(default[2] == ns.AREA and default[5] == 20, "the vendor's reset path still uses Mainhand defaults")
    for _, position in ipairs({ { 35, -240 }, { -22, 65 }, { -22, 65 } }) do
        bar:ClearAllPoints()
        bar:SetPoint("CENTER", UIParent, "CENTER", position[1], position[2])
        ns.Sweep()
        local _, anchor, _, offsetX, offsetY = PointOf(bar)
        assert(anchor == UIParent and offsetX == position[1] and offsetY == position[2],
            "drag, numeric adjustment and subsequent sweeps must stay in DaylightUI's coordinate space")
    end

    -- Vertical-stack Edit Mode staleness (unaligned layout vs aligned layout)
    local stackedMain = { anchorInfo = { point = "BOTTOM", relativePoint = "BOTTOM", offsetX = 0, offsetY = 26 } }
    env.ours = { main = stackedMain }
    local stackedDB = ns.DB()
    stackedDB.rect = nil
    assert(ns.layoutStale() == true,
        "unaligned vertical stack must report stale whether Mainhand is on top or bottom")
    if bottom > 0 then
        stackedMain.anchorInfo.offsetY = bottom + 26
        assert(ns.layoutStale() == false and stackedDB.rect == ns.signature(),
            "vertically shifted top-Mainhand layout must be recognized as aligned and remembered")
    else
        stackedDB.rect = ns.signature()
        assert(ns.layoutStale() == false,
            "aligned bottom-Mainhand layout must stay non-stale once its rect signature is saved")
    end

    -- Vertical-stack Scenes (fishing/crafting & campfire): full-width stacked monitors must still count as spanned!
    local stackedArea = _G.OffhandDaylightUIArea
    stackedArea.w, stackedArea.h = W, H * 2 / 3
    stackedArea.GetWidth = function(self) return self.w end
    stackedArea.GetHeight = function(self) return self.h end
    local fish = CreateFrame("Frame", "DaylightUIFishScene", UIParent)
    fish.w, fish.h, fish.line = W, H, 120
    local fire = CreateFrame("Frame", "DaylightUICampfire", UIParent)
    fire.w, fire.h = W, H
    local qolScene = { Cast = function() end, Craft = function() end }
    local qolFire = { Check = function() end }
    local origMod = DaylightUI.GetModule
    DaylightUI.GetModule = function(self, name)
        if name == "QoL" then return { ns = { Fishing = { Scene = qolScene }, Campfire = qolFire } } end
        return origMod(self, name)
    end
    ns.SceneRefresh()
    ns.FireRefresh()
    qolScene.Cast()
    assert(fish.all == stackedArea and math.abs(fish.h - H * 2 / 3) < 0.5 and math.abs(fish.line - 80) < 0.5,
        "vertical-stack fishing/crafting scene must anchor to game area and scale height/waterline")
    assert(fire.all == stackedArea and math.abs(fire.h - H * 2 / 3) < 0.5,
        "vertical-stack campfire scene must anchor to game area and refit height")
end

-- DaylightUI 2.6 Last Light death scene (DaylightUI_QoL LastLight.lua): its
-- OnUpdate paints from UIParent's size every frame; the bridge's hook after it
-- repaints the same pieces for the game rectangle. The mock paint below is
-- written for this test from what the vendor's paint computes.
do
    local function Tex()
        local t = { points = {}, w = 0, h = 0, shown = true, alpha = 1 }
        function t:ClearAllPoints() self.points = {} end
        function t:SetPoint(...) self.points[#self.points + 1] = { ... } end
        function t:SetSize(w, h) self.w, self.h = w, h end
        function t:GetWidth() return self.w end
        function t:SetShown(on) self.shown = on and true or false end
        function t:IsShown() return self.shown end
        function t:SetAlpha(a) self.alpha = a end
        return t
    end
    local K = { OPEN = 0.90, TIGHT = 0.42, BELOW = 0.08, POOL_SIZE = 0.22, SWAY = 10 }
    -- The vendor's paint for a width and height, as numbers to compare against.
    local function expected(w, h, level, breath)
        local r = w * (K.OPEN - (K.OPEN - K.TIGHT) * level) + breath
        local below = h * K.BELOW
        local topH = math.max(0, h / 2 + below - r)
        local botH = math.max(0, h / 2 - below - r)
        local sideW = math.max(0, w / 2 - r)
        return { r = r, below = below, topH = topH, botH = botH, sideW = sideW,
            midH = math.max(0, h - topH - botH), pool = w * K.POOL_SIZE * 2 }
    end
    local MOTE = { age = 1.5, life = 4, sway = 0.9, phase = 1.2 }

    -- spanned: { left, bottom, right, top } of the game rectangle, or nil for one screen.
    local function Scene(sw, sh, rect, opts)
        opts = opts or {}
        W, H = sw, sh
        _G.DaylightUILastLight = nil   -- each case is a fresh client: the scene isn't built yet
        local L = { OPEN = K.OPEN, TIGHT = K.TIGHT, BELOW = K.BELOW, POOL_SIZE = K.POOL_SIZE, SWAY = K.SWAY,
            light = { level = 1, dark = 0.6 } }
        if opts.noLight then L.light = nil end
        local nsL = Setup({ gameRect = rect and { left = rect[1], bottom = rect[2], right = rect[3], top = rect[4],
            screenWidth = sw, screenHeight = sh, isSpanned = true } or nil })
        if not rect then env.spanned = false end
        local origMod = DaylightUI.GetModule
        DaylightUI.GetModule = function(self, name)
            if name == "QoL" then return { ns = { LastLight = L } } end
            return origMod(self, name)
        end
        local areaL = _G.OffhandDaylightUIArea
        if rect then
            areaL.GetWidth = function() return rect[3] - rect[1] end
            areaL.GetHeight = function() return rect[4] - rect[2] end
        end
        env.addon.Bridges:Refresh("layout")
        -- Built the vendor's way: CreateFrame, SetAllPoints, the pieces, then SetScript.
        local f = CreateFrame("Frame", "DaylightUILastLight", UIParent)
        f:SetAllPoints(UIParent)
        if not opts.noVignette then f.vignette = Tex() end
        f.sides = { top = Tex(), bottom = Tex(), left = Tex(), right = Tex() }
        f.pool, f.ring = Tex(), Tex()
        f.motes = { { tex = Tex() } }
        f:SetScript("OnUpdate", function()
            local w, h = UIParent:GetWidth(), UIParent:GetHeight()
            local e = expected(w, h, L.light and L.light.level or 0, 1.5)
            if f.vignette then
                f.vignette:ClearAllPoints()
                f.vignette:SetPoint("CENTER", f, "CENTER", 0, -e.below)
                f.vignette:SetSize(e.r * 2, e.r * 2)
            end
            local s = f.sides
            s.top:ClearAllPoints(); s.top:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0); s.top:SetSize(w, e.topH)
            s.bottom:ClearAllPoints(); s.bottom:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0); s.bottom:SetSize(w, e.botH)
            s.left:ClearAllPoints(); s.left:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -e.topH); s.left:SetSize(e.sideW, e.midH)
            s.right:ClearAllPoints(); s.right:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -e.topH); s.right:SetSize(e.sideW, e.midH)
            s.top:SetShown(e.topH >= 1); s.bottom:SetShown(e.botH >= 1)
            s.left:SetShown(e.sideW >= 1 and e.midH >= 1); s.right:SetShown(e.sideW >= 1 and e.midH >= 1)
            f.w, f.h, f.below = w, h, e.below
            local m = f.motes[1]
            m.x, m.y, m.rise = w / 2 + 40, h / 2 - e.below - h * 0.05, h * 0.2
            m.age, m.life, m.sway, m.phase = MOTE.age, MOTE.life, MOTE.sway, MOTE.phase
            m.tex:ClearAllPoints()
            m.tex:SetPoint("CENTER", f, "BOTTOMLEFT", m.x + math.sin(m.age * m.sway + m.phase) * K.SWAY,
                m.y + m.rise * m.age / m.life)
            f.ring:ClearAllPoints(); f.ring:SetPoint("CENTER", f, "CENTER", 0, -e.below); f.ring:SetSize(w * 0.1, w * 0.1)
            f.pool:ClearAllPoints(); f.pool:SetPoint("CENTER", f, "CENTER", 0, -e.below); f.pool:SetSize(e.pool, e.pool)
        end)
        assert(f.hooked.OnUpdate == nil, "the hook must wait until the vendor's own OnUpdate is set")
        for _, fn in ipairs(env.timers) do fn() end
        assert(type(f.hooked.OnUpdate) == "function", "the deferred fit must hook the scene's OnUpdate")
        f.scripts.OnUpdate(f, 0.016)
        f.hooked.OnUpdate(f, 0.016)
        return f, nsL, areaL
    end

    local function near(a, b) return type(a) == "number" and type(b) == "number" and math.abs(a - b) < 0.001 end
    local function checkFitted(f, rect, sw, sh, label)
        local gw, gh = rect[3] - rect[1], rect[4] - rect[2]
        local e = expected(gw, gh, 1, 1.5)
        assert(f.all == _G.OffhandDaylightUIArea, label .. ": the scene must cover the game area")
        local v = f.vignette
        assert(near(v.w, e.r * 2) and near(v.h, e.r * 2) and v.points[1][1] == "CENTER" and v.points[1][2] == f
            and near(v.points[1][5], -e.below), label .. ": the shade must be sized and placed for the game rectangle")
        local s = f.sides
        assert(near(s.top.w, gw) and near(s.top.h, e.topH) and near(s.bottom.w, gw) and near(s.bottom.h, e.botH)
            and near(s.left.w, e.sideW) and near(s.left.h, e.midH) and near(s.right.w, e.sideW) and near(s.right.h, e.midH)
            and near(s.left.points[1][5], -e.topH), label .. ": the fills must be sized for the game rectangle")
        assert(s.top.shown == (e.topH >= 1) and s.bottom.shown == (e.botH >= 1)
            and s.left.shown == (e.sideW >= 1 and e.midH >= 1) and s.right.shown == s.left.shown
            and s.top.alpha == 0.6, label .. ": the fills show where the shade's art doesn't reach")
        assert(near(f.pool.w, e.pool) and near(f.pool.points[1][5], -e.below), label .. ": the pool must fit the game rectangle")
        assert(near(f.ring.w, gw * 0.1) and near(f.ring.points[1][5], -e.below), label .. ": the ring must scale with the width")
        local mp = f.motes[1].tex.points[1]
        local mx = (sw / 2 + 40) * gw / sw + math.sin(MOTE.age * MOTE.sway + MOTE.phase) * K.SWAY
        local my = (sh / 2 - sh * K.BELOW - sh * 0.05 + sh * 0.2 * MOTE.age / MOTE.life) * gh / sh
        assert(mp[1] == "CENTER" and mp[2] == f and mp[3] == "BOTTOMLEFT" and near(mp[4], mx) and near(mp[5], my),
            label .. ": a mote must keep its share of the game rectangle")
        assert(f.w == sw and f.h == sh and near(f.below, sh * K.BELOW),
            label .. ": f.w, f.h and f.below must stay as the vendor wrote them")
        assert(near(f.motes[1].x, sw / 2 + 40), label .. ": the mote's own numbers must not be rewritten")
    end

    for _, case in ipairs({
        { 5120, 1440, { 0, 0, 2560, 1440 }, "game on the left half" },
        { 5120, 1440, { 2560, 0, 5120, 1440 }, "game on the right half" },
        { 2560, 2880, { 0, 0, 2560, 1440 }, "stacked, game below" },
    }) do
        local f = Scene(case[1], case[2], case[3])
        checkFitted(f, case[3], case[1], case[2], case[4])
        -- The next vendor frame paints from UIParent again; the hook fits it again.
        f.scripts.OnUpdate(f, 0.016)
        f.hooked.OnUpdate(f, 0.016)
        checkFitted(f, case[3], case[1], case[2], case[4] .. " (next frame)")
    end

    -- Unspanned: nothing to correct; every piece stays as the vendor painted it.
    local f = Scene(2560, 1440, nil)
    local e = expected(2560, 1440, 1, 1.5)
    assert(f.all == UIParent and near(f.vignette.w, e.r * 2) and near(f.vignette.points[1][5], -e.below)
        and near(f.sides.top.h, e.topH) and near(f.pool.w, e.pool) and near(f.ring.w, 256)
        and f.w == 2560 and f.h == 1440, "unspanned, the Last Light scene must be left as DaylightUI painted it")

    -- A later version without light or vignette: covered, nothing else, no error.
    for _, opts in ipairs({ { noLight = true }, { noVignette = true } }) do
        local g = Scene(5120, 1440, { 0, 0, 2560, 1440 }, opts)
        assert(g.all == _G.OffhandDaylightUIArea and near(g.pool.w, 5120 * K.POOL_SIZE * 2),
            "without the light or the shade the scene is only moved onto the game area")
        assert(next(env.addon.Bridges.errors) == nil)
    end
end

-- DaylightUIChatDrawer (pop-out whisper card) saves UIParent-center offsets;
-- Placement redirect must never rebase it onto area or it climbs on each save/layout.
do
    W, H = 4000, 2560
    local nsChat = Setup({ gameRect = { left = 1440, bottom = 6, right = 4000, top = 1446,
        width = 2560, height = 1440, screenWidth = W, screenHeight = H, isSpanned = true } })
    local drawer = CreateFrame("Frame", "DaylightUIChatDrawer", UIParent)
    for _, pt in ipairs({ { 120, -300 }, { 120, -300 }, { -400, 250 } }) do
        drawer:ClearAllPoints()
        drawer:SetPoint("CENTER", UIParent, "CENTER", pt[1], pt[2])
        nsChat.Sweep()
        local p, rel, rp, x, y = PointOf(drawer)
        assert(p == "CENTER" and rel == UIParent and rp == "CENTER" and x == pt[1] and y == pt[2],
            "DaylightUIChatDrawer must remain anchored to UIParent center without climbing")
    end

    -- Keep current (OnAlt) persists dismissedRect for this monitor signature so
    -- ns.Check does not keep re-prompting on every /reload, while changing geometry
    -- or applying clears/overrides it.
    env.ours = { main = { anchorInfo = { point = "BOTTOM", relativePoint = "BOTTOM", offsetX = 0, offsetY = 0 } } }
    local dbChat = nsChat.DB()
    dbChat.rect = nil
    dbChat.dismissedRect = nil
    env.popup = nil
    SlashCmdList.OFFHANDDAYLIGHTUI("apply")
    assert(env.popup == "OFFHAND_DAYLIGHTUI_APPLY"
        and StaticPopupDialogs.OFFHAND_DAYLIGHTUI_APPLY.button3 == "Keep current"
        and type(StaticPopupDialogs.OFFHAND_DAYLIGHTUI_APPLY.OnAlt) == "function",
        "DaylightUI apply dialog must expose a persistent Keep current button")
    StaticPopupDialogs.OFFHAND_DAYLIGHTUI_APPLY.OnAlt()
    assert(dbChat.dismissedRect == nsChat.signature() and env.flushes >= 1,
        "Keep current must persist dismissedRect and flush DB")
    local actions = env.addon.Bridges:Get("DaylightUI"):GetHUDLayoutActions()
    assert(actions and actions[1].status:find("muted", 1, true),
        "HUD alignment status must reflect muted prompt while still allowing manual align")
    -- Simulate reload: Check() must not show the popup while dismissedRect matches.
    env.popup = nil
    env.timers = {}
    nsChat.Check()
    while #env.timers > 0 do
        local fn = table.remove(env.timers, 1)
        fn()
    end
    assert(env.popup == nil, "Check() must stay quiet across reloads when Keep current was chosen for this geometry")
    -- Apply clears dismissedRect when the user later opts in manually.
    StaticPopupDialogs.OFFHAND_DAYLIGHTUI_APPLY.OnAccept()
    assert(dbChat.dismissedRect == nil and dbChat.rect == nsChat.signature(),
        "Apply must clear dismissedRect and record the aligned rect")
end

-- DaylightUI 3.0.2 Unlock and raid test. Replay the observed 5120x1440
-- client, then the maximized 2560x1369 client, with scaled UIParent units.
do
    local scale = 1.21875
    local rect = { left = 2560 / scale, bottom = 0, right = 5120 / scale, top = 1440 / scale,
        screenWidth = 5120 / scale, screenHeight = 1440 / scale, isSpanned = true }
    local root = { unlockBarSpot = { 565.3327, -924.2821 } }
    local leader = { db = { leader = { opens = "auto" } }, Side = function() return "left", true end }
    local window = { Place = function() end }
    local lock = {}
    local function box(w, h, k)
        local frame = Frame(nil, UIParent)
        frame.width, frame.height = w, h
        function frame:GetEffectiveScale() return scale * (k or 1) end
        function frame:IsShown() return true end
        function frame:GetCenter()
            local _, _, on, x, y = self:GetPoint()
            if on == "CENTER" then
                x, y = x + UIParent.width / (2 * (k or 1)), y + UIParent.height / (2 * (k or 1))
            end
            -- A proxy over a hidden frame with no centre starts at (0,0).
            return math.max(w / 2, x), math.max(h / 2, y)
        end
        return frame
    end
    Setup({gameRect = rect, before = {function()
        UIParent.width, UIParent.height = rect.right, rect.top
        function UIParent:GetEffectiveScale() return scale end
        DaylightUI.DB = { Root = function() return root end }
        DaylightUI.GetModule = function(_, name)
            if name == "UnitFrames" then return { ns = { Leader = leader } } end
            if name == "Bags" then return { ns = { Window = window } } end
        end
        DaylightUI.Movers.PlaceHandle = function() end
        DaylightUI.Movers.LockButton = function() return lock end
        DaylightUI.TestBox = { Place = function() end, frame = box(644, 146), Unlock = { frame = box(694, 124) } }
        lock.bar = box(730, 46)
        lock.bar:SetPoint("TOP", UIParent, "TOP", unpack(root.unlockBarSpot))
        env.addon.Viewport = { GetMetrics = function()
            return {isSpanned = true, workspaceLeft = 0, workspaceBottom = 0,
                workspaceRight = rect.left, workspaceTop = rect.top}
        end }
    end}})
    local movers = DaylightUI.Movers
    local function xPixel(frame) return frame:GetCenter() * frame:GetEffectiveScale() end
    local function near(a, b) return math.abs(a - b) < .2 end
    local function savedUnit(key, saved, k)
        local frame = box(16, 44, k)
        frame.protected = true
        movers.Register(frame, key, "", nil)
        frame:SetPoint("CENTER", UIParent, "CENTER", saved[1] / k, saved[2] / k)
        env.on.MoverApplied(key)
        return frame
    end
    local saved = { -828.3419, 522.4251 }
    leader.tab = savedUnit("unitframes.leader", saved, 1)
    assert(near(xPixel(leader.tab), 3840 + saved[1] * scale), "leader tab must use Mainhand centre")
    env.on.MoverApplied("unitframes.leader")
    assert(near(xPixel(leader.tab), 3840 + saved[1] * scale) and saved[1] == -828.3419)
    assert(leader.Side(leader.tab) == "right", "the automatic drawer must open into Mainhand")
    leader.db.leader.opens = "left"
    assert(leader.Side(leader.tab) == "left", "keep the explicit side")
    assert(near(xPixel(savedUnit("unitframes.player", {-215, -40}, 1.25)), 3840 - 215 * scale))
    assert(near(xPixel(savedUnit("unitframes.player", {700, -40}, 1)), 2560 + 700 * scale))
    env.combat = true
    assert(near(xPixel(savedUnit("unitframes.target", {-200, -40}, 1)), 2560 - 200 * scale))
    env.combat = false
    movers.unlocked = true
    env.on.UnlockChanged(true)
    local function proxy(key, x, y, w, h, visible)
        local handle = box(w, h)
        handle:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
        local native = {IsVisible = function() return visible end}
        movers.PlaceHandle({key = key, proxy = true, frame = native}, handle, true)
        return xPixel(handle)
    end
    for _, kind in ipairs({"bank", "viewer"}) do
        local f = box(540, 160)
        f.kind = kind
        movers.Register(f, "bags." .. kind, "", nil, {proxy = true})
        local x = kind == "viewer" and 2560 or 2708
        f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, 875)
        window.Place(f)
        assert(near(xPixel(f), x + 1280), "window must agree with corrected handle")
        assert(near(proxy("bags." .. kind, x, 1120, 540, 160), xPixel(f)))
        assert(near(proxy("bags." .. kind, 600, 1120, 540, 160), 600), "preserve workspace window")
    end
    assert(near(proxy("bags.bag", 1161, 355, 429, 582), 1161))
    assert(near(proxy("game.MirrorTimerContainer", 2560, 1300, 220, 30), 3840))
    assert(near(proxy("game.MirrorTimerContainer", 2560, 1300, 220, 30, true), 2560))
    assert(near(proxy("game.TicketStatusFrame", 0, 0, 200, 40), 2560 + scale * 100))
    local function checkPanels()
        DaylightUI.testMode = true
        DaylightUI.TestBox.Place()
        local _, rel, _, x, y = lock.bar:GetPoint()
        assert(rel == UIParent and near(x, root.unlockBarSpot[1]) and UIParent.height + y >= 46 + 124 + 146 + 12 - .01,
            "the test panel must fit below the lock bar and filters")
        DaylightUI.testMode = false
        env.on.TestModeChanged(false)
        assert(near(select(5, lock.bar:GetPoint()), -924.2821) and root.unlockBarSpot[2] == -924.2821,
            "closing the test must restore the saved unlock bar")
    end
    checkPanels()
    env.spanned = false
    scale = 1369 / 1200
    UIParent.width, UIParent.height = 2560 / scale, 1200
    checkPanels()
    assert(near(xPixel(savedUnit("unitframes.leader", saved, 1)), 1280 + saved[1] * scale))
    root.unlockBarSpot = {565.333, -924}
    lock.bar:SetPoint("TOP", UIParent, "TOP", unpack(root.unlockBarSpot))
    env.spanned = true
    scale = 1.21875
    UIParent.width, UIParent.height = rect.screenWidth, rect.screenHeight
    lock.bar:SetPoint("TOP", UIParent, "TOP", unpack(root.unlockBarSpot))
    assert(near(select(4, lock.bar:GetPoint()), 1280 / scale + 565.333), "single-window toolbar follows Mainhand centre")
    local originalRight = rect.right
    rect.left, rect.right = 0, rect.left
    lock.bar:SetPoint("TOP", UIParent, "TOP", unpack(root.unlockBarSpot))
    assert(near(select(4, lock.bar:GetPoint()), -1280 / scale + 565.333), "same saved toolbar follows left Mainhand")
    rect.left, rect.right = rect.right, originalRight
    root.unlockBarSpot = {-800, -200}
    lock.bar:SetPoint("TOP", UIParent, "TOP", unpack(root.unlockBarSpot))
    assert(near(select(4, lock.bar:GetPoint()), -800), "a new toolbar drag stays in the workspace")
end

-- DaylightUI 2.2.6 stores the Timer Bars mover as a center offset in UIParent
-- units, then writes the native system as a top anchor. A skin is a child of
-- that system. Reading or moving the Blizzard frame is unnecessary here.
do
    local width, height = 3900.8, 1097.2
    local rect = {left = 0, bottom = 0, right = width / 2, top = height,
        screenWidth = width, screenHeight = height, isSpanned = true}
    Setup({gameRect = rect})
    UIParent.width, UIParent.height = width, height
    Enum.EditModeSystem.TimerBars = 37
    local gm, movers, em = DaylightUI.GameMovers, DaylightUI.Movers, DaylightUI.EditMode
    local spec = {name = "MirrorTimerContainer", system = "TimerBars", top = true, minW = 220, minH = 30}
    gm.EDIT_FRAMES = {spec}
    local saved, scale = nil, 1.5
    gm.Key = function(name) return "game." .. name end
    gm.Spot = function(name)
        if saved and name == spec.name then return saved[1], saved[2] end
    end
    movers.Scale = function(key) assert(key == gm.Key(spec.name)); return scale end
    movers.SizeOf = function(key)
        assert(key == gm.Key(spec.name))
        return spec.minW * scale, spec.minH * scale
    end
    local timer = {system = Enum.EditModeSystem.TimerBars}
    local function check(x, y, dx, dy, message, entry, relativeTo)
        local _, _, actualX, actualY = em.Anchor(entry or timer, "TOP", "TOP", x, y, relativeTo)
        assert(math.abs(actualX - x - dx) < 0.0001 and math.abs(actualY - y - dy) < 0.0001, message)
    end
    local function checkSaved(centerX, centerY, dx, dy, message)
        saved = {centerX, centerY}
        local top = centerY - height / 2 + spec.minH * scale / 2
        check(centerX, top, dx, dy, message)
        assert(saved[1] == centerX and saved[2] == centerY, "the saved handle position must stay in UIParent units")
    end

    check(0, -100, -975.2, 0, "the stock timer anchor is translated to Mainhand")
    checkSaved(-975.2, 0, 0, 0, "the reporter's saved x must stay -975.2 on successive writes")
    checkSaved(-975.2, 0, 0, 0, "writing the layout again must be idempotent")
    check(-975.2, -100, -975.2, 0, "an unrelated top anchor for the same system still translates")
    check(-975.2, -height / 2 + 22.5, -975.2, 0, "other systems keep their stock offset", {system = 7})
    check(20, -100, 0, 0, "an explicit relative frame keeps its native anchor", timer, "OtherFrame")
    checkSaved(-50, 0, -975.2, 0, "the scaled bar straddling the seam follows stock projection")
    checkSaved(500, 0, -975.2, 0, "a saved spot outside Mainhand follows stock projection")
    rect.left, rect.right = width / 2, width
    checkSaved(975.2, 0, 0, 0, "Mainhand on the right retains a positive saved offset")
    check(0, -100, 975.2, 0, "a stock anchor follows Mainhand onto the right")

    rect.left, rect.right, rect.top = 0, width, height / 2
    checkSaved(0, -height / 4, 0, 0, "the saved timer stays on the bottom monitor")
    checkSaved(0, -1, 0, -height / 2, "a scaled handle partially above Mainhand follows stock projection")
    rect.bottom, rect.top = height / 2, height
    checkSaved(0, height / 4, 0, 0, "the saved timer stays on the upper monitor")
    env.spanned = false
    checkSaved(0, -1, 0, 0, "single-screen positions do not move")
end

-- DaylightUI_ActionBars reads the saved bottom-center offset for both layout
-- and drag start. Its own clamp uses UIParent, even when its overlay is smaller.
do
    W, H = 2101, 1772
    local rect = { left = 0, bottom = 590, right = 2101, top = 1772,
        screenWidth = W, screenHeight = H, isSpanned = true }
    local saved, overlay, tray
    local ed = {
        TrayAt = function()
            if saved then return saved.x, saved.y end
            return 0, 16
        end,
        Overlay = function() return overlay end,
        Tray = function() return tray end,
        IsOpen = function() return overlay ~= nil end,
    }
    local function vendorOffset()
        local mx = math.max(0, (UIParent:GetWidth() - tray:GetWidth()) / 2)
        local my = math.max(0, UIParent:GetHeight() - tray:GetHeight())
        local x, y = ed.TrayAt()
        return math.max(-mx, math.min(mx, x)), math.max(0, math.min(my, y))
    end
    ed.Draw = function()
        if not tray then return end
        local x, y = vendorOffset()
        tray:ClearAllPoints()
        tray:SetPoint("BOTTOM", overlay, "BOTTOM", x, y)
    end
    local function registerEditor()
        local getModule = DaylightUI.GetModule
        DaylightUI.GetModule = function(self, name)
            if name == "ActionBars" then return { ns = { CdmEditor = ed } } end
            return getModule(self, name)
        end
    end
    _G.DaylightUICdmEditor = nil
    local bridge = Setup({ gameRect = rect, before = { registerEditor } })
    bridge.RefreshLayout()
    saved = { x = 40, y = 1500 }
    local x, y = ed.TrayAt()
    assert(x == 40 and y == 1500, "the getter must work before DaylightUI builds its tray")
    overlay = CreateFrame("Frame", "DaylightUICdmEditor", UIParent)
    overlay:SetAllPoints(UIParent)
    tray = CreateFrame("Frame", nil, overlay)
    -- SetAllPoints inherits the size of its target in the real client.
    overlay.GetWidth = function(self)
        local _, _, _, left = PointOf(self.all, 1)
        local _, _, _, right = PointOf(self.all, 2)
        return right - left
    end
    overlay.GetHeight = function(self)
        local _, _, _, _, bottom = PointOf(self.all, 1)
        local _, _, _, _, top = PointOf(self.all, 2)
        return top - bottom
    end
    bridge.RefreshLayout()
    x, y = ed.TrayAt()
    assert(x == 40 and y == 1500, "defer correction until the tray has measurable dimensions")
    tray.width, tray.height = 632, 88  -- one line of 18 ordinary spells

    local function drawAndCheck()
        ed.Draw()
        local point, relative, relativePoint, x, y = PointOf(tray)
        assert(point == "BOTTOM" and relative == overlay and relativePoint == "BOTTOM" and overlay.all == bridge.area)
        local _, _, _, left, bottom = PointOf(bridge.area, 1)
        local _, _, _, right, top = PointOf(bridge.area, 2)
        local trayLeft = (left + right - tray:GetWidth()) / 2 + x
        local trayBottom = bottom + y
        assert(trayLeft >= left and trayLeft + tray:GetWidth() <= right
            and trayBottom >= bottom and trayBottom + tray:GetHeight() <= top,
            "the CDM spell tray's rendered rectangle must fit inside the editor")
        local dragX, dragY = vendorOffset()
        assert(dragX == x and dragY == y, "the vendor drag must start where the tray was rendered")
        return x, y
    end
    drawAndCheck()
    assert(saved.x == 40 and saved.y == 1500, "rendering the tray must preserve DaylightUI's saved offset")
    saved = nil
    x, y = drawAndCheck()
    assert(x == 0 and y == 16 and saved == nil, "the untouched vendor default stays in place")
    saved = { x = 700, y = 1090 }
    x, y = drawAndCheck()
    assert(x == 700 and y == 1090, "valid saved offsets stay in place")
    tray.width, tray.height = 776, 180  -- three lines with enlarged spell cells
    drawAndCheck()
    assert(saved.x == 700 and saved.y == 1090, "tray growth must preserve the saved origin")
    rect.left, rect.bottom = 900, 0  -- narrower, right-hand Mainhand
    bridge.RefreshLayout()
    drawAndCheck()
    env.spanned = false
    bridge.RefreshLayout()
    x, y = drawAndCheck()
    local vendorMaxX = (W - tray.width) / 2
    assert(x == vendorMaxX and y == 1090, "unspanned mode restores the vendor's full-screen clamp")

    -- Older or partially loaded ActionBars versions can lack the tray accessor.
    _G.DaylightUICdmEditor = nil
    ed = { TrayAt = function() return 40, 1500 end }
    bridge = Setup({ gameRect = rect, before = { registerEditor } })
    bridge.RefreshLayout()
    x, y = ed.TrayAt()
    assert(x == 40 and y == 1500, "a missing vendor accessor preserves the original getter")
end

print("PASS: built-in DaylightUI bridge inert load, contract purity, 2.2.3/2.2.6 unlock bar & CDM editor, HUD actions, game area, movers, redirects, rolls, staleness, stacked scenes, whisper drawer, persistent dismiss, 2.8.6 apply as a new profile, and legacy stand-down")
