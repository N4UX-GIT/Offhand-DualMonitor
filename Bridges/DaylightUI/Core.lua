-- Offhand DaylightUI bridge: DaylightUI places everything against UIParent,
-- which with Offhand spans every monitor. This makes it use Offhand's game
-- rectangle (the Mainhand monitor) instead, without changing either addon's
-- files:
--
--   * frames DaylightUI places itself (its movers' defaults, its pop-ups) are
--     anchored to a frame of ours that covers the game rectangle;
--   * frames the game places (action bars, cooldown viewers...) are in
--     DaylightUI's Edit Mode layout, whose screen-edge offsets are shifted
--     onto the game rectangle when the layout is written.
--
-- A position the player has dragged a frame to is kept as it is: DaylightUI
-- saves those in plain screen terms, which are right on any monitor.
-- With Offhand off (or WoW not spanned) the rectangle is the whole screen and
-- nothing changes. Offhand is reached only through Offhand.API (the bridge
-- contract, Core/Bridges.lua in Offhand).
--
-- Layout bridge originally authored by Kintrok (@DCtheGeek) as DaylightOffhand
-- and PR #136, adapted as a built-in single-folder bridge inside Offhand.

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local ns = shared
if type(shared) == "table" and shared.API and shared.API.GetBridgeNamespace then
    ns = shared.API.GetBridgeNamespace("DaylightUI")
end
if type(ns) ~= "table" then ns = {} end
ns.Offhand = Offhand
ns.addonName = ADDON_NAME

local API = type(Offhand) == "table" and Offhand.API
ns.contract = type(API) == "table" and API.BRIDGE_CONTRACT == 1
    and type(API.RegisterBridge) == "function" and type(API.GetGameRect) == "function"
    and type(API.GetGameAnchorDelta) == "function"
    and type(API.OwnsWorldMapPlacement) == "function" and type(API.GetGroupLootSpot) == "function"
    and type(API.RegisterGeometryCallback) == "function" or false

local DUI = _G.DaylightUI
ns.DUI = DUI
ns.active = (ns.contract and type(DUI) == "table") or false
if not ns.active then return end

local AREA = "OffhandDaylightUIArea"
local LABEL = "|cffffbd0aOffhand|r DaylightUI bridge:"

ns.AREA = AREA

function ns.Print(msg)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage(LABEL .. " " .. tostring(msg))
    end
end

-- The older personal DaylightOffhand addon wraps the same DaylightUI
-- functions; with both running everything would be shifted twice.
local function LegacyLoaded()
    if _G.DaylightOffhandArea ~= nil then return true end
    local checker = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if not checker then return false end
    local ok, loaded = pcall(checker, "DaylightOffhand")
    return ok and loaded and true or false
end

ns.legacy = LegacyLoaded()
ns.layout = not ns.legacy and type(DUI) == "table" and type(DUI.Movers) == "table"
    and type(DUI.EditMode) == "table" or false

-- Persistent bridge storage under OffhandDB.bridges.DaylightUI (or standalone
-- OffhandDaylightUIDB fallback in isolated tests). A rectangle the older
-- DaylightOffhand addon last rebuilt the layout for is taken over once.
function ns.DB()
    local db
    if type(API.GetBridgeStorage) == "function" then
        db = API.GetBridgeStorage("DaylightUI")
    else
        if type(_G.OffhandDaylightUIDB) ~= "table" then _G.OffhandDaylightUIDB = {} end
        db = _G.OffhandDaylightUIDB
    end
    local legacy = _G.DaylightOffhandDB
    if db.rect == nil and type(legacy) == "table" and type(legacy.rect) == "string" then
        db.rect = legacy.rect
    end
    return db
end

function ns.FlushDB()
    if type(API.FlushBridgeStorage) == "function" then
        API.FlushBridgeStorage()
    end
end

-- ---------------------------------------------------------------------
-- The game rectangle, in UIParent's units from its bottom-left corner.
-- ---------------------------------------------------------------------

-- left, bottom, right, top, then UIParent's width and height.
function ns.gameRect()
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    local ok, rect = pcall(API.GetGameRect)
    if ok and type(rect) == "table" and rect.isSpanned
        and type(rect.left) == "number" and type(rect.right) == "number"
        and type(rect.bottom) == "number" and type(rect.top) == "number"
        and rect.right > rect.left and rect.top > rect.bottom then
        return rect.left, rect.bottom, rect.right, rect.top,
            type(rect.screenWidth) == "number" and rect.screenWidth or sw,
            type(rect.screenHeight) == "number" and rect.screenHeight or sh
    end
    return 0, 0, sw, sh, sw, sh
end

function ns.signature()
    return string.format("%.1f:%.1f:%.1f:%.1f:%.1f:%.1f", ns.gameRect())
end

ns.pointDelta = API.GetGameAnchorDelta

-- ---------------------------------------------------------------------
-- The frame standing in for the screen.
-- ---------------------------------------------------------------------

function ns.Refresh() end
if not ns.layout then return end

local area = CreateFrame("Frame", AREA, UIParent)
area:SetAllPoints(UIParent)
ns.area = area

local placedFor

-- Puts the area over the game rectangle when that has changed. Protected
-- frames hang off it, so only out of combat (ns.pending: placing again once
-- combat ends).
function ns.Refresh()
    local sig = ns.signature()
    if sig == placedFor then return end
    if InCombatLockdown() then
        ns.pending = true
        return
    end
    placedFor = sig
    local l, b, r, t = ns.gameRect()
    area:ClearAllPoints()
    area:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, b)
    area:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", r, t)
    -- DaylightUI lays everything out again (its movers, the quest tracker's
    -- spot under the panel).
    if DUI.loggedIn and type(DUI.NotifyStyleChanged) == "function" then
        pcall(DUI.NotifyStyleChanged)
    end
