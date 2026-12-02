-- Built-in Bridges/DaylightUI: every Blizzard window DaylightUI holds out of
-- sight behind one of its own (Windows/Follow.lua, Win.Follow) stays shown on
-- a spanned screen after Offhand restores a saved spot for it.
--
-- DaylightUI's follower (Follow.Away) reads an offset of 10000 or more from
-- the screen on a parked window as "another addon took it" and closes its own
-- window. Offhand's workspace restore anchors a frame in its own units
-- (UIParent units / effective-scale ratio), which under the aside holder
-- (scale 0.001) is a thousand times the real spot. Scenes.lua wraps
-- Followers.Away and Followers.Home for every follower definition, so this
-- proves each aside window DaylightUI 2.5.3 registers (vendor, trainer,
-- mailbox, auction house, inspect, legacy, spellbook, professions), and that
-- the hidden-holder windows (gossip, quest, letter, social, group finder)
-- never trip the check at all. Takeovers by other addons still read as such.

local DIR = "Bridges/DaylightUI/"
local FILES = { "Core.lua", "Placement.lua", "Scenes.lua", "Map.lua", "Bags.lua", "Windows.lua", "Init.lua" }

-- ---------------------------------------------------------------------
-- Mock client: side-by-side, Mainhand on the right half, so a spot counted
-- twice (screen offset plus the game area's) would land off screen.
-- ---------------------------------------------------------------------

local W, H = 3840, 1080
local GAME = { left = 1920, bottom = 0, right = 3840, top = 1080, width = 1920, height = 1080,
    screenWidth = W, screenHeight = H, isSpanned = true }
local env = { frames = {}, timers = {}, spanned = true }

local function shareX(point)
    if point:find("LEFT") then return 0 end
    if point:find("RIGHT") then return 1 end
    return 0.5
end
local function shareY(point)
    if point:find("BOTTOM") then return 0 end
    if point:find("TOP") then return 1 end
    return 0.5
end

local function Frame(name, parent)
    local f = { name = name, parent = parent, points = {}, scripts = {}, hooked = {}, scale = 1,
        width = 400, height = 500, shown = false }
    function f:GetName() return self.name end
    function f:IsForbidden() return false end
    function f:IsProtected() return false end
    function f:GetParent() return self.parent end
    function f:SetParent(p) self.parent = p end
    function f:IsShown() return self.shown end
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false end
    function f:GetScale() return self.scale end
    function f:SetScale(s) self.scale = s end
    function f:GetEffectiveScale()
        local s, p = self.scale, self.parent
        while p do s = s * p.scale; p = p.parent end
        return s
    end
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
    function f:ClearAllPoints() self.points = {} end
    function f:SetAllPoints(target)
        self.points = { { "TOPLEFT", target, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", target, "BOTTOMRIGHT", 0, 0 } }
    end
    -- Left and top in the frame's own units, from an anchor on UIParent (the
    -- only anchors these windows use).
    function f:GetLeft()
        local point, rel, relPoint, x = self:GetPoint(1)
        if not point or rel ~= UIParent then return nil end
        local k = self:GetEffectiveScale() / UIParent:GetEffectiveScale()
        return shareX(relPoint) * W / k + x - shareX(point) * self.width
    end
    function f:GetTop()
        local point, rel, relPoint, _, y = self:GetPoint(1)
        if not point or rel ~= UIParent then return nil end
        local k = self:GetEffectiveScale() / UIParent:GetEffectiveScale()
        return shareY(relPoint) * H / k + y + (1 - shareY(point)) * self.height
    end
    function f:SetWidth(v) self.width = v end
    function f:GetWidth() return self.width end
    function f:GetHeight() return self.height end
    function f:SetSize(w, h) self.width, self.height = w, h end
    function f:HookScript(script, fn) self.hooked[script] = fn end
    function f:SetScript(script, fn) self.scripts[script] = fn end
    function f:RegisterEvent() end
    return f
end

UIParent = Frame("UIParent")
UIParent.width, UIParent.height = W, H
_G.OffhandDB = { profiles = {} }
SlashCmdList, StaticPopupDialogs = {}, {}
DEFAULT_CHAT_FRAME = { AddMessage = function() end }
InCombatLockdown = function() return false end
C_Timer = { After = function(_, fn) env.timers[#env.timers + 1] = fn end }
C_AddOns = { IsAddOnLoaded = function(name) return name == "DaylightUI" end }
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

-- ---------------------------------------------------------------------
-- DaylightUI 2.5.3's follower, as Windows/Follow.lua has it: Away, Home and
-- PlaceOn, with the two holders.
-- ---------------------------------------------------------------------

local Follow = { AWAY = 10000, SHRUNK = 0.01, ASIDE_SCALE = 0.001 }
Follow.hidden = Frame(nil, UIParent)
Follow.aside = Frame(nil, UIParent)
Follow.aside.scale = Follow.ASIDE_SCALE

local function homeOf(def, kind)
    if def.aside and def.aside[kind] then return Follow.aside end
    return Follow.hidden
end

function Follow.Away(def, kind)
    local get = def.frames[kind]
    local f = get and get()
    if not (f and def.parked[kind]) then return false end
    if f:GetParent() ~= homeOf(def, kind) then return true end
    local scale = f:GetScale()
    if scale < Follow.SHRUNK then return true end
    local _, rel, _, x, y = f:GetPoint(1)
    if rel ~= nil and rel ~= UIParent then return false end
    return math.abs(x) >= Follow.AWAY or math.abs(y) >= Follow.AWAY
end

local function share(name, a, b)
    if name:find(a) then return 0 end
    if name:find(b) then return 1 end
    return 0.5
end

function Follow.Home(g)
    local point, rel, relPoint, x, y = g:GetPoint(1)
    if point == nil or (rel ~= nil and rel ~= UIParent) then return nil end
    local s, w, h = g:GetScale(), g:GetWidth(), g:GetHeight()
    relPoint = relPoint or point
    local left = share(relPoint, "LEFT", "RIGHT") * W + x * s - share(point, "LEFT", "RIGHT") * w * s
    local top = -share(relPoint, "TOP", "BOTTOM") * H + y * s + share(point, "TOP", "BOTTOM") * h * s
    return left, top
end

function Follow.PlaceOn(f, g)
    local x, y = Follow.Home(g)
    if not x then return false end
    local s = f:GetScale()
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x / s, y / s)
    return true
end

local vendorAway = Follow.Away   -- DaylightUI's own answer, unwrapped

DaylightUI = {
    loggedIn = true,
    IsSecret = function() return false end,
    NotifyStyleChanged = function() end,
    On = function() end,
    Fade = {},
    GetModule = function() return nil end,
    Win = { Followers = Follow },
    Movers = {
        DEFAULTS = {},
        Register = function() end,
        Get = function() end,
        Keys = function() return {} end,
        LockButton = function() end,
    },
    EditMode = {
        Anchor = function(_, point, relPoint, x, y, relativeTo) return point, relPoint, x, y, relativeTo end,
        IsActive = function() return false end,
        Ours = function() return nil end,
    },
}

local addon = { db = { enabled = true }, AddonWindowCatalog = {} }
addon.MainhandGeometry = { GetCurrentRect = function()
    if env.spanned then return GAME end
    return { left = 0, bottom = 0, right = W, top = H, width = W, height = H,
        screenWidth = W, screenHeight = H, isSpanned = false }
end }
assert(loadfile("Core/Bridges.lua"))("Offhand", addon)
addon.API.RegisterGeometryCallback = function() end
_G.Offhand = addon
for _, name in ipairs(FILES) do
    assert(loadfile(DIR .. name))("Offhand", addon)
end
local ns = addon.API.GetBridgeNamespace("DaylightUI")
assert(ns.active == true and ns.layout == true, "the bridge and its layout half must load")
addon.Bridges:Refresh("tick")
assert(next(addon.Bridges.errors) == nil, "refresh must not fail: " .. tostring(next(addon.Bridges.errors)))
local area = assert(_G.OffhandDaylightUIArea)
assert(Follow.Away ~= vendorAway, "the bridge must wrap Followers.Away")

-- ---------------------------------------------------------------------
-- Offhand's workspace restore (Core/CanvasPersistence.lua InstallRestore):
-- the spot in UIParent units times UIParent's / the frame's effective scale.
-- ---------------------------------------------------------------------

local function OffhandRestores(g, x, y)
    local factor = UIParent:GetEffectiveScale() / g:GetEffectiveScale()
    g:ClearAllPoints()
    g:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x * factor, y * factor)
end

-- The game's own left-panel anchor (UpdateUIPanelPositions).
local function GameAnchors(g)
    g:ClearAllPoints()
    g:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 16, -116)
end

-- DaylightUI's place(): on the game window's spot, else its default.
local function DaylightPlaces(f, g)
    f:ClearAllPoints()
    if not Follow.PlaceOn(f, g) then f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 16, -116) end
