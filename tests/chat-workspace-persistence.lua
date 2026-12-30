-- Test ChatFrame1 workspace dragging, FCF_StopDragging hooks, and reload persistence
local addon = {
    modules = {},
    db = {
        enabled = true,
        seamRedirect = true,
        independentWorkspacePanels = true,
        persistentWorkspacePanels = true,
        restoreWorkspaceOnReload = true,
        dockChat = true,
        chatPosition = "GAME",
        primaryPosition = "RIGHT",
        theme = "CLASSIC",
        trimColor = "GOLD",
        savedWorkspacePositions = {},
        savedMainPositions = {},
        openWorkspacePanels = {}
    }
}

UIParent = {
    GetEffectiveScale = function() return 1 end,
    GetWidth = function() return 4000 end,
    GetHeight = function() return 2560 end,
    GetLeft = function() return 0 end,
    GetRight = function() return 4000 end,
    GetTop = function() return 2560 end,
    GetBottom = function() return 0 end,
    GetScale = function() return 1 end,
    SetScale = function() end,
}

local metrics = {
    gameLeft = 1440, gameRight = 4000, gameBottom = 6, gameTop = 1446,
    gameWidth = 2560, gameHeight = 1440, deckWidth = 1440, hudScale = 1,
    screenWidth = 4000, screenHeight = 2560, isSpanned = true,
    bezel = 0
}
addon.Viewport = { GetMetrics = function() return metrics end }
addon.Print = function() end
addon.RunOrQueueCombat = function(self, fn) fn() end
InCombatLockdown = function() return false end

hooksecurefunc = function(t, name, fn)
    if type(t) == "string" then
        local funcName = t
        local callback = name
        local orig = _G[funcName]
        _G[funcName] = function(...)
            local r = orig and orig(...)
            callback(...)
            return r
        end
        return
    end
    local orig = t[name]
    t[name] = function(...)
        local r = orig and orig(...)
        fn(...)
        return r
    end
end

C_Timer = {
    After = function(_, fn) fn() end,
}

UISpecialFrames = {}
UIPanelWindows = {}