end

-- Forever reverts the native chat anchor before EditMode.Exit. DaylightUI
-- 3.0.2 normally reattaches it on the next quarter-second Chat.Pass. Let
-- the same owner do that before the detached dock can appear on Offhand.
local function RestoreChatDock()
    if not API.IsEnabled() or API.IsLoggingOut() or API.IsGeometryTransitionActive()
        or API.IsGamepadUIEnabled() or API.IsNativeGamepadInterface() or API.IsControllerOwned() or API.IsInputReserved()
        or InCombatLockdown() or (UnitAffectingCombat and UnitAffectingCombat("player"))
        or _G.MOVING_CHATFRAME or DUI.Movers.unlocked or not API.GetGameRect().isSpanned
        or DUI ~= _G.DaylightUI or type(DUI.GetModule) ~= "function" then return end
    local mod = DUI:GetModule("Chat")
    local parts = mod and mod.enabled and mod.ns
    local chat, box = parts and parts.Chat, parts and parts.Box
    if not chat or chat.sizing or type(chat.Hold) ~= "function" or type(chat.Holder) ~= "function"
        or (box and box.StoodIn and box.StoodIn()) then return end
    local frame, holder = _G.ChatFrame1, chat.Holder()
    if not frame or not holder or holder ~= _G.DaylightUIChat
        or frame:IsForbidden() or holder:IsForbidden() then return end
    local count = frame:GetNumPoints()
    if (issecretvalue and issecretvalue(count)) or count ~= 1 then return end
    local point, relative, target = frame:GetPoint(1)
    if issecretvalue and (issecretvalue(point) or issecretvalue(relative) or issecretvalue(target)) then return end
    if point == "BOTTOMLEFT" and relative == UIParent and target == "BOTTOMLEFT"
        and API.IsFrameOnWorkspace(frame) and not API.IsFrameOnWorkspace(holder) then
        chat.Hold()
    end
end

if API.IsForeverClient and API.IsForeverClient() and EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("EditMode.Exit", function()
        API.CallBridgeFeature("DaylightUI", "chat.exit", RestoreChatDock)
    end, ns)
end