end

-- ---------------------------------------------------------------------
-- Every window DaylightUI 2.5.3 parks under the aside holder through a
-- follower definition: { follower key, kind, game frame, DaylightUI window,
-- whether that window is placed through PlaceOn }.
-- ---------------------------------------------------------------------

local ASIDE = {
    { "npc", "merchant", "MerchantFrame", "DaylightUINpc", true },
    { "npc", "trainer", "ClassTrainerFrame", "DaylightUINpc", true },
    { "mail", "mail", "MailFrame", "DaylightUIMail", true },
    { "auctionhouse", "ah", "AuctionHouseFrame", "DaylightUIAuctionHouse", false },
    { "inspect", "inspect", "InspectFrame", "DaylightUIInspect", true },
    { "legacy", "legacy", "LegacySystemFrame", "DaylightUILegacy", true },
    { "book", "book", "PlayerSpellsFrame", "DaylightUIBook", false },
    { "craft", "craft", "ProfessionsFrame", "DaylightUICraft", false },
}

for _, row in ipairs(ASIDE) do
    local key, kind, gameName, ownName, placesOn = row[1], row[2], row[3], row[4], row[5]
    local g = Frame(gameName, Follow.aside)
    _G[gameName] = g
    g.shown = true
    local def = { key = key, frames = { [kind] = function() return _G[gameName] end },
        aside = { [kind] = true }, parked = { [kind] = true } }
    local label = gameName .. " (" .. key .. ")"

    assert(addon.Bridges:IsParkedNativePanel(g) == true, label .. " must report parked to Offhand's placement")

    GameAnchors(g)
    assert(Follow.Away(def, kind) == false, label .. ": the game's own anchor is not a takeover")
    local hx, hy = Follow.Home(g)
    assert(hx == 16 and hy == -116, label .. ": the game's own spot must still be read")

    OffhandRestores(g, 300, 900)
    assert(vendorAway(def, kind) == true,
        label .. ": without the bridge DaylightUI reads Offhand's restore as a takeover (the reported bug)")
    assert(Follow.Away(def, kind) == false, label .. ": Offhand's restore must not read as a takeover")
    assert(Follow.Home(g) == nil, label .. ": a spot DaylightUI can't read must give no home")

    if placesOn then
        local f = CreateFrame("Frame", ownName .. "Test" .. kind, UIParent)
        DaylightPlaces(f, g)
        local point, rel, relPoint, x, y = f:GetPoint(1)
        assert(point == "TOPLEFT" and rel == area and relPoint == "TOPLEFT" and x == 16 and y == -116,
            label .. ": DaylightUI's window must open at its default spot on the game monitor")
    end

    -- Real takeovers by another addon still close DaylightUI's window.
    g:ClearAllPoints()
    g:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -50000, 0)
    assert(Follow.Away(def, kind) == true, label .. ": a window moved off screen is still taken")
    OffhandRestores(g, 300, 900)
    g:SetScale(0.005)
    assert(Follow.Away(def, kind) == true, label .. ": a shrunk window is still taken")
    g:SetScale(1)
    g:SetParent(UIParent)
    assert(Follow.Away(def, kind) == true, label .. ": a reparented window is still taken")
    assert(addon.Bridges:IsParkedNativePanel(g) == false, label .. ": given back, it is Offhand's again")