local function makeMockFrame(name, w, h)
    local f = {
        name = name,
        points = {},
        scripts = {},
        shown = true,
        width = w or 300,
        height = h or 200,
        scale = 1,
        fontSize = 14,
        effectiveScale = 1,
        clamped = true,
        userPlaced = false, SetMovable = function(self, b) end,
        GetName = function(self) return self.name end,
        GetLeft = function(self)
            local p = self.points[#self.points]
            return p and p[4] or 0
        end,
        GetBottom = function(self)
            local p = self.points[#self.points]
            return p and p[5] or 0
        end,
        GetRight = function(self)
            return self:GetLeft() + self.width
        end,
        GetTop = function(self)
            return self:GetBottom() + self.height
        end,
        GetWidth = function(self) return self.width end,
        GetHeight = function(self) return self.height end,
        SetSize = function(self, nw, nh) self.width = nw; self.height = nh end,
        GetScale = function(self) return self.scale end,
        SetScale = function(self, s) self.scale = s end,
        GetFont = function(self) return "Fonts\\FRIZQT__.TTF", self.fontSize, "" end,
        SetFont = function(self, _, size) self.fontSize = size end,
        GetEffectiveScale = function(self) return self.effectiveScale end,
        SetPoint = function(self, pt, rel, relPt, x, y)
            table.insert(self.points, { pt, rel, relPt, x, y })
        end,
        ClearAllPoints = function(self) self.points = {} end,
        GetNumPoints = function(self) return #self.points end,
        GetPoint = function(self, i)
            local p = self.points[i or 1]
            if p then return p[1], p[2], p[3], p[4], p[5] end
        end,
        Show = function(self) self.shown = true end,
        Hide = function(self) self.shown = false end,
        IsShown = function(self) return self.shown end,
        IsVisible = function(self) return self.shown end,
        HookScript = function(self, script, fn)
            local orig = self.scripts[script]
            self.scripts[script] = function(...)
                if orig then orig(...) end
                fn(...)
            end
        end,
        GetScript = function(self, script) return self.scripts[script] end,
        SetScript = function(self, script, fn) self.scripts[script] = fn end,
        SetClampedToScreen = function(self, val) self.clamped = val end,
        IsUserPlaced = function(self) return self.userPlaced end,
        SetUserPlaced = function(self, val) self.userPlaced = val end,
        StartMoving = function() end,
        StopMovingOrSizing = function() end,
        EnableMouse = function() end,
        RegisterForDrag = function() end,
    }
    _G[name] = f
    return f
end

FCF_SavePositionAndDimensions = function() end
-- A native update can restore its last anchor without calling Save or Show.
FCF_RestorePositionAndDimensions = function(frame)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 2210, 570)
end
FCF_StopDragging = function(cf)
    if cf then cf:StopMovingOrSizing() end
    MOVING_CHATFRAME = nil
end
FCF_IsDocked = function(cf)
    return cf and (cf.isDocked == true or cf.isDocked == 1) or false
end
FCF_DockFrame = function(cf)
    cf.isDocked = 1
end
FCF_Close = function(cf, fallback)
    cf = fallback or cf
    cf:Hide()
    local tab = _G[cf:GetName().."Tab"]
    if tab then tab:Hide() end
end
FCF_PopInWindow = function(cf, fallback)
    cf = fallback or cf
    if cf then FCF_Close(cf) end
end
local undockRefreshes = 0
FCF_UnDockFrame = function(cf)
    undockRefreshes = undockRefreshes + 1
    cf.isDocked = nil
    cf.isStaticDocked = nil
    cf.floatingPresentation = true
end
FCF_SetLocked = function(cf, locked)
    cf.isLocked = locked
end
local chatWindowPresentation = {
    [2] = {name="Combat Log", r=0.08, g=0.09, b=0.10, alpha=0.35},
    [3] = {name="1", r=0.08, g=0.09, b=0.10, alpha=0.35},
}
local nextChatSlot
FCF_OpenNewWindow = function(title)
    if not nextChatSlot then return end
    local id = nextChatSlot
    local cf = _G["ChatFrame"..id]
    chatWindowPresentation[id] = {name=title, shown=true, docked=true}
    cf:Show()
    local members = GeneralDockManager.DOCKED_CHAT_FRAMES
    members[#members+1] = cf
    GeneralDockManager.selected = cf
    FCF_DockFrame(cf, #members, true)
    return cf, id
end
OffhandDB = { compatibility = {} }
FCF_GetChatWindowInfo = function(id)
    local info = chatWindowPresentation[id] or chatWindowPresentation[2]
    return info.name, 14, info.r, info.g, info.b, info.alpha,
        info.shown ~= false, true, info.docked == true
end
FCF_SetWindowColor = function(cf, r, g, b, doNotSave)
    local id = tonumber(cf:GetName():match("(%d+)$"))
    if not doNotSave then
        chatWindowPresentation[id].r = r
        chatWindowPresentation[id].g = g
        chatWindowPresentation[id].b = b
    end
    cf.floatingColor = {r, g, b}
end
FCF_SetWindowAlpha = function(cf, alpha, doNotSave)
    local id = tonumber(cf:GetName():match("(%d+)$"))
    if not doNotSave then chatWindowPresentation[id].alpha = alpha end
    cf.floatingAlpha = alpha
end
FCF_SetChatWindowFontSize = function(_, cf, size)
    cf.fontSize = size
end
local shownChatWindows = {}
local chatStateWrites = {}
local function CountChatStateWrites(id)
    local count = 0
    for _, write in ipairs(chatStateWrites) do
        if write[2] == id then count = count + 1 end
    end
    return count
end
SetChatWindowShown = function(id, shown)
    shownChatWindows[id] = shown
    if chatWindowPresentation[id] then chatWindowPresentation[id].shown = shown end
    chatStateWrites[#chatStateWrites + 1] = {"shown", id, shown}
end
SetChatWindowDocked = function(id, docked)
    if chatWindowPresentation[id] then chatWindowPresentation[id].docked = docked end
    chatStateWrites[#chatStateWrites + 1] = {"docked", id, docked}
end
FCF_CheckShowChatFrame = function(frame)
    frame:Show()
end
FCF_FadeInChatFrame = function(frame)
    frame.floatingFadedIn = true
end

ChatFrame1 = makeMockFrame("ChatFrame1", 400, 220)
ChatFrame1Tab = makeMockFrame("ChatFrame1Tab", 60, 24)
ChatFrame1Tab.GetParent = function() return ChatFrame1 end
ChatFrame1EditBox = makeMockFrame("ChatFrame1EditBox", 400, 30)
ChatFrame1.isLocked = true
ChatFrame1.isDocked = 1
ChatFrame1.SetMovable = function()
    error("Offhand must not override Blizzard's locked chat movable state")
end
ChatFrame1.StartMoving = function()
    error("Offhand must not force StartMoving on a locked or docked chat frame")
end
ChatFrame1Tab.RegisterForDrag = function()
    error("Offhand must not override Blizzard's native chat-tab drag registration")
end

-- A detached chat window explicitly placed on Mainhand must be restored just
-- like an Offhand-side window. Forever otherwise rebuilds it at the full-span
-- center during login/reload, causing detached windows to stack.
ChatFrame2 = makeMockFrame("ChatFrame2", 520, 240)
ChatFrame2Tab = makeMockFrame("ChatFrame2Tab", 60, 24)
ChatFrame2Tab.GetParent = function() return ChatFrame2 end
ChatFrame2:ClearAllPoints()
ChatFrame2:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
addon.db.savedMainPositions.ChatFrame2 = {
    point = "TOPLEFT", x = 2860, y = 1120,
}

-- Load Offhand modules
assert(loadfile("UI/Themes.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasCompatibility.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasFrameState.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasPanelRegistry.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasPersistence.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasBackpackState.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasForeverBags.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasForeverMap.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasChat.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasProfessions.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasPanelMotion.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasMapPresentation.lua"))("Offhand", addon)
dofile("tests/support/core-bridges.lua").Load(addon, { "Bridges/Chattynator/Bridge.lua", "Bridges/EllesmereUI/Bridge.lua" })
assert(loadfile("Core/CanvasPanelLifecycle.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasPanelPlacement.lua"))("Offhand", addon)
assert(loadfile("Core/Canvas.lua"))("Offhand", addon)
assert(loadfile("Core/HUDCompatibility.lua"))("Offhand", addon)
assert(loadfile("Core/HUDTransientPolicy.lua"))("Offhand", addon)
assert(loadfile("Core/HUDRecovery.lua"))("Offhand", addon)
assert(loadfile("Core/HUDTransientFrames.lua"))("Offhand", addon)
assert(loadfile("Core/SeamRedirect.lua"))("Offhand", addon)

-- 1. Initialize dragging
addon.Canvas:EnableFreeDragging()
addon.SeamRedirect:HookFrames()

assert(ChatFrame1._OffhandChatHooked == true, "ChatFrame1 must be hooked for workspace dragging")
assert(ChatFrame1Tab._OffhandTabHooked == true, "ChatFrame1Tab must be hooked for workspace dragging")
assert(ChatFrame1.clamped == false, "ChatFrame1 must be unclamped from screen")
assert(select(1, ChatFrame2:GetPoint(1)) == "TOPLEFT"
    and select(4, ChatFrame2:GetPoint(1)) == 2860
    and select(5, ChatFrame2:GetPoint(1)) == 1120,
    "Detached Mainhand chat must restore its explicit position during initialization")
local lockedDragOk, lockedDragError = pcall(ChatFrame1Tab.scripts.OnDragStart, ChatFrame1Tab)
assert(lockedDragOk, "Locked/docked ChatFrame1 drag observation must not force movement: " .. tostring(lockedDragError))
ChatFrame1._OffhandDragging = false

-- Blizzard's default anchor starts over the workspace. Position alone must not
-- turn that default into an explicit workspace placement, even if userPlaced is set.
ChatFrame1.IsInDefaultPosition = function() return true end
ChatFrame1:SetUserPlaced(true)
ChatFrame1:ClearAllPoints()
ChatFrame1:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 120)
GeneralDockManager = makeMockFrame("GeneralDockManager", 400, 24)
GENERAL_CHAT_DOCK = GeneralDockManager
GeneralDockManager.primary = ChatFrame1
GeneralDockManager.selected = ChatFrame1
GeneralDockManager.DOCKED_CHAT_FRAMES = {ChatFrame1}
FCFDock_GetSelectedWindow = function(dock) return dock.selected end
GeneralDockManager:Hide()
ChatFrame1Tab:Hide()
ChatFrame1Tab.GetParent = function() return GeneralDockManager end
local dockUpdates = 0
FCFDock_UpdateTabs = function(dock, force)
    assert(dock == GeneralDockManager and force)
    dockUpdates = dockUpdates + 1
    ChatFrame1Tab:Show()
end
addon.db.savedWorkspacePositions.GeneralDockManager = {x=10,y=10}
addon.HUD:AlignChatFrame(metrics)
local _, _, _, defaultX, defaultY = ChatFrame1:GetPoint(1)
assert(defaultX == metrics.gameLeft + 48 and defaultY == metrics.gameBottom + 120,
    "Classic default must use bottom-left of game view despite userPlaced")
assert(not addon.db.savedWorkspacePositions.ChatFrame1, "Default alignment must not save a workspace preference")
assert(not addon.db.savedWorkspacePositions.GeneralDockManager, "Invalid old dock-container position must be cleared")
assert(ChatFrame1Tab:IsShown() and GeneralDockManager:IsShown(), "Native dock update must restore missing tab visibility")
local dockPoint, dockRelative, dockRelativePoint = GeneralDockManager:GetPoint(1)
assert(dockPoint == "BOTTOMLEFT" and dockRelative == ChatFrame1 and dockRelativePoint == "TOPLEFT")
addon.HUD:AlignChatFrame(metrics)
assert(dockUpdates == 1, "Do not continuously rebuild chat tabs")

-- Recover a custom detached window damaged by the reverted undock-based beta.
-- Unlike built-in Combat Log, a custom frame may return with both legacy dock
-- flags nil, so live dock membership alone must select visibility recovery.
ChatFrame3 = makeMockFrame("ChatFrame3", 430, 210)
ChatFrame3Tab = makeMockFrame("ChatFrame3Tab", 60, 24)
ChatFrame3Tab.GetParent = function() return ChatFrame3 end
ChatFrame3:Hide()
ChatFrame3Tab:Hide()
addon.db.savedMainPositions.ChatFrame3 = {
    point = "TOPLEFT", x = 3100, y = 1040,
}
addon.Canvas:EnableFreeDragging()
assert(ChatFrame3:IsShown() and ChatFrame3Tab:IsShown()
    and shownChatWindows[3] == true
    and ChatFrame3.isDocked == nil and ChatFrame3.isStaticDocked == nil
    and select(4, ChatFrame3:GetPoint(1)) == 3100
    and ChatFrame3.floatingFadedIn == true,
    "A tracked custom chat with no dock flags must recover visibility and position")
assert(undockRefreshes == 0,
    "Custom chat recovery must never call FCF_UnDockFrame")

-- Changing a tracked floating window through Blizzard's color picker must
-- retain the newly selected values after its later dock-oriented fade update.
ChatFrame3.floatingFadedIn = false
local appearanceTimers = {}
local immediateAfter = C_Timer.After
C_Timer.After = function(delay, fn)
    appearanceTimers[#appearanceTimers + 1] = {delay=delay, callback=fn}
end
FCF_SetWindowColor(ChatFrame3, 0.45, 0.25, 0.15, false)
FCF_SetWindowAlpha(ChatFrame3, 0.72, false)
assert(#appearanceTimers == 2 and appearanceTimers[1].delay == 0
        and appearanceTimers[2].delay > 0,
    "Color and opacity changes must share immediate and settlement refreshes")
appearanceTimers[1].callback()
-- Forever performs this late fade after the setters and their next-frame
-- callbacks, which used to erase the detached frame background again.
ChatFrame3.floatingColor = nil
ChatFrame3.floatingAlpha = 0
ChatFrame3.floatingFadedIn = false
appearanceTimers[2].callback()
assert(ChatFrame3.floatingColor[1] == 0.45
    and ChatFrame3.floatingColor[2] == 0.25
    and ChatFrame3.floatingAlpha == 0.72
    and chatWindowPresentation[3].alpha == 0.72
    and ChatFrame3.floatingFadedIn == true,
    "Color-picker changes must survive the detached chat presentation refresh")

-- Opening Settings can run the same setter with doNotSave=true before its
-- dock-oriented fade. It still needs a presentation replay, while Offhand's
-- guarded replay must not recursively enqueue itself.
appearanceTimers = {}
FCF_SetWindowAlpha(ChatFrame3, 0, true)
assert(#appearanceTimers == 2,
    "Settings initialization must schedule detached presentation settlement")
appearanceTimers[1].callback()
ChatFrame3.floatingAlpha = 0
ChatFrame3.floatingFadedIn = false
appearanceTimers[2].callback()
C_Timer.After = immediateAfter
assert(ChatFrame3.floatingAlpha == 0.72 and ChatFrame3.floatingFadedIn == true,
    "Opening chat Settings must not erase the saved background opacity")

-- Blizzard can replay its default anchor between rendered frames. Repair must
-- complete synchronously, without scheduling another full layout or resizing.
local oldAfter = C_Timer.After
C_Timer.After = function() error("Native anchor repair must not use a delayed timer") end
local oldSetSize = ChatFrame1.SetSize
ChatFrame1.SetSize = function() error("Anchor repair must not resize chat") end
for i = 1, 10 do
    ChatFrame1:ClearAllPoints()
    ChatFrame1:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 120)
    assert(select(4, ChatFrame1:GetPoint(1)) == metrics.gameLeft + 48,
        "Default anchor must be corrected before SetPoint returns")
end
C_Timer.After = oldAfter
ChatFrame1.SetSize = oldSetSize

-- 2. Simulate dragging ChatFrame1 to workspace (x = 100, y = 300; deckWidth is 1440)
MOVING_CHATFRAME = ChatFrame1
ChatFrame1Tab.scripts.OnDragStart(ChatFrame1Tab)
ChatFrame1:ClearAllPoints()
ChatFrame1:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 100, 300)
addon.HUD:AlignChatFrame(metrics)
assert(select(4, ChatFrame1:GetPoint(1)) == 100, "Layout must not interrupt a native tab drag")
FCF_StopDragging(ChatFrame1)
  ChatFrame1Tab.scripts.OnDragStop(ChatFrame1Tab)
  MOVING_CHATFRAME=nil
ChatFrame1Tab.scripts.OnDragStop(ChatFrame1Tab)
assert(not addon.db.savedWorkspacePositions.GeneralDockManager, "A tab drag must not persist its dock parent")

assert(addon.db.savedWorkspacePositions["ChatFrame1"] ~= nil, "ChatFrame1 must be saved to savedWorkspacePositions")
assert(addon.db.savedWorkspacePositions["ChatFrame1"].x >= 12, "ChatFrame1 x must be clamped within workspace")
assert(addon.db.savedWorkspacePositions["ChatFrame1"].x < metrics.deckWidth, "ChatFrame1 x must be on workspace")

-- Forever's chat size control saves through Blizzard's native FCF function.
-- Capture that explicit size once, then prove a stale runtime width is repaired
-- from the Offhand workspace snapshot during reload restoration.
addon.isForever = true
addon.ForeverPersistence = {
    SaveWorkspacePosition = function() end,
    ClearPosition = function() end,
    SaveOpenPanels = function() end,
}

-- A corrupted inactive Combat Log can report SHOWN=0/DOCKED=0 while its tab
-- and frame still belong to Blizzard's dock. Offhand must hand the persisted
-- dock bit back, retire its stale position, and hide the bleed over General.
local originalCombatPosition = addon.db.savedMainPositions.ChatFrame2
addon.db.savedMainPositions.ChatFrame2 = originalCombatPosition
ChatFrame2:Show()
ChatFrame2Tab:Show()
ChatFrame2Tab.GetParent = function() return GeneralDockManager end
chatWindowPresentation[2].shown = false
chatWindowPresentation[2].docked = false
OffhandDB.compatibility.detachedCombatLogRecoveryVersion = 1
table.insert(GeneralDockManager.DOCKED_CHAT_FRAMES, ChatFrame2)
local stateWritesBeforeRepair = #chatStateWrites
assert(addon.Canvas:ReconcileForeverCombatLogOwnership()
        and not ChatFrame2:IsShown() and ChatFrame2Tab:IsShown()
        and addon.db.savedMainPositions.ChatFrame2 == nil
        and chatWindowPresentation[2].docked == true
        and OffhandDB.compatibility.detachedCombatLogRecoveryVersion == nil
        and OffhandDB.compatibility.combatLogOwnershipRepairVersion == 1
        and #chatStateWrites == stateWritesBeforeRepair + 1
        and chatStateWrites[#chatStateWrites][1] == "docked"
        and chatStateWrites[#chatStateWrites][3] == true,
    "Forever must restore Blizzard ownership of a docked Combat Log without showing it")

-- Absence from the settled dock is not permission to synthesize Combat Log
-- visibility or write docked=false. A hidden detached frame remains native.
table.remove(GeneralDockManager.DOCKED_CHAT_FRAMES)
ChatFrame2Tab.GetParent = function() return ChatFrame2 end
ChatFrame2:Hide()
ChatFrame2Tab:Hide()
chatWindowPresentation[2].shown = false
chatWindowPresentation[2].docked = false
addon.db.savedMainPositions.ChatFrame2 = originalCombatPosition
local stateWritesBeforeDetached = CountChatStateWrites(2)
assert(addon.Canvas:ReconcileForeverCombatLogOwnership()
        and not ChatFrame2:IsShown() and not ChatFrame2Tab:IsShown()
        and addon.db.savedMainPositions.ChatFrame2 == originalCombatPosition
        and CountChatStateWrites(2) == stateWritesBeforeDetached,
    "Forever must never auto-show or change docking for a hidden Combat Log")

-- An intentionally detached, already visible Combat Log can retain an
-- explicitly dragged position without Offhand taking visibility/dock ownership.
ChatFrame2:Show()
ChatFrame2Tab:Show()
ChatFrame2:ClearAllPoints()
ChatFrame2:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
addon.Canvas:EnableFreeDragging()
assert(select(1, ChatFrame2:GetPoint(1)) == "TOPLEFT"
        and select(4, ChatFrame2:GetPoint(1)) == originalCombatPosition.x,
    "A visible detached Combat Log may restore its explicit position")
assert(CountChatStateWrites(2) == stateWritesBeforeDetached,
    "Detached Combat Log position restore must not write visibility or docking")

-- A stale Offhand snapshot must also be retired when two settled samples say
-- the secondary frame is docked; otherwise the generic restore path can cause
-- the same General/Combat Log overlap independently of the migration above.
table.insert(GeneralDockManager.DOCKED_CHAT_FRAMES, ChatFrame2)
ChatFrame2Tab.GetParent = function() return GeneralDockManager end
ChatFrame2:Hide()
ChatFrame2Tab:Hide()
chatWindowPresentation[2].docked = true
addon.Canvas:EnableFreeDragging()
assert(addon.db.savedMainPositions.ChatFrame2 == nil
        and addon.db.savedWorkspacePositions.ChatFrame2 == nil
        and not ChatFrame2:IsShown() and not ChatFrame2Tab:IsShown(),
    "Settled dock membership must retire stale detached-chat state without showing it")
table.remove(GeneralDockManager.DOCKED_CHAT_FRAMES)
ChatFrame2Tab.GetParent = function() return ChatFrame2 end
chatWindowPresentation[2].docked = false
addon.db.savedMainPositions.ChatFrame2 = originalCombatPosition

-- Chat Settings may fade detached windows without calling either FCF setter.
-- The Forever-owned observer must repair presentation while the panel is open
-- and once more on the transition back to gameplay.
ChatConfigFrame = makeMockFrame("ChatConfigFrame", 600, 500)
ChatConfigFrame:Show()
ChatFrame3.floatingAlpha = 0
ChatFrame3.floatingFadedIn = false
addon.Canvas:MonitorDetachedChatSettingsPresentation()
assert(ChatFrame3.floatingAlpha == 0.72 and ChatFrame3.floatingFadedIn == true,
    "Chat Settings observer must restore detached presentation without setter callbacks")
ChatConfigFrame:Hide()
ChatFrame3.floatingAlpha = 0
ChatFrame3.floatingFadedIn = false
addon.Canvas:MonitorDetachedChatSettingsPresentation()
assert(ChatFrame3.floatingAlpha == 0.72 and ChatFrame3.floatingFadedIn == true,
    "Closing Chat Settings must perform a final detached presentation repair")

-- Escape can hide a detached Mainhand message frame while its tab stays shown.
UISpecialFrames = {}
assert(addon.Canvas:PlacePanelOnMainhand(ChatFrame3, metrics, addon.db.savedMainPositions.ChatFrame3),
    "a detached Forever chat must still accept Mainhand placement")
for _, name in ipairs(UISpecialFrames) do
    assert(name ~= "ChatFrame3", "Mainhand placement must not let Escape close a native chat frame")
end
GameMenuFrame = makeMockFrame("GameMenuFrame", 300, 500)
GameMenuFrame:Show()
ChatFrame3:Hide()
ChatFrame3.floatingAlpha = 0
local writesBeforeMenu = CountChatStateWrites(3)
addon.Canvas:MonitorDetachedChatSettingsPresentation()
assert(ChatFrame3:IsShown() and ChatFrame3.floatingAlpha == 0.72
    and CountChatStateWrites(3) == writesBeforeMenu,
    "opening the menu must repair a live detached message frame without writing native chat settings")
GameMenuFrame:Hide()
addon.Canvas:MonitorDetachedChatSettingsPresentation()
addon.Canvas:MonitorDetachedChatSettingsPresentation()
appearanceTimers = {}
C_Timer.After = function(delay, fn)
    appearanceTimers[#appearanceTimers + 1] = {delay=delay, callback=fn}
end
FCF_SetWindowAlpha(ChatFrame3, 0, true)
GameMenuFrame:Show()
chatWindowPresentation[3].shown = false
ChatFrame3:Hide()
addon.Canvas:MonitorDetachedChatSettingsPresentation()
assert(#appearanceTimers == 2, "menu recovery must reuse the already queued appearance callbacks")
appearanceTimers[1].callback()
appearanceTimers[2].callback()
C_Timer.After = immediateAfter
assert(ChatFrame3:IsShown() and shownChatWindows[3] and CountChatStateWrites(3) == writesBeforeMenu + 1,
    "a visible tab that was open before the menu can recover its native shown bit")
GameMenuFrame:Hide()
chatWindowPresentation[3].shown = false
ChatFrame3Tab:Hide()
ChatFrame3:Hide()
addon.Canvas:MonitorDetachedChatSettingsPresentation()
addon.Canvas:EnableFreeDragging()
assert(not ChatFrame3:IsShown() and CountChatStateWrites(3) == writesBeforeMenu + 1,
    "a stale position must never resurrect a closed chat on a menu or layout transition")
chatWindowPresentation[3].shown = true
ChatFrame3Tab:Show()
GameMenuFrame = nil

-- A deliberate native "Close Window" action must remove Offhand's position
-- record. Otherwise visibility recovery treats it as startup damage and brings
-- the user's closed custom window back on every reload.
FCF_PopInWindow(ChatFrame3)
assert(addon.db.savedMainPositions.ChatFrame3 == nil
        and addon.db.savedWorkspacePositions.ChatFrame3 == nil
        and addon.db.openWorkspacePanels.ChatFrame3 == nil,
    "Closing a custom detached chat must relinquish its Offhand snapshot")

-- Forever calls FCF_Close twice for unpopulated slots, before receiving the
-- server's chat-window state. Slot 4 then becomes visible before PLAYER_LOGIN.
do
    local live = makeMockFrame("ChatFrame4", 430, 120)
    local late = makeMockFrame("ChatFrame5", 400, 100)
    local retired = makeMockFrame("ChatFrame8", 400, 100)
    local redocked = makeMockFrame("ChatFrame6", 400, 100)
    local unreported = makeMockFrame("ChatFrame7", 400, 100)
    chatWindowPresentation[4] = {name="", shown=false, docked=false}
    chatWindowPresentation[5] = {name="", shown=false, docked=false}
    chatWindowPresentation[8] = {name="", shown=false, docked=false}
    chatWindowPresentation[6] = {name="", shown=false, docked=false}
    local saved = {x=295.7, y=799.3, width=430, height=120}
    addon.db.savedWorkspacePositions.ChatFrame4 = saved
    addon.db.openWorkspacePanels.ChatFrame4 = true
    addon.db.savedMainPositions.ChatFrame5 = {x=1600, y=820}
    addon.db.savedMainPositions.ChatFrame8 = {x=1601, y=820}
    addon.db.savedWorkspacePositions.ChatFrame6 = saved
    addon.db.savedWorkspacePositions.ChatFrame7 = saved
    addon.db.openWorkspacePanels.ChatFrame7 = true
    local loader = {events={}}
    function loader:RegisterEvent(event) self.events[event] = true end
    function loader:SetScript(_, handler) self.handler = handler end
    function loader:fire(event)
        assert(self.events[event], "native chat update must reach the production listener")
        self.handler(self,event)
    end
    local savedCreateFrame, savedMethods = CreateFrame, {}
    CreateFrame = function() return loader end
    for _,method in ipairs({"CreateFrames","UpdateMapMovementBehavior","UpdatePersistenceBehavior","ConfigureWorldMap"}) do
        savedMethods[method] = addon.Canvas[method]
        addon.Canvas[method] = function() end
    end
    addon:InitializeCanvas()
    CreateFrame = savedCreateFrame
    for method,fn in pairs(savedMethods) do addon.Canvas[method] = fn end
    FCF_Close(live)
    FCF_Close(live)
    FCF_Close(late)
    FCF_Close(retired)
    FCF_Close(redocked)
    FCF_Close(unreported)
    assert(addon.db.savedWorkspacePositions.ChatFrame4 == saved and addon.db.openWorkspacePanels.ChatFrame4,
        "Blizzard's pre-login close of an unpopulated native slot must preserve its saved workspace record")
    assert(addon.db.savedMainPositions.ChatFrame5,
        "A possible Mainhand owner also waits until native chat initialization")
    chatWindowPresentation[4].name, chatWindowPresentation[4].shown = "Restored window", true
    chatWindowPresentation[6].name = "Docked window"
    chatWindowPresentation[6].shown, chatWindowPresentation[6].docked = true, true
    local oldMembers, oldSelected = GeneralDockManager.DOCKED_CHAT_FRAMES, GeneralDockManager.selected
    GeneralDockManager.DOCKED_CHAT_FRAMES = {ChatFrame1, redocked}
    live:Show()
    local readWindow = FCF_GetChatWindowInfo
    FCF_GetChatWindowInfo = function(id)
        if id ~= 7 then return readWindow(id) end
    end
    loader:fire("PLAYER_LOGIN")
    FCF_GetChatWindowInfo = readWindow
    assert(addon.db.savedWorkspacePositions.ChatFrame4 == saved and addon.db.openWorkspacePanels.ChatFrame4)
    assert(addon.db.savedMainPositions.ChatFrame5 and not late:IsShown(),
        "A blank slot at PLAYER_LOGIN must retain its detached position while awaiting native chat data")
    FCF_Close(late)
    loader:fire("UPDATE_CHAT_WINDOWS")
    assert(addon.db.savedMainPositions.ChatFrame5 and not late:IsShown(),
        "Another blank native Close after world entry cannot establish that the saved tab was deleted")
    chatWindowPresentation[5].name, chatWindowPresentation[5].shown = "Late second tab", true
    late:Show()
    loader:fire("UPDATE_FLOATING_CHAT_WINDOWS")
    assert(addon.db.savedMainPositions.ChatFrame5.x == 1600 and addon.db.savedWorkspacePositions.ChatFrame4 == saved,
        "Two different slots must retain their assigned sides when their native data arrives independently")
    FCF_RestorePositionAndDimensions(live)
    FCF_RestorePositionAndDimensions(late)
    assert(math.abs(live:GetLeft()-295.7)<0.01 and math.abs(late:GetLeft()-1600)<0.01,
        "The actual detached workspace and Mainhand positions must recover after independent native updates")
    assert(addon.db.savedMainPositions.ChatFrame8 and not retired:IsShown(),
        "A dormant position cannot reopen an unused native slot")
    FCF_OpenNewWindow("Unavailable")
    assert(addon.db.savedMainPositions.ChatFrame8, "A failed native open cannot retire a pending slot")
    nextChatSlot = 8
    FCF_OpenNewWindow("Reused slot")
    nextChatSlot = nil
    assert(not addon.db.savedMainPositions.ChatFrame8 and addon.db.savedMainPositions.ChatFrame5,
        "Reusing the exact slot for a new window must discard its prior position without affecting its neighbor")
    assert(not addon.db.savedWorkspacePositions.ChatFrame6 and not redocked:IsShown(),
        "A tab that returns docked must keep Blizzard's visibility and relinquish the old workspace anchor")
    assert(addon.db.savedWorkspacePositions.ChatFrame7 == saved,
        "Unknown native state must not be treated as confirmation that a saved window is closed")
    addon.Canvas:RestorePersistentFrames()
    assert(not unreported:IsShown(), "Generic restoration must not reopen a blank slot with stale open-panel ownership")
    GeneralDockManager.DOCKED_CHAT_FRAMES, GeneralDockManager.selected = oldMembers, oldSelected
    FCF_PopInWindow(late)
    assert(not addon.db.savedMainPositions.ChatFrame5,
        "A genuine menu Close following UPDATE_FLOATING_CHAT_WINDOWS must immediately retire its saved Mainhand location")
    chatWindowPresentation[4].shown = false
    FCF_Close(nil, live)
    assert(not addon.db.savedWorkspacePositions.ChatFrame4 and not addon.db.openWorkspacePanels.ChatFrame4,
        "A direct native close after login must retire the detached placement immediately")
    ChatFrame4, ChatFrame5, chatWindowPresentation[4], chatWindowPresentation[5] = nil, nil, nil, nil
    ChatFrame6, chatWindowPresentation[6] = nil, nil
    ChatFrame7, addon.db.savedWorkspacePositions.ChatFrame7, addon.db.openWorkspacePanels.ChatFrame7 = nil, nil, nil
    ChatFrame8, chatWindowPresentation[8] = nil, nil
end

ChatFrame1:SetSize(800, 257)
FCF_SavePositionAndDimensions(ChatFrame1)
assert(addon.db.savedWorkspacePositions.ChatFrame1.width == 800
    and addon.db.savedWorkspacePositions.ChatFrame1.height == 257,
    "An explicit Forever chat resize must update the workspace dimensions")

-- 3. Run AlignChatFrame and AlignHUDFrames - verify ChatFrame1 is NOT moved to game view screen
addon.HUD:AlignHUDFrames()
local lastPt = ChatFrame1.points[#ChatFrame1.points]
print("LASTPT IS:", lastPt[1]); assert(lastPt[1] == "TOPLEFT", "ChatFrame1 must be anchored at BOTTOMLEFT")
assert(lastPt[4] < metrics.deckWidth, "ChatFrame1 must remain on workspace monitor (< deckWidth), got x=" .. tostring(lastPt[4]))

-- 4. Simulate /reload
addon.db.openWorkspacePanels["ChatFrame1"] = true
ChatFrame1:SetSize(460, 220)
addon.Canvas:EnableFreeDragging()
addon.HUD:AlignHUDFrames()
addon.Canvas:RestorePersistentFrames()

local reloadPt = ChatFrame1.points[#ChatFrame1.points]
assert(reloadPt[1] == "TOPLEFT", "ChatFrame1 point after reload must be BOTTOMLEFT")
assert(reloadPt[4] < metrics.deckWidth, "ChatFrame1 must remain on workspace monitor after reload, got x=" .. tostring(reloadPt[4]))
assert(addon.db.savedWorkspacePositions["ChatFrame1"] ~= nil, "savedWorkspacePositions for ChatFrame1 must still exist")
assert(ChatFrame1:GetWidth() == 800 and ChatFrame1:GetHeight() == 257,
    "Reload restoration must reapply the last explicitly saved chat dimensions")

-- A stale generic workspace record for Forever's docked Combat Log must never
-- override the native dock-relative geometry or synthesize visibility. This is
-- the exact Beta 21 failure reported after Span Now and again after /reload.
ChatFrame2:SetSize(752, 537)
ChatFrame2:ClearAllPoints()
ChatFrame2:SetPoint("TOPLEFT", ChatFrame1, "TOPLEFT", 0, -25)
ChatFrame2:Hide()
ChatFrame2Tab.GetParent = function() return GeneralDockManager end
table.insert(GeneralDockManager.DOCKED_CHAT_FRAMES, ChatFrame2)
chatWindowPresentation[2].docked = true
addon.db.savedWorkspacePositions.ChatFrame2 = {
    point = "TOPLEFT", x = 1999, y = 645, width = 430, height = 120,
}
addon.db.openWorkspacePanels.ChatFrame2 = true
local combatWritesBeforeGenericRestore = CountChatStateWrites(2)
addon.Canvas:RestorePersistentFrames()
local combatPoint, combatRelative, combatRelativePoint, combatX, combatY =
    ChatFrame2:GetPoint(1)
assert(not ChatFrame2:IsShown()
        and ChatFrame2:GetWidth() == 752 and ChatFrame2:GetHeight() == 537
        and combatPoint == "TOPLEFT" and combatRelative == ChatFrame1
        and combatRelativePoint == "TOPLEFT" and combatX == 0 and combatY == -25
        and addon.db.savedWorkspacePositions.ChatFrame2 ~= nil
        and CountChatStateWrites(2) == combatWritesBeforeGenericRestore,
    "Generic reload restoration must leave Forever's docked Combat Log entirely to Blizzard")

-- The same boundary applies to custom secondary chat frames even while dock
-- membership is transiently absent. Their settlement-gated tracked-chat path
-- remains responsible for proving detachment before replaying a saved position.
table.remove(GeneralDockManager.DOCKED_CHAT_FRAMES)
ChatFrame3:SetSize(640, 300)
ChatFrame3:ClearAllPoints()
ChatFrame3:SetPoint("TOPLEFT", ChatFrame1, "TOPLEFT", 20, -40)
ChatFrame3:Hide()
ChatFrame3Tab.GetParent = function() return ChatFrame3 end
addon.db.savedWorkspacePositions.ChatFrame3 = {
    point = "TOPLEFT", x = 180, y = 900, width = 430, height = 210,
}
addon.db.openWorkspacePanels.ChatFrame3 = true
addon.Canvas:RestorePersistentFrames()
addon.Canvas:RestoreWorkspacePosition(ChatFrame3)
local customPoint, customRelative, customRelativePoint, customX, customY =
    ChatFrame3:GetPoint(1)
assert(not ChatFrame3:IsShown()
        and ChatFrame3:GetWidth() == 640 and ChatFrame3:GetHeight() == 300
        and customPoint == "TOPLEFT" and customRelative == ChatFrame1
        and customRelativePoint == "TOPLEFT" and customX == 20 and customY == -40,
    "Generic restoration must not treat transient Forever dock absence as detached ownership")

-- The guard is Forever-specific. Other clients retain generic secondary-chat
-- restoration behavior.
addon.isForever = false
addon.Canvas:RestoreWorkspacePosition(ChatFrame3)
assert(ChatFrame3:GetWidth() == 430 and ChatFrame3:GetHeight() == 210
        and select(4, ChatFrame3:GetPoint(1)) == 180,
    "Non-Forever secondary chat restoration must remain unchanged")
addon.isForever = true
addon.db.savedWorkspacePositions.ChatFrame2 = nil
addon.db.savedWorkspacePositions.ChatFrame3 = nil
addon.db.openWorkspacePanels.ChatFrame2 = nil
addon.db.openWorkspacePanels.ChatFrame3 = nil
table.remove(GeneralDockManager.DOCKED_CHAT_FRAMES)
ChatFrame2Tab.GetParent = function() return ChatFrame2 end
chatWindowPresentation[2].docked = false
addon.db.savedMainPositions.ChatFrame2 = originalCombatPosition

-- A detached custom tab can receive native saves before Companion spans or
-- after Blizzard puts it on Mainhand during login. Only a user drag changes
-- its saved monitor. Use the same native save, drag and dock hooks as the UI.
do
    addon.Canvas:EnableFreeDragging()
    local saved = {point="TOPLEFT", x=160, y=1000, width=440, height=230}
    addon.db.savedWorkspacePositions.ChatFrame3 = saved
    addon.db.savedMainPositions.ChatFrame3 = nil
    addon.db.openWorkspacePanels.ChatFrame3 = true
    ChatFrame3Tab.GetParent = function() return ChatFrame3 end
    chatWindowPresentation[3].shown, chatWindowPresentation[3].docked = true, false
    ChatFrame3:Show()
    ChatFrame3Tab:Show()
    metrics.isSpanned = false
    ChatFrame3:ClearAllPoints()
    ChatFrame3:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 80, 600)
    FCF_SavePositionAndDimensions(ChatFrame3)
    assert(addon.db.savedWorkspacePositions.ChatFrame3 == saved and ChatFrame3:GetLeft() == 80,
        "A single-window login must retain the workspace record and leave the native tab in place")
    FCF_RestorePositionAndDimensions(ChatFrame3)
    assert(ChatFrame3:GetLeft() == 2210 and addon.db.savedWorkspacePositions.ChatFrame3 == saved,
        "Native floating-chat restores must retain ownership in a single window")

    metrics.isSpanned = true
    FCF_RestorePositionAndDimensions(ChatFrame3)
    assert(ChatFrame3:GetLeft() == 160 and addon.db.savedWorkspacePositions.ChatFrame3 == saved,
        "An already visible tab must return to Offhand after a native restore with no Save or Show")
    ChatFrame3:ClearAllPoints()
    ChatFrame3:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 2300, 730)
    FCF_SavePositionAndDimensions(ChatFrame3)
    assert(addon.db.savedWorkspacePositions.ChatFrame3 == saved and ChatFrame3:GetLeft() == 160,
        "A late native save on Mainhand must restore the explicit workspace tab after the span")
    ChatFrame3:SetSize(475, 240)
    FCF_SavePositionAndDimensions(ChatFrame3)
    local resized = addon.db.savedWorkspacePositions.ChatFrame3
    assert(resized.width == 475 and resized.height == 240,
        "Resizing the detached tab on its workspace must still save its new dimensions")
    ChatFrame3:Hide()
    FCF_RestorePositionAndDimensions(ChatFrame3)
    assert(not ChatFrame3:IsShown() and ChatFrame3:GetLeft() == 2210,
        "A native restore must not reopen a hidden detached tab")
    ChatFrame3:Show()

    -- Blizzard puts the frame back on Mainhand, then the player drags it
    -- before Offhand's queued check can run. The late replay must yield.
    local after = C_Timer.After
    local timers = {}
    C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
    ChatFrame3:ClearAllPoints()
    ChatFrame3:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 2300, 730)
    FCF_SavePositionAndDimensions(ChatFrame3)
    assert(#timers > 0, "Late native save must wait for dock settlement")
    ChatFrame3:ClearAllPoints()
    ChatFrame3:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 2350, 690)
    ChatFrame3._OffhandDragging, MOVING_CHATFRAME = true, ChatFrame3
    FCF_StopDragging(ChatFrame3)
    ChatFrame3._OffhandDragging, MOVING_CHATFRAME = nil, nil
    for _, fn in ipairs(timers) do fn() end
    C_Timer.After = after
    assert(not addon.db.savedWorkspacePositions.ChatFrame3
        and addon.db.savedMainPositions.ChatFrame3.x == 2350 and ChatFrame3:GetLeft() == 2350,
        "An explicit tab drag to Mainhand must supersede a pending workspace replay")
    ChatFrame3._OffhandDragging, MOVING_CHATFRAME = true, ChatFrame3
    table.insert(GeneralDockManager.DOCKED_CHAT_FRAMES, ChatFrame3)
    FCF_DockFrame(ChatFrame3)
    ChatFrame3._OffhandDragging, MOVING_CHATFRAME = nil, nil
    assert(not addon.db.savedWorkspacePositions.ChatFrame3 and not addon.db.savedMainPositions.ChatFrame3,
        "Explicitly redocking the custom tab must retire its monitor placement")
    table.remove(GeneralDockManager.DOCKED_CHAT_FRAMES)
    addon.db.openWorkspacePanels.ChatFrame3 = nil
end

-- Simulate Forever's late native chat rebuild after the first Offhand pass.
-- Its save callback must reassert the committed Mainhand placement rather than
-- accepting the full-span centered anchor as a new user choice.
-- Forever may leave its legacy dock flags set on a visually detached frame;
-- current membership in the dock manager is the authoritative topology.
local immediateAfter = C_Timer.After
local settlementCallbacks = {}
C_Timer.After = function(delay, fn)
    settlementCallbacks[#settlementCallbacks + 1] = {delay=delay, fn=fn}
end
table.insert(GeneralDockManager.DOCKED_CHAT_FRAMES, ChatFrame2)
FCF_DockFrame(ChatFrame2)
FCF_SavePositionAndDimensions(ChatFrame2)
table.sort(settlementCallbacks, function(a, b) return a.delay < b.delay end)
local callbackIndex = 1
while settlementCallbacks[callbackIndex]
    and settlementCallbacks[callbackIndex].delay <= 0.25 do
    settlementCallbacks[callbackIndex].fn()
    callbackIndex = callbackIndex + 1
end
table.remove(GeneralDockManager.DOCKED_CHAT_FRAMES)
while settlementCallbacks[callbackIndex] do
    settlementCallbacks[callbackIndex].fn()
    callbackIndex = callbackIndex + 1
end
C_Timer.After = immediateAfter
assert(addon.db.savedMainPositions.ChatFrame2 ~= nil,
    "Transient reload-time dock and save callbacks must not delete detached chat state")
ChatFrame2.isDocked = 1
ChatFrame2.isStaticDocked = true
ChatFrame2.isLocked = true
ChatFrame2:Hide()
ChatFrame2Tab:Hide()
ChatFrame2:ClearAllPoints()
ChatFrame2:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
local combatWritesBeforeLateSave = CountChatStateWrites(2)
FCF_SavePositionAndDimensions(ChatFrame2)
assert(select(1, ChatFrame2:GetPoint(1)) == "CENTER"
    and not ChatFrame2:IsShown() and not ChatFrame2Tab:IsShown()
    and CountChatStateWrites(2) == combatWritesBeforeLateSave,
    "Late native saves must not auto-show, re-dock, or position a hidden Combat Log")

-- Returning a detached chat to Blizzard's primary dock relinquishes Offhand's
-- monitor snapshot and normalizes the tab to the primary chat dimensions.
ChatFrame2:Show()
ChatFrame2Tab:Show()
ChatFrame1:SetSize(760, 280)
ChatFrame1.fontSize = 18
ChatFrame2:SetSize(520, 240)
ChatFrame2.fontSize = 12
table.insert(GeneralDockManager.DOCKED_CHAT_FRAMES, ChatFrame2)
ChatFrame2._OffhandDragging = true
MOVING_CHATFRAME = ChatFrame2
FCF_DockFrame(ChatFrame2)
ChatFrame2._OffhandDragging = false
MOVING_CHATFRAME = nil
assert(addon.db.savedMainPositions.ChatFrame2 == nil
    and addon.db.savedWorkspacePositions.ChatFrame2 == nil,
    "Docking a detached chat must clear its Offhand monitor snapshot")
assert(ChatFrame2:GetWidth() == ChatFrame1:GetWidth()
    and ChatFrame2:GetHeight() == ChatFrame1:GetHeight(),
    "Docked chat tabs must inherit the primary chat frame size")
assert(ChatFrame2.fontSize == ChatFrame1.fontSize,
    "Docked chat tabs must inherit the primary chat frame font size")

-- Chattynator reuses ChatFrame1EditBox but anchors it to its own chat window.
-- Offhand must not move that shared edit box back to Blizzard's hidden frame.
local chattynatorFrame = makeMockFrame("ChattynatorPrimaryTestFrame", 800, 257)
ChatFrame1EditBox:ClearAllPoints()
ChatFrame1EditBox:SetPoint("TOPLEFT", chattynatorFrame, "BOTTOMLEFT", 0, 30)
C_AddOns = { IsAddOnLoaded = function(name) return name == "Chattynator" end }
addon.Canvas:RestoreWorkspacePosition(ChatFrame1)
local _, chatEditRelative = ChatFrame1EditBox:GetPoint(1)
assert(chatEditRelative == chattynatorFrame,
    "Offhand must preserve Chattynator's ChatFrame1EditBox anchor")
local chattyPrimaryPoints = chattynatorFrame:GetNumPoints()
local chattyEditPoints = ChatFrame1EditBox:GetNumPoints()
addon.HUD:AlignChatFrame(metrics)
assert(chattynatorFrame:GetNumPoints() == chattyPrimaryPoints
    and ChatFrame1EditBox:GetNumPoints() == chattyEditPoints
    and select(2, ChatFrame1EditBox:GetPoint(1)) == chattynatorFrame,
    "HUD alignment must fully yield Chattynator's window and shared edit box")

ChatFrame2.isDocked = 1
ChatFrame2:ClearAllPoints()
ChatFrame2:SetPoint("TOPLEFT", chattynatorFrame, "TOPLEFT", 0, -22)
ChatFrame2:SetPoint("BOTTOMRIGHT", chattynatorFrame, "BOTTOMRIGHT", -15, 0)
ChatFrame2:SetSize(615, 330)
addon.db.savedMainPositions.ChatFrame2 = {point="TOPLEFT", x=2860, y=1120}
local chattyCombatPoints = ChatFrame2:GetNumPoints()
addon.Canvas:RestoreWorkspacePosition(ChatFrame2)
assert(ChatFrame2:GetNumPoints() == chattyCombatPoints
    and ChatFrame2:GetWidth() == 615 and ChatFrame2:GetHeight() == 330,
    "Offhand must not reanchor or resize Chattynator's borrowed ChatFrame2")
assert(addon.db.savedMainPositions.ChatFrame2 == nil,
    "Chattynator ownership must clear stale native chat persistence")
C_AddOns = nil

-- 5. Test dragging ChatFrame1 back to game view screen (x = 2000 >= deckWidth)
MOVING_CHATFRAME = ChatFrame1
ChatFrame1Tab.scripts.OnDragStart(ChatFrame1Tab)
ChatFrame1:ClearAllPoints()
ChatFrame1:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 2000, 300)
FCF_StopDragging(ChatFrame1)
  ChatFrame1Tab.scripts.OnDragStop(ChatFrame1Tab)
  MOVING_CHATFRAME=nil

assert(addon.db.savedWorkspacePositions["ChatFrame1"] == nil, "savedWorkspacePositions for ChatFrame1 must be cleared when on game view screen")
local savedMainTop = addon.db.savedMainPositions.ChatFrame1.y
addon.HUD:AlignChatFrame(metrics)
assert(select(4, ChatFrame1:GetPoint(1)) == 2000,
    "Deliberate game-view placement must survive default-layout refresh; got "
        .. tostring(select(4, ChatFrame1:GetPoint(1))))
assert(select(1, ChatFrame1:GetPoint(1)) == "TOPLEFT"
    and select(5, ChatFrame1:GetPoint(1)) == savedMainTop,
    "Mainhand chat restoration must preserve the saved top edge instead of treating it as a bottom edge")

-- Newer Forever builds expose the primary chat as a native Edit Mode system.
-- Once that contract is present, Blizzard's active profile must be authoritative
-- and any historical Offhand coordinates must be discarded.
ChatFrame1.OnEditModeEnter = function(self) self.isInEditMode = true end
ChatFrame1.OnEditModeExit = function(self) self.isInEditMode = false end
addon.db.savedWorkspacePositions.ChatFrame1 = {x=100, y=300, width=800, height=257}
addon.db.savedMainPositions.ChatFrame1 = {point="TOPLEFT", x=2000, y=900}
addon.db.openWorkspacePanels.ChatFrame1 = true
local beforeForeverEditModePoint = {ChatFrame1:GetPoint(1)}
addon.Canvas:EnableFreeDragging()
assert(addon.db.savedWorkspacePositions.ChatFrame1 == nil
        and addon.db.savedMainPositions.ChatFrame1 == nil
        and addon.db.openWorkspacePanels.ChatFrame1 == nil,
    "Forever Edit Mode chat must relinquish historical Offhand persistence")
addon.HUD:AlignChatFrame(metrics)
assert(select(1, ChatFrame1:GetPoint(1)) == beforeForeverEditModePoint[1]
        and select(4, ChatFrame1:GetPoint(1)) == beforeForeverEditModePoint[4]
        and select(5, ChatFrame1:GetPoint(1)) == beforeForeverEditModePoint[5],
    "Forever Edit Mode chat must remain entirely Blizzard-owned")

-- Respect customized Edit Mode positions and avoid mutations during combat.
ChatFrame1.IsInDefaultPosition = function() return false end
local _, _, _, customX = ChatFrame1:GetPoint(1)
addon.HUD:AlignChatFrame(metrics)
assert(select(4, ChatFrame1:GetPoint(1)) == customX)
InCombatLockdown = function() return true end
ChatFrame1.IsInDefaultPosition = function() return true end
addon.HUD:AlignChatFrame(metrics)
assert(select(4, ChatFrame1:GetPoint(1)) == customX, "Chat relocation must wait until combat ends")

-- Forever owns its primary chat button strip through Edit Mode. Offhand must
-- not replay the saved side during reload/layout settlement.
local foreverButtonRepairs = 0
FCF_SetButtonSide = function() foreverButtonRepairs = foreverButtonRepairs + 1 end
addon.HUD:RepairChatButtons(ChatFrame1)
assert(foreverButtonRepairs == 0,
    "Forever chat buttons must remain wholly owned by Blizzard Edit Mode")

-- 6. Retail owns the primary chat frame while it remains on Mainhand. Offhand
-- must neither replay a legacy coordinate nor resize it after Edit Mode exits.
InCombatLockdown = function() return false end
addon.isForever = false
ChatFrame1.isStaticDocked = true
ChatFrame1.isInEditMode = true
ChatFrame1.OnEditModeEnter = function(self) self.isInEditMode = true end
ChatFrame1.OnEditModeExit = function(self) self.isInEditMode = false end
EditModeManagerFrame = makeMockFrame("EditModeManagerFrame", 510, 248)
EditModeManagerFrame.shown = true
addon.Canvas:EnableFreeDragging()
assert(EditModeManagerFrame._OffhandRetailChatExitHooked == true,
    "Retail Edit Mode exit must be observed")

addon.db.savedWorkspacePositions.ChatFrame1 = nil
addon.db.savedMainPositions.ChatFrame1 = {point="TOPLEFT", x=1750, y=1000}
ChatFrame1:ClearAllPoints()
ChatFrame1:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 2300, 180)
ChatFrame1:SetSize(640, 260)
addon.HUD:AlignChatFrame(metrics)
assert(select(1, ChatFrame1:GetPoint(1)) == "BOTTOMLEFT"
    and select(4, ChatFrame1:GetPoint(1)) == 2300
    and select(5, ChatFrame1:GetPoint(1)) == 180,
    "Offhand must yield to Retail Edit Mode while the primary chat is on Mainhand")
assert(ChatFrame1:GetWidth() == 640 and ChatFrame1:GetHeight() == 260,
    "Offhand must preserve Retail Edit Mode chat dimensions")

ChatFrame1.isInEditMode = false
EditModeManagerFrame.shown = false
EditModeManagerFrame.scripts.OnHide(EditModeManagerFrame)
assert(addon.db.savedMainPositions.ChatFrame1 == nil
    and addon.db.savedWorkspacePositions.ChatFrame1 == nil,
    "Retail Mainhand placement must clear stale Offhand chat coordinates")
addon.HUD:AlignChatFrame(metrics)
assert(select(1, ChatFrame1:GetPoint(1)) == "BOTTOMLEFT"
    and select(4, ChatFrame1:GetPoint(1)) == 2300
    and select(5, ChatFrame1:GetPoint(1)) == 180,
    "Retail Edit Mode chat placement must survive save-and-exit")

-- A deliberate workspace placement remains Offhand-owned. Capture it only
-- after Edit Mode exits, then use Blizzard's button-layout helper so the
-- channel/menu controls follow the primary chat frame.
local buttonRepairs = 0
FCF_SetButtonSide = function(frame, side, forceUpdate)
    assert(frame == ChatFrame1 and side == "left" and forceUpdate == true)
    buttonRepairs = buttonRepairs + 1
end
ChatFrame1.buttonSide = "left"
ChatFrame1.isInEditMode = true
EditModeManagerFrame.shown = true
ChatFrame1:ClearAllPoints()
ChatFrame1:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 100, 300)
addon.HUD:AlignChatFrame(metrics)
assert(addon.db.savedWorkspacePositions.ChatFrame1 == nil,
    "Workspace chat placement must not be captured mid-Edit-Mode")
ChatFrame1.isInEditMode = false
EditModeManagerFrame.shown = false
EditModeManagerFrame.scripts.OnHide(EditModeManagerFrame)
assert(addon.db.savedWorkspacePositions.ChatFrame1 ~= nil,
    "Retail workspace chat placement must be captured after Edit Mode exits")
assert(select(1, ChatFrame1:GetPoint(1)) == "TOPLEFT"
    and select(4, ChatFrame1:GetPoint(1)) < metrics.deckWidth,
    "Retail workspace chat must remain in the workspace after Edit Mode exits")
assert(buttonRepairs > 0, "Blizzard's chat-button layout must be repaired after a workspace move")

-- A stale saved anchor can already have a next-frame repair queued when Edit
-- Mode closes. Keep that repair dormant for Blizzard's complete close turn,
-- then capture the final native placement on the following turn.
addon.db.savedWorkspacePositions.ChatFrame1 = {
    x = 100, y = 557, width = 640, height = 257,
}
local editExitTimers = {}
local immediateEditExitAfter = C_Timer.After
C_Timer.After = function(_, fn)
    editExitTimers[#editExitTimers + 1] = fn
end
local function FlushEditExitTurn()
    local pending = editExitTimers
    editExitTimers = {}
    for _, fn in ipairs(pending) do fn() end
end

addon.HUD:RepairChatAnchor(ChatFrame1)
assert(#editExitTimers == 1, "A stale workspace anchor repair must be queued for the race test")
ChatFrame1:ClearAllPoints()
ChatFrame1:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 320, 420)
ChatFrame1.isInEditMode = false
EditModeManagerFrame.shown = false
EditModeManagerFrame.scripts.OnHide(EditModeManagerFrame)
assert(addon.Canvas:IsRetailEditModeChatSettlementActive(ChatFrame1),
    "Retail chat settlement must suspend stale anchor repair after Edit Mode closes")

-- Canvas restoration and native chat OnShow can run in the same closing turn,
-- independently of HUD anchor repair. All must yield to the final Edit Mode drop.
addon.Canvas.RestoreWorkspacePosition(ChatFrame1)
if ChatFrame1.scripts.OnShow then ChatFrame1.scripts.OnShow(ChatFrame1) end
assert(select(1, ChatFrame1:GetPoint(1)) == "BOTTOMLEFT"
        and select(4, ChatFrame1:GetPoint(1)) == 320
        and select(5, ChatFrame1:GetPoint(1)) == 420,
    "Canvas and chat OnShow must not replay stale positions during Edit Mode settlement")

FlushEditExitTurn()
assert(select(1, ChatFrame1:GetPoint(1)) == "BOTTOMLEFT"
        and select(4, ChatFrame1:GetPoint(1)) == 320
        and select(5, ChatFrame1:GetPoint(1)) == 420,
    "A queued stale repair must not overwrite the final Edit Mode chat placement")
assert(addon.Canvas:IsRetailEditModeChatSettlementActive(ChatFrame1)
        and #editExitTimers == 1,
    "Chat capture must wait through the complete native close turn")

FlushEditExitTurn()
C_Timer.After = immediateEditExitAfter
assert(not addon.Canvas:IsRetailEditModeChatSettlementActive(ChatFrame1),
    "Retail chat settlement must end after the final placement is captured")
assert(addon.db.savedWorkspacePositions.ChatFrame1
        and addon.db.savedWorkspacePositions.ChatFrame1.x == 320,
    "Retail Edit Mode must persist the settled workspace placement, not the stale anchor")
assert(select(1, ChatFrame1:GetPoint(1)) == "TOPLEFT"
        and select(4, ChatFrame1:GetPoint(1)) == 320,
    "The settled Retail workspace placement must remain visible after capture")

-- Retail's generic reload/zone restore must also respect native dock ownership.
-- A stale detached record used to show the inactive Combat Log over General.
addon.db.savedWorkspacePositions.ChatFrame2 = {x=100,y=600,width=430,height=120}
addon.db.savedMainPositions.ChatFrame2 = nil
addon.db.openWorkspacePanels.ChatFrame2 = true
GeneralDockManager.DOCKED_CHAT_FRAMES = {ChatFrame1, ChatFrame2}
ChatFrame2Tab.GetParent = function() return GeneralDockManager end
ChatFrame2:SetSize(752,537)
ChatFrame2:ClearAllPoints()
ChatFrame2:SetPoint("TOPLEFT",ChatFrame1,"TOPLEFT",0,-25)
ChatFrame2:Hide()
addon.Canvas:RestorePersistentFrames()
addon.Canvas:RestoreWorkspacePosition(ChatFrame2)
local dockPoint, dockRelative, dockRelativePoint, dockX, dockY = ChatFrame2:GetPoint(1)
assert(not ChatFrame2:IsShown() and ChatFrame2:GetWidth() == 752 and ChatFrame2:GetHeight() == 537
        and dockPoint == "TOPLEFT" and dockRelative == ChatFrame1
        and dockRelativePoint == "TOPLEFT" and dockX == 0 and dockY == -25,
    "Retail generic restore must preserve inactive docked chat visibility, dimensions and anchors")
ChatFrame2:Show()
addon.Canvas:RestorePersistentFrames()
assert(ChatFrame2:IsShown() and ChatFrame2:GetWidth() == 752
        and select(2, ChatFrame2:GetPoint(1)) == ChatFrame1,
    "Retail generic restore must also leave the selected docked tab under native ownership")
GeneralDockManager.DOCKED_CHAT_FRAMES = {ChatFrame1}
ChatFrame2Tab.GetParent = function() return ChatFrame2 end
addon.Canvas:RestoreWorkspacePosition(ChatFrame2)
assert(ChatFrame2:GetWidth() == 430 and ChatFrame2:GetHeight() == 120
        and select(2, ChatFrame2:GetPoint(1)) == UIParent,
    "Retail detached chat must retain its explicit workspace restoration")

print("PASS: ChatFrame1 workspace persistence and Retail Edit Mode ownership verified!")

-- Automatic chat docking may be disabled while the player still explicitly
-- places chat on Offhand. Late native anchors must not erase that placement.
addon.db.dockChat = false
addon.db.savedWorkspacePositions.ChatFrame1 = {x=120,y=610,width=640,height=257}
ChatFrame1:ClearAllPoints()
ChatFrame1:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",0,0)
addon.HUD:RepairChatAnchor(ChatFrame1)
assert(select(1,ChatFrame1:GetPoint(1)) == "TOPLEFT"
        and select(4,ChatFrame1:GetPoint(1)) == 120
        and select(5,ChatFrame1:GetPoint(1)) == 610,
    "explicit workspace placement must survive a native reset with automatic chat docking disabled")
assert(addon.db.savedWorkspacePositions.ChatFrame1.x == 120,
    "native reset recovery must not replace the player's saved workspace drop")

-- A detached restore can have a next-frame replay pending when Blizzard docks
-- the tab. That replay must not resize/reanchor the newly selected docked tab.
local chatTimers = {}
local originalAfter = C_Timer.After
C_Timer.After = function(_, callback) chatTimers[#chatTimers+1] = callback end
GeneralDockManager.DOCKED_CHAT_FRAMES = {ChatFrame1}
ChatFrame2Tab.GetParent = function() return ChatFrame2 end
ChatFrame2:Show()
ChatFrame2.scripts.OnShow(ChatFrame2)
assert(#chatTimers > 0, "fixture must queue a detached-chat position replay")
GeneralDockManager.DOCKED_CHAT_FRAMES = {ChatFrame1,ChatFrame2}
ChatFrame2Tab.GetParent = function() return GeneralDockManager end
ChatFrame2:SetSize(752,537)
ChatFrame2:ClearAllPoints()
ChatFrame2:SetPoint("TOPLEFT",ChatFrame1,"TOPLEFT",0,-25)
for _, callback in ipairs(chatTimers) do callback() end
C_Timer.After = originalAfter
assert(ChatFrame2:GetWidth() == 752 and select(2,ChatFrame2:GetPoint(1)) == ChatFrame1,
    "pending detached-chat replay must yield to a newly docked tab")

local previousLoadState = C_AddOns
C_AddOns = {IsAddOnLoaded=function(name) return name == "EllesmereUIChat" end}
ChatFrame2:Hide()
addon.db.savedWorkspacePositions.ChatFrame2 = {x=100,y=600,width=430,height=120}
addon.db.openWorkspacePanels.ChatFrame2 = true
addon.Canvas:RestorePersistentFrames()
addon.HUD:AlignChatFrame(metrics)
assert(not ChatFrame2:IsShown() and ChatFrame2:GetWidth() == 752,
    "Ellesmere chat ownership must prevent generic stale-record resurrection")
C_AddOns = previousLoadState
GeneralDockManager.selected = ChatFrame2
ChatFrame1:Hide()
addon.db.openWorkspacePanels.ChatFrame1 = true
addon.Canvas:RestorePersistentFrames()
assert(not ChatFrame1:IsShown(),
    "saved primary chat must not be shown over a currently selected Combat Log")
GeneralDockManager.selected = ChatFrame1
addon.db.savedWorkspacePositions.ChatFrame1 = {x=120,y=610,width=640,height=257}
addon.db.openWorkspacePanels.ChatFrame1 = true
addon.Canvas:RestorePersistentFrames()
assert(ChatFrame1:IsShown(), "native selection of General must still allow primary-chat visibility recovery")
print("PASS: late native chat reset, queued redocking and Ellesmere ownership")

-- On original Wrath, FloatingChatFrame_Update calls Show before FCF_DockFrame.
-- GetChatWindowInfo's ninth result is the saved dock slot (2 for Combat Log).
do
    local oldWrath, oldBuild, oldRealm = addon.isLegacyWrath, addon.clientBuild, C_Realm
    local oldInfo, oldMembers = FCF_GetChatWindowInfo, GeneralDockManager.DOCKED_CHAT_FRAMES
    local oldGetParent = ChatFrame2Tab.GetParent
    local oldHasMember = FCFDock_HasDockedChatFrame
    local savedMain, savedWorkspace = addon.db.savedMainPositions.ChatFrame2, addon.db.savedWorkspacePositions.ChatFrame2
    local oldOpen = addon.db.openWorkspacePanels.ChatFrame2
    addon.isLegacyWrath, addon.clientBuild, C_Realm = true, "12340", nil
    local shown, dockSlot = 1, 2
    FCF_GetChatWindowInfo = function(id)
        if id ~= 2 then return oldInfo(id) end
        return "Journal de combat", 14, 0.2, 0.2, 0.2, 0.5, shown, 1, dockSlot
    end
    FCFDock_HasDockedChatFrame = function(dock, frame)
        for _, member in ipairs(dock.DOCKED_CHAT_FRAMES) do if member == frame then return true end end
        return false
    end
    local function checkReport(inDock)
        for _, line in ipairs(addon.CanvasChat:GetPlacementDiagnostics()) do
            if line:match("^ChatFrame2 ") then
                assert(line:find(" | inDock=" .. inDock, 1, true), "report must distinguish membership from a saved dock slot")
                return
            end
        end
        error("Combat Log missing from chat diagnostics")
    end
    GeneralDockManager.DOCKED_CHAT_FRAMES = {ChatFrame1}
    GeneralDockManager.selected = ChatFrame1
    ChatFrame1:Show()
    ChatFrame2.isDocked = nil
    ChatFrame2Tab.GetParent = function() return UIParent end
    ChatFrame2:ClearAllPoints()
    ChatFrame2:SetPoint("BOTTOMLEFT", ChatFrame1, "BOTTOMLEFT", 0, 0)
    addon.db.savedWorkspacePositions.ChatFrame2 = {x=120,y=610,width=640,height=257}
    addon.db.openWorkspacePanels.ChatFrame2 = true
    local writesBefore = CountChatStateWrites(2)
    ChatFrame2:Show()
    ChatFrame2.scripts.OnShow(ChatFrame2)
    assert(CountChatStateWrites(2) == writesBefore and select(2,ChatFrame2:GetPoint(1)) == ChatFrame1,
        "Wrath's OnShow before native docking must not turn a saved Combat Log tab into a floating window")

    GeneralDockManager.DOCKED_CHAT_FRAMES = {ChatFrame1, ChatFrame2}
    ChatFrame2Tab.GetParent = function() return GeneralDockManager end
    checkReport("yes")
    for _, selected in ipairs({ChatFrame1, ChatFrame2}) do
        GeneralDockManager.selected = selected
        if selected == ChatFrame1 then ChatFrame1:Show(); ChatFrame2:Hide()
        else ChatFrame2:Show(); ChatFrame1:Hide() end
        addon.Canvas:RestorePersistentFrames()
        assert(ChatFrame1:IsShown() == (selected == ChatFrame1) and ChatFrame2:IsShown() == (selected == ChatFrame2),
            "the selected Wrath tab must remain the only visible message frame")
    end
    GeneralDockManager.selected = nil
    ChatFrame1:Hide()
    addon.Canvas:RestorePersistentFrames()
    assert(not ChatFrame1:IsShown(), "the primary message frame must wait for Wrath to choose its tab")
    -- A closed window can still have an obsolete Offhand open/position record.
    GeneralDockManager.selected, GeneralDockManager.DOCKED_CHAT_FRAMES = ChatFrame1, {ChatFrame1}
    ChatFrame2Tab.GetParent = function() return UIParent end
    shown, dockSlot = nil, nil
    ChatFrame1:Show()
    ChatFrame2:Hide()
    addon.Canvas:RestorePersistentFrames()
    assert(not ChatFrame2:IsShown() and CountChatStateWrites(2) == writesBefore,
        "Wrath's saved workspace must not reopen a hidden Combat Log over General")
    -- A deliberately detached visible Combat Log still has its own position.
    shown = 1
    ChatFrame2:Show()
    ChatFrame2.scripts.OnShow(ChatFrame2)
    checkReport("no")
    assert(ChatFrame1:IsShown() and ChatFrame2:IsShown() and select(2,ChatFrame2:GetPoint(1)) == UIParent
        and select(4,ChatFrame2:GetPoint(1)) == 120 and CountChatStateWrites(2) == writesBefore,
        "explicit floating placement should restore without writing Wrath's dock or shown flags")
    addon.db.savedMainPositions.ChatFrame2, addon.db.savedWorkspacePositions.ChatFrame2 = nil, nil
    ChatFrame2:ClearAllPoints()
    ChatFrame2:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 2770, 375)
    ChatFrame2.scripts.OnShow(ChatFrame2)
    addon.Canvas:RestorePersistentFrames()
    assert(ChatFrame2:IsShown() and select(4,ChatFrame2:GetPoint(1)) == 2770
        and select(5,ChatFrame2:GetPoint(1)) == 375 and CountChatStateWrites(2) == writesBefore,
        "the player's independently positioned window must keep its own anchor")
    addon.db.savedMainPositions.ChatFrame2, addon.db.savedWorkspacePositions.ChatFrame2 = savedMain, savedWorkspace
    addon.db.openWorkspacePanels.ChatFrame2 = oldOpen
    addon.isLegacyWrath, addon.clientBuild, C_Realm = oldWrath, oldBuild, oldRealm
    FCF_GetChatWindowInfo, GeneralDockManager.DOCKED_CHAT_FRAMES = oldInfo, oldMembers
    FCFDock_HasDockedChatFrame = oldHasMember
    ChatFrame2Tab.GetParent = oldGetParent
    print("PASS: original Wrath tab selection, pending dock membership, hidden and floating Combat Log")
end

do
    local previous = C_AddOns
    local oldVisible, oldAlpha = ChatFrame1.IsVisible, ChatFrame1.GetEffectiveAlpha
    C_AddOns = {IsAddOnLoaded = function(name) return name == "EllesmereUIChat" end}
    ChatFrame1.IsVisible = function() return true end
    ChatFrame1.GetEffectiveAlpha = function() return 0 end
    local point, relative, anchor, x, y = ChatFrame1:GetPoint(1)
    local report = table.concat(addon.CanvasChat:GetPlacementDiagnostics(false), "\n")
    assert(report:find("ChatProviders=EllesmereUIChat", 1, true)
        and report:find("DockSelected=ChatFrame1", 1, true),
        "chat support must distinguish the loaded chat addon from the selected native tab")
    assert(report:find("ChatFrame1 shown=yes | visible=yes | effectiveAlpha=0.000", 1, true),
        "shown chat and transparent chat must be distinguishable in a report")
    local afterPoint, afterRelative, afterAnchor, afterX, afterY = ChatFrame1:GetPoint(1)
    assert(point == afterPoint and relative == afterRelative and anchor == afterAnchor
        and x == afterX and y == afterY and ChatFrame1:IsShown(),
        "collecting chat diagnostics must leave the native anchor and visibility intact")
    C_AddOns = previous
    ChatFrame1.IsVisible, ChatFrame1.GetEffectiveAlpha = oldVisible, oldAlpha
    print("PASS: read-only chat provider, dock selection and transparency diagnostics")
end


-- Moonweaver's short Offhand ends above the native bottom-left chat input.
do
    assert(loadfile("Core/WorkspaceRegions.lua"))("Offhand", addon)
    addon.isForever, addon.db.enabled, addon.db.dockChat = true, true, true
    addon.db.chatPosition, addon.db.savedWorkspacePositions.ChatFrame1 = "GAME", nil
    local span = {isSpanned=true, workspaceLeft=0, workspaceBottom=640,
        workspaceRight=1097, workspaceTop=1097, gameLeft=1097, gameBottom=0,
        gameRight=3048, gameTop=1097}
    addon.Viewport.GetMetrics = function() return span end
    ChatFrame1 = makeMockFrame("ChatFrame1", 609, 800)
    local chat = ChatFrame1
    chat.IsForbidden = function() return false end
    chat.IsProtected = function() return false end
    chat.OnEditModeEnter = function() end
    chat.OnEditModeExit = function() end
    ChatFrame1Tab = nil
    ChatFrame1EditBox = makeMockFrame("ChatFrame1EditBox", 630, 32)
    local box = ChatFrame1EditBox
    box:SetPoint("BOTTOMLEFT", chat, "BOTTOMLEFT", -5, -34)
    box.GetLeft = function() return chat:GetLeft() - 5 end
    box.GetBottom = function() return chat:GetBottom() - 34 end
    local function place(x,y)
        chat:ClearAllPoints()
        chat:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y)
    end
    local function within()
        return chat:GetLeft() >= span.gameLeft and chat:GetTop() <= span.gameTop
            and box:GetLeft() >= span.gameLeft and box:GetBottom() >= span.gameBottom
            and box:GetRight() <= span.gameRight
    end
    place(53,57)
    addon.CanvasChat.UpdateMainhandBounds(span)
    assert(within() and chat:GetLeft() == 1150 and box:GetBottom() == 23)
    addon.CanvasChat.UpdateMainhandBounds(span)
    assert(chat:GetLeft() == 1150 and chat:GetWidth() == 609 and chat:GetHeight() == 800)
    assert(select(2,box:GetPoint()) == chat and not addon.db.savedWorkspacePositions.ChatFrame1)
    addon.CanvasChat.UpdateMainhandBounds(nil)
    assert(chat:GetLeft() == 53 and chat:GetBottom() == 57, "window restore must release the native offset")
    addon.CanvasChat.UpdateMainhandBounds(span)
    place(1600,100)
    addon.CanvasChat.UpdateMainhandBounds(nil)
    assert(chat:GetLeft() == 1600, "a newer native anchor supersedes the temporary span correction")
    chat.isInEditMode = true
    place(40,20)
    assert(chat:GetLeft() == 40)
    chat.isInEditMode = false
    addon.db.chatPosition = "DECK"
    addon.CanvasChat.UpdateMainhandBounds(span)
    assert(chat:GetLeft() == 40)
    addon.db.chatPosition = "GAME"
    addon.db.savedWorkspacePositions.ChatFrame1 = {x=40,y=20}
    addon.CanvasChat.UpdateMainhandBounds(span)
    assert(chat:GetLeft() == 40)
    addon.db.savedWorkspacePositions.ChatFrame1 = nil
    chat:SetSize(400,100)
    place(40,730)
    assert(chat:GetLeft() == 40, "a deliberate reachable workspace placement must survive")
    C_AddOns = {IsAddOnLoaded = function(name) return name == "Chattynator" end}
    place(40,20)
    addon.CanvasChat.UpdateMainhandBounds(span)
    assert(chat:GetLeft() == 40)
    C_AddOns = nil
    addon.CanvasChat.UpdateMainhandBounds(span)
    assert(within(), "the attached input below the message area must also fit")
    print("PASS: reversible Forever Mainhand chat and edit box placement")

    -- Reporter geometry: 1080x1920 portrait Offhand on the left (0..548.571 x 0..975.238),
    -- 3840x2160 Mainhand on the right raised 240px (548.571..2499.048 x 121.905..1219.048).
    local prevManager = EditModeManagerFrame
    local editShown = false
    EditModeManagerFrame = {
        IsShown = function() return editShown end,
        HookScript = function() error("Forever must not hook EditModeManagerFrame scripts") end,
    }
    local portraitSpan = {
        isSpanned = true,
        workspaceLeft = 0, workspaceBottom = 0, workspaceRight = 548.571, workspaceTop = 975.238,
        gameLeft = 548.571, gameBottom = 121.905, gameRight = 2499.048, gameTop = 1219.048,
    }
    addon.Viewport.GetMetrics = function() return portraitSpan end
    chat:SetSize(410, 131)
    box:SetSize(426, 32)
    box.GetLeft = function() return chat:GetLeft() - 5 end
    box.GetBottom = function() return chat:GetBottom() - 34 end
    ChatFrame1Tab = makeMockFrame("ChatFrame1Tab", 80, 30)
    ChatFrame1Tab.GetLeft = function() return chat:GetLeft() end
    ChatFrame1Tab.GetBottom = function() return chat:GetBottom() + chat:GetHeight() end
    chat.buttonFrame = makeMockFrame("ChatFrame1ButtonFrame", 29, 131)
    chat.buttonFrame.GetLeft = function() return chat:GetLeft() - 34 end
    chat.buttonFrame.GetBottom = function() return chat:GetBottom() end

    do
        local oldEnum, oldPresets = Enum, EditModePresetLayoutManager
        Enum = {EditModePresetLayouts={Modern=1}, EditModeSystem={ChatFrame=12}}
        EditModePresetLayoutManager = {GetModernSystemMap=function()
            return {[12]={anchorInfo={point="BOTTOMLEFT", relativePoint="BOTTOMLEFT",
                relativeTo="UIParent", offsetX=35, offsetY=145}}}
        end}
        local modern = true
        EditModeManagerFrame.IsActiveLayoutPreset = function() return modern end
        EditModeManagerFrame.GetActiveLayoutInfo = function() return {layoutIndex=1} end
        portraitSpan.companionTopology, portraitSpan.topologyStatus = true, "READY"
        place(35,145)
        local function update() addon.CanvasChat.UpdateMainhandBounds(portraitSpan) end
        update(); update()
        assert(math.abs(chat:GetLeft()-583.571)<.01 and math.abs(chat:GetBottom()-266.905)<.01)
        addon.CanvasChat.UpdateMainhandBounds({isSpanned=false})
        assert(chat:GetLeft()==35 and chat:GetBottom()==145)
        update()
        modern=false
        addon.CanvasChat.UpdateMainhandBounds({isSpanned=false})
        assert(math.abs(chat:GetLeft()-583.571)<.01, "the new layout now owns this same point")
        place(35,145); update()
        assert(chat:GetLeft()==35, "matching custom layout must survive")
        modern=true
        place(36,145); update()
        assert(chat:GetLeft()==36, "never infer Modern from a nearby drop")
        portraitSpan.companionTopology, portraitSpan.topologyStatus = nil, nil
        EditModeManagerFrame.IsActiveLayoutPreset, EditModeManagerFrame.GetActiveLayoutInfo = nil, nil
        Enum, EditModePresetLayoutManager = oldEnum, oldPresets
    end

    -- Moving ChatFrame1 from Mainhand to Offhand in Edit Mode and exiting must
    -- keep it on Offhand even when buttonFrame/EditBox/Tab overhang an edge.
    local offhandDrops = {
        {x = 0, y = 0, label = "extreme bottom-left"},
        {x = 15, y = 25, label = "near bottom-left"},
        {x = 34, y = 129.301, label = "left edge with buttonFrame overhang"},
        {x = 138, y = 400, label = "near right seam with EditBox overhang"},
        {x = 50, y = 844, label = "near top edge with Tab overhang"},
    }
    for _, drop in ipairs(offhandDrops) do
        place(582.571, 251.206)
        addon.CanvasChat.UpdateMainhandBounds(portraitSpan)
        editShown = true
        chat.isInEditMode = true
        place(drop.x, drop.y)
        addon.CanvasChat.UpdateMainhandBounds(portraitSpan)
        editShown = false
        chat.isInEditMode = false
        addon.CanvasChat.UpdateMainhandBounds(portraitSpan)
        assert(math.abs(chat:GetLeft() - drop.x) < 0.01 and math.abs(chat:GetBottom() - drop.y) < 0.01,
            "Offhand Edit Mode drop (" .. drop.label .. ") must not bounce back to Mainhand")
    end

    -- A full-width chat window filling the portrait Offhand must also survive.
    chat:SetSize(540, 200)
    box:SetSize(556, 32)
    place(4, 40)
    addon.CanvasChat.UpdateMainhandBounds(portraitSpan)
    assert(math.abs(chat:GetLeft() - 4) < 0.01 and math.abs(chat:GetBottom() - 40) < 0.01,
        "wide portrait Offhand chat must remain on Offhand")

    -- Moving ChatFrame1 near Mainhand's bottom-left edge must only nudge by
    -- child clearance, never double-shifting by gameLeft or gameBottom.
    chat:SetSize(410, 131)
    box:SetSize(426, 32)
    place(560, 140)
    addon.CanvasChat.UpdateMainhandBounds(portraitSpan)
    assert(math.abs(chat:GetLeft() - 582.571) < 0.05 and math.abs(chat:GetBottom() - 155.905) < 0.05,
        "Mainhand edge overhang must nudge minimally without double-shifting by gameLeft/gameBottom")

    -- A frame stranded in the physical dead void above portrait Offhand is still rescued.
    place(50, 1050)
    addon.CanvasChat.UpdateMainhandBounds(portraitSpan)
    assert(chat:GetLeft() >= portraitSpan.gameLeft,
        "dead-void anchor above portrait Offhand must still recover onto Mainhand")

    -- Right-side Offhand drop near the seam/bottom-left must stay on Offhand.
    local rightOffhandSpan = {
        isSpanned = true,
        gameLeft = 0, gameBottom = 0, gameRight = 1920, gameTop = 1080,
        workspaceLeft = 1920, workspaceBottom = 0, workspaceRight = 3840, workspaceTop = 1080,
    }
    addon.Viewport.GetMetrics = function() return rightOffhandSpan end
    place(1930, 20)
    addon.CanvasChat.UpdateMainhandBounds(rightOffhandSpan)
    assert(math.abs(chat:GetLeft() - 1930) < 0.01 and math.abs(chat:GetBottom() - 20) < 0.01,
        "right-side Offhand chat drop must not bounce back to Mainhand")

    -- Bottom-aligned 1440p Mainhand with a 1080p Offhand starting two pixels up.
    -- The center of the message area is on Offhand, but its tab starts at 1131.
    local shortRight = {
        isSpanned = true, screenWidth = 4480, screenHeight = 1440,
        gameLeft = 0, gameBottom = 0, gameRight = 2560, gameTop = 1440,
        workspaceLeft = 2560, workspaceBottom = 2, workspaceRight = 4480, workspaceTop = 1082,
    }
    addon.Viewport.GetMetrics = function() return shortRight end
    editShown = true
    place(2700, 1000)
    assert(ChatFrame1Tab:GetBottom() == 1131, "chat must remain draggable while choosing its placement")
    editShown = false
    addon.CanvasChat.UpdateMainhandBounds(shortRight)
    assert(chat:GetLeft() == 2700 and ChatFrame1Tab:GetTop() == 1082,
        "lower the entirely stranded tab just onto the same Offhand without moving it sideways")
    local correctedAnchor = chat.points[1]
    addon.CanvasChat.UpdateMainhandBounds(shortRight)
    assert(chat.points[1] == correctedAnchor, "repeated layout must leave the recovered anchor in place")
    addon.CanvasChat.UpdateMainhandBounds(nil)
    assert(chat:GetLeft() == 2700 and chat:GetBottom() == 1000,
        "restoring the game window must release the temporary tab correction")

    place(2700, 1000)
    assert(ChatFrame1Tab:GetTop() == 1082)
    shortRight.workspaceBottom, shortRight.workspaceTop = 360, 1440
    addon.CanvasChat.UpdateMainhandBounds(shortRight)
    assert(chat:GetLeft() == 2700 and chat:GetBottom() == 1000,
        "raising Offhand while spanned must release the correction when the original tab is reachable")
    shortRight.workspaceBottom, shortRight.workspaceTop = 2, 1082

    place(2700, 1000)
    place(2800, 940) -- The lower 11 pixels of the tab are accessible.
    addon.CanvasChat.UpdateMainhandBounds(nil)
    assert(chat:GetLeft() == 2800 and chat:GetBottom() == 940,
        "a newer reachable placement must supersede the correction, including on unspan")

    place(2520, 1000) -- The message center is on Offhand; 40 pixels of the tab are on Mainhand.
    addon.CanvasChat.UpdateMainhandBounds(shortRight)
    assert(chat:GetLeft() == 2520 and chat:GetBottom() == 1000,
        "a tab reachable across the seam must retain its native placement")

    shortRight.primaryWorkspaceRegion = "right"
    shortRight.workspaceRegions = {
        {id="right", x=2560, y=2, width=1920, height=1080},
        {id="above", x=2560, y=1082, width=1920, height=358},
    }
    place(2700, 1000)
    addon.CanvasChat.UpdateMainhandBounds(shortRight)
    assert(chat:GetLeft() == 2700 and chat:GetBottom() == 1000,
        "a tab reachable on another workspace above the chat must retain its native placement")
    shortRight.primaryWorkspaceRegion, shortRight.workspaceRegions = nil, nil

    -- The workspace is in UIParent units while SetPoint uses the chat frame's scale.
    for _, part in ipairs({chat, ChatFrame1Tab, box, chat.buttonFrame}) do part.effectiveScale = 0.8 end
    place(3375, 1250)
    addon.CanvasChat.UpdateMainhandBounds(shortRight)
    assert(chat:GetLeft() == 3375 and math.abs(ChatFrame1Tab:GetTop() * 0.8 - 1082) < 0.01,
        "scaled chat must land on the physical workspace edge")
    addon.CanvasChat.UpdateMainhandBounds(nil)
    for _, part in ipairs({chat, ChatFrame1Tab, box, chat.buttonFrame}) do part.effectiveScale = 1 end

    -- Short Offhand bottom-edge drop stays on Offhand while deep dead void still rescues.
    addon.Viewport.GetMetrics = function() return span end
    chat:SetSize(400, 100)
    box:SetSize(416, 32)
    place(10, 650)
    addon.CanvasChat.UpdateMainhandBounds(span)
    assert(math.abs(chat:GetLeft() - 10) < 0.01 and math.abs(chat:GetBottom() - 650) < 0.01,
        "short Offhand bottom-edge drop must survive even with overhanging children")

    ChatFrame1Tab = nil
    chat.buttonFrame = nil
    EditModeManagerFrame = prevManager
    print("PASS: Forever Edit Mode Offhand chat placements and minimal Mainhand nudging verified")
end

do
    local fixture, bridge = {modules = {}, API = {BRIDGE_CONTRACT = 1}}
    assert(loadfile("Core/AddonResilience.lua"))("Offhand", fixture)
    assert(loadfile("Core/Bridges.lua"))("Offhand", fixture)
    assert(loadfile("Core/PopupBounds.lua"))("Offhand", fixture)
    local span = {
        screenWidth = 5440, screenHeight = 4225, paddedDualDisplay = true,
        gameLeft = 1440, gameRight = 4000, gameBottom = 1671, gameTop = 3111,
        workspaceLeft = 0, workspaceRight = 1440, workspaceBottom = 1665, workspaceTop = 4225,
    }
    fixture.API.IsForeverClient = function() return true end
    fixture.API.GetOptionsMetrics = function() return span end
    fixture.API.GetOptionsWindowHelpers = function() return fixture.PopupBounds.optionsWindowHelpers end
    fixture.API.RegisterAddonData = function() end
    fixture.API.RegisterBridge = function(_, registered) bridge = registered end
    assert(loadfile("Bridges/Chattynator/Bridge.lua"))("Offhand", fixture)
    local chat = makeMockFrame("ProviderPrimary", 820, 220)
    local handler = {GetPoint = function() return "TOPLEFT", chat end, IsForbidden = function() return false end}
    Chattynator = {API = {GetHyperlinkHandler = function() return handler end}}
    chat.GetID = function() return 1 end
    chat.GetParent = function() return handler end
    chat.IsForbidden = function() return false end
    chat.IsProtected = function() return false end
    chat:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 16, 17)
    local previousMetadata = C_AddOns
    C_AddOns = {GetAddOnMetadata=function() return "252" end}
    bridge:Refresh("layout")
    assert(chat:GetBottom()==17 and chat:GetLeft()==16, "no hidden point writes on an unreviewed provider")
    C_AddOns.GetAddOnMetadata=function() return "251" end
    bridge:Refresh("layout")
    assert(chat:GetBottom() == 1682 and chat:GetLeft() == 16, "recover the saved portrait margin")
    bridge:Refresh("tick")
    assert(chat:GetBottom() == 1682 and chat:GetNumPoints() == 1, "repeated updates must be stable")
    span.paddedDualDisplay = false
    bridge:Refresh("layout")
    assert(chat:GetBottom() == 17, "removing padding must release the temporary offset")
    span.paddedDualDisplay = true
    bridge:Refresh("layout")
    chat:ClearAllPoints()
    chat:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 1550, 1800)
    bridge:Refresh("tick")
    span.paddedDualDisplay = false
    bridge:Refresh("layout")
    assert(chat:GetLeft() == 1550 and chat:GetBottom() == 1800, "respect the player's new visible anchor")
    C_AddOns = previousMetadata

    -- Chattynator 250's saved workspace point at the right edge of the left
    -- display, restored into a maximized 2560 x 1369 client (physical px).
    local oldMap, oldDPP, oldAddons = Minimap, DefaultUIPlusPlus, C_AddOns
    local oldPlayer, oldBags = DefaultUIPlusPlusUnitPlayer, DefaultUIPlusPlusBarBagsButton1
    local single = {screenWidth=2560, screenHeight=1369, isSpanned=false}
    local oldWidth, oldHeight = UIParent.GetWidth, UIParent.GetHeight
    local view = single
    UIParent.GetWidth = function() return view.screenWidth end
    UIParent.GetHeight = function() return view.screenHeight end
    local version, available, writes, reject = "250", true, 0
    fixture.db = {enabled=true}
    fixture.API.GetViewportMetrics = function() return single end
    fixture.API.GetBridgeNamespace("DefaultUIPlusPlus").Transfer = {IsAvailable=function() return available end}
    local dppVersion = "v0.8.5"
    C_AddOns = {GetAddOnMetadata=function(folder) return folder == "Chattynator" and version or dppVersion end}
    DefaultUIPlusPlus = {}
    local function hud(name, x, y, width, height)
        local f = makeMockFrame(name, width, height)
        f.IsForbidden = function() return false end
        f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y)
        return f
    end
    Minimap = hud("Minimap", 2346, 1166, 176, 176)
    local bags = hud("ProviderBags", 2286, 48, 269, 44)
    DefaultUIPlusPlusBarBagsButton1 = {IsForbidden=function() return false end, GetParent=function() return bags end}
    DefaultUIPlusPlusUnitPlayer = hud("DefaultUIPlusPlusUnitPlayer", 680, 285, 232, 80)
    chat.ScrollingMessages, chat.ButtonsBar, chat.TabsBar = {}, {}, {}
    chat:SetSize(496, 1306)
    chat.GetBottom = function(self) return single.screenHeight + self.points[1][5] - self.height end
    chat.insets = {0, 0, 5, -7}
    chat.GetClampRectInsets = function(self) return unpack(self.insets) end
    chat.IsClampedToScreen = function(self) return self.clamped end
    -- In Forever, updating the stored insets can leave the rendered rect
    -- unchanged until a native clamp or display update.
    chat.SetClampedToScreen = function(self, clamped)
        self.clamped = clamped
        self.renderedInset = clamped and self.insets[2] or 0
    end
    chat.SetClampRectInsets = function(self, ...)
        if not reject then
            writes = writes + 1
            self.insets = {...}
        end
    end
    chat.StartSizing = function() end
    chat.SetPoint = function() error("Chattynator saves temporary points on resize") end
    chat.GetLeft = function(self)
        return math.min(self.points[1][4], view.screenWidth - self.width - (self.renderedInset or 0))
    end
    chat.points = {{"TOPLEFT", UIParent, "TOPLEFT", 1881, -34}}
    local wide = span
    span = nil
    bridge:Refresh("layout")
    assert(writes == 0, "ordinary single screens must keep the provider anchor")
    single.topologyStatus = "MISMATCH"
    bags:Hide()
    bridge:Refresh("layout")
    assert(writes == 0, "a minimap intersection alone is insufficient")
    bags:Show()
    DefaultUIPlusPlusUnitPlayer.points[1][4] = 380
    bridge:Refresh("tick")
    assert(writes == 0, "do not cover a left-side unit frame")
    DefaultUIPlusPlusUnitPlayer.points[1][4] = 680
    version = "252"
    bridge:Refresh("tick")
    version, available = "250", false
    bridge:Refresh("tick")
    available, chat.clamped = true, false
    bridge:Refresh("tick")
    chat.clamped, chat.insets[2] = true, 20
    bridge:Refresh("tick")
    chat.insets[2], reject = 0, true
    bridge:Refresh("tick")
    assert(writes == 0, "unsupported owners and rejected points must yield")
    reject = false
    dppVersion = "v0.8.6"
    bridge:Refresh("tick")
    assert(writes == 0, "unknown DPP builds must yield")
    dppVersion = "v0.8.7"
    bridge:Refresh("tick")
    bridge:Refresh("tick")
    assert(writes == 1 and chat:GetLeft() == 12 and chat:GetTop() == 1335 and chat.height == 1306,
        "the full-height chat keeps its size and vertical anchor after a confirmed collision")
    local saved = {chat:GetPoint(1)} -- Chattynator 250 SavePosition on a client resize
    assert(saved[4] == 1881 and saved[5] == -34, "the workspace point must remain readable during a correction")
    span = wide
    bridge:Refresh("layout")
    assert(writes == 2 and chat:GetLeft() == 1881 and chat.insets[2] == 0 and chat.insets[3] == 5
        and chat.insets[4] == -7, "restore the exact native clamp when spanning again")
    chat.points = {saved}
    span, single.topologyStatus = nil, "RESTORED"
    bridge:Refresh("layout")
    assert(writes == 3 and chat:GetLeft() == 12)
    chat:StartMoving()
    assert(writes == 4 and chat.insets[2] == 0, "a manual drag must be free of the temporary clamp")
    chat.points[1][4] = 1895
    bridge:Refresh("tick")
    bridge:Refresh("layout")
    span = wide
    bridge:Refresh("layout")
    assert(writes == 4 and chat:GetLeft() == 1895, "a custom anchor wins even if it still overlaps")
    span = nil
    bridge:Refresh("layout")
    assert(writes == 5)
    chat.insets[2] = 30
    bridge:Refresh("tick")
    span = wide
    bridge:Refresh("layout")
    assert(writes == 5 and chat.insets[2] == 30, "another owner's insets survive release")
    local priorEUI, priorDPP=EllesmereUI,DefaultUIPlusPlus
    EllesmereUI,DefaultUIPlusPlus={},nil
    local suite=fixture.API.GetBridgeNamespace("EllesmereUI")
    suite.RestoredChatObstacles=function() return Minimap,bags,DefaultUIPlusPlusUnitPlayer end
    chat.insets[2],chat.renderedInset=0,0
    span=nil
    bridge:Refresh("layout")
    assert(chat:GetLeft()==12,"restored chat covered Classic HUD")
    span=wide
    bridge:Refresh("layout")
    assert(chat.insets[2]==0 and chat:GetLeft()==1895,"restored chat did not release")
    EllesmereUI,DefaultUIPlusPlus=priorEUI,priorDPP

    -- Raw values from the 2560 x 1369 -> 5120 x 1440 transition. Only a
    -- ticker follows the layout dispatch inside the geometry transition.
    span, chat.insets, chat.renderedInset = nil, {0, 0, 0, 0}, 0
    local scale = 1369 / 1200
    single.screenWidth, single.screenHeight = 2560 / scale, 1200
    for _, f in ipairs({bags, Minimap, DefaultUIPlusPlusUnitPlayer}) do f.effectiveScale = 1 / scale end
    chat:SetSize(495.53047 / scale, 1306 / scale)
    chat.points = {{"TOPLEFT", UIParent, "TOPLEFT", 1649.231079101563, -20.51259994506836}}
    bridge:Refresh("layout")
    assert(math.abs(chat.insets[2] - 1797.615234375) < .01 and math.abs(chat:GetLeft() - 12) < .01)
    chat.insets[2] = 1797.615234375
    bridge:Refresh("tick")
    view = {screenWidth=5120/1.21875, screenHeight=1440/1.21875, isSpanned=true}
    fixture._displayGeometryTransitionActive = true
    chat.insets[2], chat.renderedInset = 3130.997802734375, 3130.997802734375
    chat.points[1][4] = 1649.23095703125
    bridge:Refresh("layout")
    fixture._displayGeometryTransitionActive = false
    bridge:Refresh("tick") -- stale restored metrics must not keep the old clamp
    assert(chat.insets[2] == 0 and math.abs(chat:GetLeft() * 1.21875 - 2010) < .01
        and select(4, chat:GetPoint(1)) == 1649.23095703125, "drop rescaled insets without touching Chattynator's saved anchor")
    span = wide
    bridge:Refresh("layout")
    view, span = single, nil
    bridge:Refresh("tick")
    assert(math.abs(chat:GetLeft() - 12) < .01, "ticker sees a new single-screen window")
    chat:SetClampRectInsets(0, 3130.997802734375, 0, 0)
    view, span = wide, wide
    bridge:Refresh("tick")
    assert(chat.insets[2] == 3130.997802734375, "an explicit foreign inset change supersedes the resize correction")
    -- Live 250 primary window at 70%. OnSizeChanged persists the raw point
    -- and size, so both must stay untouched even during a temporary fit.
    local savedPoint={"TOPLEFT",UIParent,"TOPLEFT",1649.23,-20.5126}
    local function landscape(k)
        return {isSpanned=true,screenWidth=5120/k,screenHeight=1440/k,
            gameLeft=2560/k,gameRight=5120/k,gameBottom=0,gameTop=1440/k,
            workspaceLeft=0,workspaceRight=2560/k,workspaceBottom=0,workspaceTop=1440/k}
    end
    -- Same native center anchor across a standard -> aimed -> standard
    -- change. A point write would be persisted on the next provider resize.
    do
        local oldLeft,oldBottom=chat.GetLeft,chat.GetBottom
        local center={"BOTTOM",UIParent,"BOTTOM",-355,22}
        chat.points,chat.insets,chat.scale,chat.effectiveScale={center},{0,0,0,0},1,1
        chat:SetSize(656,659)
        chat.GetBottom=function() return 22 end
        chat.GetLeft=function(self)
            local x=view.screenWidth/2+center[4]-self.width/2
            return math.max(-self.insets[1],math.min(x,view.screenWidth-self.width-(self.renderedInset or 0)))
        end
        view=landscape(1);span=view
        bridge:Refresh("layout")
        assert(chat:GetLeft()==1877)
        view.screenWidth,view.paddedDualDisplay=7680,true
        bridge:Refresh("layout")
        assert(chat:GetLeft()==3157, "unrelated padding moved chat")
        view.controllerAimActive=true
        bridge:Refresh("layout")
        assert(chat:GetLeft()==1877 and chat.points[1]==center, "aim moved chat to Mainhand")
        local count=writes
        bridge:Refresh("tick")
        assert(writes==count)
        view.controllerAimActive=false
        bridge:Refresh("layout")
        assert(chat:GetLeft()==3157 and chat.insets[2]==0, "turning aim off left a clamp at the same resolution")
        version,view.controllerAimActive="251",true
        bridge:Refresh("layout")
        assert(chat:GetLeft()==1877)
        view=landscape(1);span=view
        bridge:Refresh("layout")
        assert(chat:GetLeft()==1877 and chat.insets[2]==0, "standard retained aim inset")
        view.screenWidth,view.paddedDualDisplay,view.controllerAimActive=7680,true,true
        view.gameLeft,view.gameRight,view.workspaceLeft,view.workspaceRight=2560,5120,5120,7680
        center[4]=355
        bridge:Refresh("layout")
        assert(chat:GetLeft()==5147 and chat.insets[1]<0,"mirrored workspace")
        view=landscape(1);span=view
        bridge:Refresh("layout")
        assert(chat.insets[1]==0)
        view.screenWidth,view.paddedDualDisplay,view.controllerAimActive=7680,true,true
        center[4]=520
        bridge:Refresh("layout")
        assert(chat.insets[2]==0,"a chat saved on Mainhand moved to the workspace")
        center[4]=-355
        bridge:Refresh("layout")
        assert(chat.insets[2]>0)
        local savedSetter=fixture.API.SetBridgeCharacterSetting
        fixture.API.SetBridgeCharacterSetting=function() error("keyboard drag changed Gamepad consent") end
        chat:StartMoving()
        fixture.API.SetBridgeCharacterSetting=savedSetter
        bridge:Refresh("tick")
        assert(chat.insets[2]==0, "manual drag must release the keyboard clamp")
        span=nil
        bridge:Refresh("layout")
        version="250"
        chat.GetLeft,chat.GetBottom=oldLeft,oldBottom
    end
    local k=1.3125
    view=landscape(k)
    span=view
    chat.scale, chat.effectiveScale, chat.points, chat.insets = 1,1,{savedPoint},{0,0,0,0}
    chat:SetSize(434.25,1150)
    chat.SetSize=function() error("temporary chat fit changed provider size") end
    chat.GetEffectiveScale=function(self) return self.scale end
    local changes=0
    chat.SetScale=function(self,s) self.scale=s;changes=changes+1 end
    version="252";bridge:Refresh("layout");assert(changes==0)
    version="251"
    fixture._displayGeometryTransitionActive=true
    bridge:Refresh("layout")
    assert(changes==0, "no chat writes during a display transition")
    fixture._displayGeometryTransitionActive=false
    bridge:DisplaySettled() -- before the next half-second bridge tick
    assert(chat.scale>.9 and (chat.width+savedPoint[4])*chat.scale*k < 2560
        and (chat.height-savedPoint[5])*chat.scale*k < 1440, "70% chat crossed the seam or bottom edge")
    bridge:Refresh("tick");bridge:Refresh("layout")
    assert(changes==1 and chat.points[1]==savedPoint and chat.height==1150, "stable provider anchor")
    view=landscape(1.2);span=view;bridge:Refresh("tick")
    assert(chat.scale==1 and changes==2, "64% must release the temporary scale")
    view={isSpanned=true,screenWidth=4000/k,screenHeight=2560/k,
        gameLeft=0,gameRight=2560/k,gameBottom=0,gameTop=1440/k,
        workspaceLeft=2560/k,workspaceRight=4000/k,workspaceBottom=0,workspaceTop=2560/k}
    span=view;bridge:Refresh("layout")
    assert(-chat.insets[1]*k>=2560 and chat.scale==1, "chat title in dead area above Mainhand")
    local portrait=view
    chat.insets[1]=-2243.3 -- native rescale on Restore Window, no Lua setter
    view,span=single,nil
    DefaultUIPlusPlus=nil
    bridge:Refresh("layout")
    assert(chat.insets[1]==0 and chat.points[1]==savedPoint,"portrait inset pinned chat to the restored right edge")
    view,span=portrait,portrait
    bridge:Refresh("layout")
    chat:SetClampRectInsets(-2243.3,0,0,0)
    view,span=single,nil
    bridge:Refresh("layout")
    assert(chat.insets[1]==-2243.3,"removed an explicit provider write")
    chat:SetClampRectInsets(0,0,0,0)
    view,span=portrait,portrait
    bridge:Refresh("layout")
    view=landscape(k);span=view;bridge:Refresh("layout")
    assert(chat.scale<1 and chat.insets[1]==0, "portrait clamp survived the return to landscape")
    chat.scale=.82;bridge:Refresh("tick")
    assert(chat.scale==.82, "foreign scale overwritten")
    span=nil;bridge:Refresh("layout")
    chat.scale=1;span=view;bridge:Refresh("layout")
    assert(chat.scale<1)
    chat:StartSizing()
    bridge:Refresh("layout")
    assert(chat.scale==1 and chat.points[1]==savedPoint, "manual resize trapped by correction")
    view,span=wide,wide
    UIParent.GetWidth, UIParent.GetHeight = oldWidth, oldHeight
    Minimap, DefaultUIPlusPlus, C_AddOns = oldMap, oldDPP, oldAddons
    DefaultUIPlusPlusUnitPlayer, DefaultUIPlusPlusBarBagsButton1 = oldPlayer, oldBags
    Chattynator = nil

    local namespace, observe = {}
    fixture.API.GetBridgeNamespace = function() return namespace end
    assert(loadfile("Bridges/Baganator/Data.lua"))("Offhand", fixture)
    assert(loadfile("Bridges/Baganator/Bags.lua"))("Offhand", fixture)
    local function backpack(view)
        local bag = makeMockFrame("Baganator_" .. view .. "ViewBackpackViewFrameblizzard", 435, 478)
        bag.GetParent = function() return UIParent end
        bag.IsForbidden = function() return false end
        bag.IsProtected = function() return false end
        bag:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 1600, 18)
        return bag
    end
    local bag, category = backpack("Single"), backpack("Category")
    Baganator = {API = {Skins = {
        GetAllFrames = function() return {{regionType = "ButtonFrame", region = bag}} end,
        RegisterListener = function(callback) observe = callback end,
    }}}
    span.paddedDualDisplay = true
    bridge:Refresh("layout")
    assert(bag:GetBottom() == 1683, "show the open backpack on the visible span")
    category:Hide()
    observe({regionType = "ButtonFrame", region = category})
    bridge:Refresh("tick")
    assert(category:GetBottom() == 18, "an inactive view keeps its anchor")
    category:Show()
    bridge:Refresh("tick")
    assert(category:GetBottom() == 1683, "recover a newly opened view")
    category:ClearAllPoints()
    category:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 16, 1900)
    span.paddedDualDisplay = false
    bridge:Refresh("layout")
    assert(bag:GetBottom() == 18 and category:GetBottom() == 1900, "release only owned anchors")
    Baganator = nil
    print("PASS: padded controller span recovers Baganator backpacks")
    print("PASS: padded controller span preserves Chattynator primary window ownership and margins")
end
