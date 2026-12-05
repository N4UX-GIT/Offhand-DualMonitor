-- Regression test for Bridges/DaylightUI/Bags.lua: a DaylightUI bag already
-- open (held) on the Offhand workspace stays open when the window that the
-- game recorded as having opened the bags (auction house, mailbox, merchant)
-- closes. The game, the vendor's OpenClose module and the bridge run their
-- real sequence: the game records FRAME_THAT_OPENED_BAGS in OpenAllBags(frame)
-- and CloseAllBags(frame) closes its bags for that frame only.

local function LoadChunk(path, ...)
    local chunk, err = loadfile(path)
    assert(chunk, err)
    return chunk(...)
end

local timers = {}
local function FlushTimers()
    local guard = 0
    while #timers > 0 and guard < 64 do
        guard = guard + 1
        local batch = timers
        timers = {}
        table.sort(batch, function(a, b) return a.delay < b.delay end)
        for _, item in ipairs(batch) do item.fn() end
    end
end

local inCombat = false
InCombatLockdown = function() return inCombat end
C_Timer = {
    After = function(delay, fn)
        timers[#timers + 1] = { delay = delay or 0, fn = fn }
    end,
}
hooksecurefunc = function(tbl, key, hook)
    if type(tbl) == "string" then
        local orig = _G[tbl]
        _G[tbl] = function(...) local r = orig(...); key(...); return r end
    else
        local orig = tbl[key]
        tbl[key] = function(...)
            local a, b, c = orig(...)
            hook(...)
            return a, b, c
        end
    end
end

-- Every mock game function on the call stack, innermost first, as debugstack
-- prints them: a post-hook of OpenBackpack sees OpenAllBags when called from it.
local callStack = {}
local function Enter(name, fn)
    callStack[#callStack + 1] = name
    local ok, err = pcall(fn)
    callStack[#callStack] = nil
    if not ok then error(err, 0) end
end
debugstack = function()
    local lines = {}
    for i = #callStack, 1, -1 do
        lines[#lines + 1] = "[string \"@Interface/AddOns/Blizzard_UIPanels_Game/ContainerFrame.lua\"]: in function '"
            .. callStack[i] .. "'"
    end
    return table.concat(lines, "\n")
end

UIParent = {
    GetWidth = function() return 3000 end,
    GetHeight = function() return 1920 end,
    GetEffectiveScale = function() return 1 end,
}

local function MakeFrame(name, parent)
    local f = { name = name, parent = parent, shown = false, hooked = {},
        left = 0, top = 0, width = 100, height = 100 }
    function f:GetName() return self.name end
    function f:GetParent() return self.parent end
    function f:IsForbidden() return false end
    function f:IsShown() return self.shown end
    function f:Show()
        if self.shown then return end
        self.shown = true
        for _, fn in ipairs(self.hooked.OnShow or {}) do fn(self) end
    end
    function f:Hide()
        if not self.shown then return end
        self.shown = false
        for _, fn in ipairs(self.hooked.OnHide or {}) do fn(self) end
    end
    function f:HookScript(ev, fn)
        self.hooked[ev] = self.hooked[ev] or {}
        self.hooked[ev][#self.hooked[ev] + 1] = fn
    end
    function f:GetLeft() return self.left end
    function f:GetTop() return self.top end
    function f:GetBottom() return self.top - self.height end
    function f:GetWidth() return self.width end
    function f:GetHeight() return self.height end
    function f:GetEffectiveScale() return 1 end
    if name then _G[name] = f end
    return f
end

local AuctionHouseFrame = MakeFrame("AuctionHouseFrame", UIParent)
local MailFrame = MakeFrame("MailFrame", UIParent)

-- Offhand core: workspace 0..1080 wide, game monitor 1080..3000.
local spanned = true
local Offhand = {
    db = { enabled = true, persistentWorkspacePanels = true, restoreWorkspaceOnReload = true },
    MainhandGeometry = {
        GetCurrentRect = function()
            if not spanned then
                return { left = 0, bottom = 0, right = 3000, top = 1920, width = 3000, height = 1920,
                    screenWidth = 3000, screenHeight = 1920, isSpanned = false }
            end
            return { left = 1080, bottom = 0, right = 3000, top = 1080, width = 1920, height = 1080,
                screenWidth = 3000, screenHeight = 1920, isSpanned = true }
        end,
    },
    Viewport = {
        GetMetrics = function()
            if not spanned then return { isSpanned = false } end
            return { isSpanned = true, workspaceLeft = 0, workspaceRight = 1080,
                workspaceBottom = 0, workspaceTop = 1920 }
        end,
    },
    API = { RegisterGeometryCallback = function() end },
}
_G.OffhandDB = {}
C_AddOns = { IsAddOnLoaded = function(name) return name == "DaylightUI" or name == "DaylightUI_Bags" end }

local bagWindow, openClose
_G.DaylightUI = {
    GetModule = function(_, name)
        if name == "Bags" then
            return { enabled = true, ns = { window = bagWindow, OpenClose = openClose } }
        end
    end,
}

LoadChunk("Core/Bridges.lua", "Offhand", Offhand)
LoadChunk("Bridges/DaylightUI/Core.lua", "Offhand", Offhand)
local ns = Offhand.API.GetBridgeNamespace("DaylightUI")

local escapeRegistered = {}
local services = {
    UpdateEscapeRegistration = function(_, _, supported, _, proxy)
        escapeRegistered[proxy] = supported and true or false
    end,
    IsEscapeRegistered = function(proxy) return escapeRegistered[proxy] == true end,
    CanSuppressVendorClose = function() return false end,
    IsGameMenuBagClose = function() return false end,
}

local gameBag
local FRAME_THAT_OPENED_BAGS

-- A fresh game, vendor and bridge for every case, so no hook or held state
-- carries over.
local function Setup(onWorkspace)
    timers, callStack = {}, {}
    AuctionHouseFrame.shown, MailFrame.shown = false, false
    inCombat, spanned = false, true
    FRAME_THAT_OPENED_BAGS = nil
    escapeRegistered = {}

    -- The vendor's OpenClose (DaylightUI_Bags/OpenClose.lua) without the
    -- controller paths: the game's bag window is parked under a hidden frame.
    local OC = { hidden = MakeFrame(nil, UIParent) }
    openClose = OC
    gameBag = MakeFrame("ContainerFrame1", OC.hidden)
    _G.DaylightUIBag = nil
    bagWindow = MakeFrame("DaylightUIBag", UIParent)
    bagWindow.width, bagWindow.height = 380, 500
    bagWindow.left, bagWindow.top = onWorkspace == false and 1500 or 600, 700
    bagWindow.__duiEsc = MakeFrame("DaylightUIEscape1", UIParent)

    function OC.GameWindows() return { gameBag } end
    function OC.AnyOpen()
        for _, f in ipairs(OC.GameWindows()) do
            if f:IsShown() then return true end
        end
        return false
    end
    function OC.Wanted()
        if OC.held then return true end
        return OC.AnyOpen()
    end
    local pending = false
    function OC.Follow()
        if pending then return end
        pending = true
        C_Timer.After(0, function()
            pending = false
            if OC.Wanted() then bagWindow:Show() else bagWindow:Hide() end
        end)
    end
    function OC.CloseGame()
        for _, f in ipairs(OC.GameWindows()) do
            if f:IsShown() and f:GetParent() == OC.hidden then f:Hide() end
        end
    end
    function OC.CloseAll()
        OC.held = nil
        OC.CloseGame()
        OC.Follow()
    end
    function OC.Hold()
        if OC.held or OC.AnyOpen() or bagWindow:IsShown() then return false end
        OC.held = true
        OC.Follow()
        return true
    end

    -- The game (ContainerFrame.lua), one bag.
    OpenBackpack = function() Enter("OpenBackpack", function() gameBag:Show() end) end
    CloseBackpack = function() Enter("CloseBackpack", function() gameBag:Hide() end) end
    OpenAllBags = function(frame)
        Enter("OpenAllBags", function()
            if gameBag:IsShown() then return end
            if frame and not FRAME_THAT_OPENED_BAGS then FRAME_THAT_OPENED_BAGS = frame:GetName() end
            OpenBackpack()
        end)
    end
    CloseAllBags = function(frame)
        Enter("CloseAllBags", function()
            if frame then
                if frame:GetName() ~= FRAME_THAT_OPENED_BAGS then return end
                FRAME_THAT_OPENED_BAGS = nil
            end
            CloseBackpack()
        end)
    end
    ToggleAllBags = function()
        Enter("ToggleAllBags", function()
            if gameBag:IsShown() then CloseBackpack() else OpenBackpack() end
        end)
    end

    -- The vendor's post-hooks (OC.Take), installed before the bridge's.
    local RELEASE = {
        OpenAllBags = "open", OpenBackpack = "open",
        CloseAllBags = "close", CloseBackpack = "close",
        ToggleAllBags = "toggle",
    }
    local function after(name)
        local how = RELEASE[name]
        return function(frame)
            if OC.held and how then
                if how == "open" then
                    if OC.AnyOpen() then OC.held = nil end
                elseif how == "toggle" then
                    OC.held = nil
                    if OC.AnyOpen() then OC.CloseGame() end
                elseif not (name == "CloseAllBags" and frame) then
                    OC.held = nil
                end
            end
            OC.Follow()
        end
    end
    local function InstallVendorHooks()
        for _, name in ipairs({ "OpenAllBags", "CloseAllBags", "ToggleAllBags", "OpenBackpack", "CloseBackpack" }) do
            hooksecurefunc(name, after(name))
        end
    end
    if not vendorHooksLast then InstallVendorHooks() end
    bagWindow:HookScript("OnHide", function()
        OC.held = nil
        if OC.Wanted() then OC.CloseGame() end
    end)

    LoadChunk("Bridges/DaylightUI/Bags.lua", "Offhand", Offhand)
    ns.Bags.Tick()
    -- In the client DaylightUI can install its hooks after the bridge's, so
    -- every case runs in both orders.
    if vendorHooksLast then InstallVendorHooks() end
end

-- The player opens the bag, then the bridge puts it in held mode.
local function OpenAndHold()
    ToggleAllBags()
    FlushTimers()
    assert(bagWindow:IsShown() and gameBag:IsShown(), "ToggleAllBags must open the bag")
    ns.Bags.Refresh(services)
    assert(openClose.held == true, "Refresh must hold the open bag")
    assert(not gameBag:IsShown(), "Held mode must close the parked game bag")
    FlushTimers()
    assert(bagWindow:IsShown(), "The held bag must stay shown")
end

for _, hooksLast in ipairs({ false, true }) do
vendorHooksLast = hooksLast

-- 1. The bug: the auction house opens and closes over a held bag.
Setup()
OpenAndHold()
AuctionHouseFrame.shown = true; OpenAllBags(AuctionHouseFrame)
FlushTimers()
assert(FRAME_THAT_OPENED_BAGS == "AuctionHouseFrame", "The game records the auction house as the opener")
assert(bagWindow:IsShown(), "1: bag shown while the auction house is open")
AuctionHouseFrame.shown = false; CloseAllBags(AuctionHouseFrame)
FlushTimers()
assert(bagWindow:IsShown(), "1: a held bag must stay open when the auction house closes")
assert(openClose.held == true, "1: the bag must be held again after the auction house closes")

-- 2. A Refresh while the auction house is open re-takes the hold first.
Setup()
OpenAndHold()
AuctionHouseFrame.shown = true; OpenAllBags(AuctionHouseFrame)
FlushTimers()
ns.Bags.Refresh(services)
assert(openClose.held == true and not gameBag:IsShown(), "2: Refresh re-holds while the auction house is open")
FlushTimers()
AuctionHouseFrame.shown = false; CloseAllBags(AuctionHouseFrame)
FlushTimers()
assert(bagWindow:IsShown() and openClose.held == true, "2: bag must stay open after the auction house closes")

-- 3. A closed bag opened by the auction house closes with it (game rule kept),
--    also when a Refresh holds it in between.
Setup()
AuctionHouseFrame.shown = true; OpenAllBags(AuctionHouseFrame)
FlushTimers()
assert(bagWindow:IsShown(), "3: the auction house opens the bag")
AuctionHouseFrame.shown = false; CloseAllBags(AuctionHouseFrame)
FlushTimers()
assert(not bagWindow:IsShown(), "3: the bag the auction house opened closes with it")

Setup()
AuctionHouseFrame.shown = true; OpenAllBags(AuctionHouseFrame)
FlushTimers()
ns.Bags.Refresh(services)
FlushTimers()
assert(bagWindow:IsShown() and openClose.held == true, "3b: Refresh holds the bag the auction house opened")
AuctionHouseFrame.shown = false; CloseAllBags(AuctionHouseFrame)
FlushTimers()
assert(not bagWindow:IsShown(), "3b: the held bag the auction house opened still closes with it")

-- 4. The player closes and reopens the bag while the auction house is open.
--    The game still has the auction house as the opener, but the bag was the
--    player's before and after, so the bridge keeps it open.
Setup()
OpenAndHold()
AuctionHouseFrame.shown = true; OpenAllBags(AuctionHouseFrame)
FlushTimers()
ToggleAllBags()
FlushTimers()
assert(not bagWindow:IsShown(), "4: ToggleAllBags closes the bag")
ToggleAllBags()
FlushTimers()
assert(bagWindow:IsShown(), "4: ToggleAllBags reopens the bag")
AuctionHouseFrame.shown = false; CloseAllBags(AuctionHouseFrame)
FlushTimers()
assert(bagWindow:IsShown(), "4: a bag closed and reopened during the auction house stays open")

-- 4b. The player closes the bag during the auction house and leaves it closed:
--     it stays closed, and the next visit that opens the bag itself owns it.
Setup()
OpenAndHold()
AuctionHouseFrame.shown = true; OpenAllBags(AuctionHouseFrame)
FlushTimers()
ToggleAllBags()
FlushTimers()
AuctionHouseFrame.shown = false; CloseAllBags(AuctionHouseFrame)
FlushTimers()
assert(not bagWindow:IsShown(), "4b: a bag the player closed stays closed")
AuctionHouseFrame.shown = true; OpenAllBags(AuctionHouseFrame)
FlushTimers()
assert(bagWindow:IsShown(), "4b: the auction house opens the closed bag")
AuctionHouseFrame.shown = false; CloseAllBags(AuctionHouseFrame)
FlushTimers()
assert(not bagWindow:IsShown(), "4b: a bag the auction house opened closes with it")

-- 4c. The auction house reopens a bag the player closed during the same visit:
--     the bag is now the auction house's and closes with it.
Setup()
OpenAndHold()
AuctionHouseFrame.shown = true; OpenAllBags(AuctionHouseFrame)
FlushTimers()
ToggleAllBags()
FlushTimers()
AuctionHouseFrame.shown = true; OpenAllBags(AuctionHouseFrame)
FlushTimers()
AuctionHouseFrame.shown = false; CloseAllBags(AuctionHouseFrame)
FlushTimers()
assert(not bagWindow:IsShown(), "4c: a bag the auction house reopened closes with it")

-- 5. On the game monitor, or not spanned: the bridge leaves the game rule alone.
Setup(false)
OpenAndHold()
AuctionHouseFrame.shown = true; OpenAllBags(AuctionHouseFrame)
FlushTimers()
AuctionHouseFrame.shown = false; CloseAllBags(AuctionHouseFrame)
FlushTimers()
assert(not bagWindow:IsShown(), "5a: a bag on the game monitor follows the game rule")

Setup()
OpenAndHold()
spanned = false
AuctionHouseFrame.shown = true; OpenAllBags(AuctionHouseFrame)
FlushTimers()
AuctionHouseFrame.shown = false; CloseAllBags(AuctionHouseFrame)
FlushTimers()
assert(not bagWindow:IsShown(), "5b: not spanned, the bag follows the game rule")

-- 6. Another frame closing does nothing; the opener's close still keeps the bag.
Setup()
OpenAndHold()
AuctionHouseFrame.shown = true; OpenAllBags(AuctionHouseFrame)
FlushTimers()
CloseAllBags(MailFrame)
FlushTimers()
assert(bagWindow:IsShown() and openClose.held == true, "6: the mailbox closing has no effect")
AuctionHouseFrame.shown = false; CloseAllBags(AuctionHouseFrame)
FlushTimers()
assert(bagWindow:IsShown() and openClose.held == true, "6: the auction house close still keeps the bag")

-- 7. In combat at the close the bridge does not hold the bag again.
Setup()
OpenAndHold()
AuctionHouseFrame.shown = true; OpenAllBags(AuctionHouseFrame)
FlushTimers()
inCombat = true
AuctionHouseFrame.shown = false; CloseAllBags(AuctionHouseFrame)
FlushTimers()
assert(not bagWindow:IsShown(), "7: in combat the bag closes with the auction house")
inCombat = false

-- 8. A frameless CloseAllBags (Escape) closes the bag, as before.
Setup()
OpenAndHold()
CloseAllBags()
FlushTimers()
assert(not bagWindow:IsShown(), "8: frameless CloseAllBags closes a held bag")

Setup()
OpenAndHold()
AuctionHouseFrame.shown = true; OpenAllBags(AuctionHouseFrame)
FlushTimers()
CloseAllBags()
FlushTimers()
assert(bagWindow:IsShown() and openClose.held == true, "8b: Escape with the auction house open keeps the held bag")
AuctionHouseFrame.shown = false; CloseAllBags(AuctionHouseFrame)
FlushTimers()
assert(bagWindow:IsShown() and openClose.held == true, "8b: and the auction house close keeps it too")

-- 9. The opener's visit keeps the hold: the game's bag is closed again right
--    after the window opened it, so Escape protection still applies.
Setup()
OpenAndHold()
AuctionHouseFrame.shown = true; OpenAllBags(AuctionHouseFrame)
assert(openClose.held == true and not gameBag:IsShown(), "9: the bridge takes the hold back as the window opens")
FlushTimers()
assert(bagWindow:IsShown(), "9: bag shown during the visit")

-- 10. The mailbox: its open names the window, its close names none and comes
--     once the mail window no longer shows.
Setup()
OpenAndHold()
MailFrame.shown = true; OpenAllBags(MailFrame)
FlushTimers()
assert(FRAME_THAT_OPENED_BAGS == "MailFrame", "10: the game records the mailbox as the opener")
MailFrame.shown = false; CloseAllBags()
FlushTimers()
assert(bagWindow:IsShown() and openClose.held == true, "10: a held bag stays open when the mailbox closes")
-- The record is spent: a later frameless close is an ordinary one.
CloseAllBags()
FlushTimers()
assert(not bagWindow:IsShown(), "10: a later frameless CloseAllBags closes the bag")

-- 10b. A bag the mailbox opened closes with it.
Setup()
MailFrame.shown = true; OpenAllBags(MailFrame)
FlushTimers()
assert(bagWindow:IsShown(), "10b: the mailbox opens the bag")
MailFrame.shown = false; CloseAllBags()
FlushTimers()
assert(not bagWindow:IsShown(), "10b: a bag the mailbox opened closes with it")

-- 10c. Escape at the mailbox, as traced on Forever: a frameless close while
--      the mail window still shows, then, frames later, the mailbox's own
--      frameless close once the window is gone. The bag stays open throughout.
Setup()
OpenAndHold()
MailFrame.shown = true; OpenAllBags(MailFrame)
FlushTimers()
CloseAllBags()
FlushTimers()
assert(bagWindow:IsShown() and openClose.held == true, "10c: Escape with the mailbox showing keeps the held bag")
MailFrame.shown = false; CloseAllBags()
FlushTimers()
assert(bagWindow:IsShown() and openClose.held == true, "10c: the mailbox's later close keeps it too")
CloseAllBags()
FlushTimers()
assert(not bagWindow:IsShown(), "10c: after the visit a frameless CloseAllBags closes the bag")

-- 10e. The bag key during a visit still closes the bag (its close runs inside
--      ToggleAllBags).
Setup()
OpenAndHold()
MailFrame.shown = true; OpenAllBags(MailFrame)
FlushTimers()
ToggleAllBags()
FlushTimers()
assert(not bagWindow:IsShown(), "10e: the bag key closes the bag during a visit")

-- 10d. Escape at the mailbox: the game closes the bags, then the mail window,
--      whose own close follows in the same frame. The bag stays open.
Setup()
OpenAndHold()
MailFrame.shown = true; OpenAllBags(MailFrame)
FlushTimers()
CloseAllBags()
MailFrame.shown = false; CloseAllBags()
FlushTimers()
assert(bagWindow:IsShown() and openClose.held == true, "10d: Escape at the mailbox keeps the held bag open")

-- 10f. The mailbox's X: only its own frameless close, after the window is gone.
Setup()
OpenAndHold()
MailFrame.shown = true; OpenAllBags(MailFrame)
FlushTimers()
MailFrame.shown = false; CloseAllBags()
FlushTimers()
assert(bagWindow:IsShown() and openClose.held == true, "10f: the mailbox's X keeps the held bag")

-- 11. The mailbox opened the bag; the player closes and reopens it during the
--     visit. It is the player's bag now and outlasts the mailbox (Escape, then
--     the mailbox's own close).
Setup()
MailFrame.shown = true; OpenAllBags(MailFrame)
FlushTimers()
ToggleAllBags()
FlushTimers()
assert(not bagWindow:IsShown(), "11: the bag key closes the mailbox's bag")
ToggleAllBags()
FlushTimers()
assert(bagWindow:IsShown(), "11: the bag key reopens it")
CloseAllBags()
FlushTimers()
assert(bagWindow:IsShown(), "11: Escape keeps a bag the player reopened")
MailFrame.shown = false; CloseAllBags()
FlushTimers()
assert(bagWindow:IsShown(), "11: the mailbox's close keeps it too")

-- 11b. The same at the auction house, whose close names it.
Setup()
AuctionHouseFrame.shown = true; OpenAllBags(AuctionHouseFrame)
FlushTimers()
ToggleAllBags()
FlushTimers()
ToggleAllBags()
FlushTimers()
AuctionHouseFrame.shown = false; CloseAllBags(AuctionHouseFrame)
FlushTimers()
assert(bagWindow:IsShown(), "11b: a bag the player reopened outlasts the auction house")

-- 11c. A bag opened after the visit is over is an ordinary bag.
Setup()
MailFrame.shown = true; OpenAllBags(MailFrame)
FlushTimers()
MailFrame.shown = false; CloseAllBags()
FlushTimers()
assert(not bagWindow:IsShown(), "11c: the mailbox's bag closes with it")
ToggleAllBags()
FlushTimers()
CloseAllBags()
FlushTimers()
assert(not bagWindow:IsShown(), "11c: a frameless CloseAllBags closes a bag opened after the visit")

end

print("bridge-daylightui-bags-opener: all tests passed")