end

-- ---------------------------------------------------------------------
-- The hidden-holder windows: Offhand's restore there is in plain UIParent
-- units, which DaylightUI never reads as a takeover.
-- ---------------------------------------------------------------------

local HIDDEN = {
    { "npc", "gossip", "GossipFrame" },
    { "npc", "quest", "QuestFrame" },
    { "mail", "letter", "OpenMailFrame" },
    { "social", "social", "SocialUIFrame" },
    { "lfg", "lfg", "LFGParentFrame" },
}

for _, row in ipairs(HIDDEN) do
    local key, kind, gameName = row[1], row[2], row[3]
    local g = Frame(gameName, Follow.hidden)
    _G[gameName] = g
    g.shown = true
    local def = { key = key, frames = { [kind] = function() return _G[gameName] end },
        parked = { [kind] = true } }
    local label = gameName .. " (" .. key .. ")"
    assert(addon.Bridges:IsParkedNativePanel(g) == true, label .. " must report parked to Offhand's placement")
    OffhandRestores(g, 300, 900)
    assert(vendorAway(def, kind) == false and Follow.Away(def, kind) == false,
        label .. ": a restore under the hidden holder is never a takeover")
end

print("PASS: built-in DaylightUI bridge keeps every parked DaylightUI window (vendor, trainer, mailbox, auction house, inspect, legacy, spellbook, professions, gossip, quest, letter, social, group finder) shown after Offhand restores its spot")
