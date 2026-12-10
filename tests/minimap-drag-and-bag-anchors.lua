-- tests/minimap-drag-and-bag-anchors.lua
-- Validates:
-- 1. MinimapCluster dragging does not snap back to TOPRIGHT mid-drag or after drag stop.
-- 2. MinimapCluster SetPoint calls do NOT queue or trigger HUD layout resets.
-- 3. MinimapBorderTop, MinimapZoneTextButton, and MinimapCluster are all hooked for dragging.
-- 4. UpdateContainerFrameAnchors is overridden and avoids anchor family connection crashes.
-- 5. Bag expansion (ContainerFrame2..5) anchors each frame cleanly without cyclic references.

local addon = {
    modules = {},
    db = {
        enabled = true,
        deckWidthRatio = 0.36,
        primaryPosition = "RIGHT",
        layoutPreset = "PORTRAIT_LEFT_LANDSCAPE_RIGHT",
        aspectRatioMode = "16_9",
        gameBottomPixels = 0,
        hudScale = 1.0,
        savedWorkspacePositions = {},
        savedMainPositions = {},
    }
}
_G.Offhand = addon

local metrics = {
    gameLeft = 1440, gameRight = 4000, gameBottom = 6, gameTop = 1446,
    gameWidth = 2560, gameHeight = 1440, deckWidth = 1440, hudScale = 1,
    screenWidth = 4000, screenHeight = 2560, isSpanned = true,
}
addon.Viewport = { GetMetrics = function() return metrics end }
addon.Print = function() end
addon.RunOrQueueCombat = function(self, fn) fn() end
InCombatLockdown = function() return false end

UIParent = {
    GetWidth = function() return 4000 end,
    GetHeight = function() return 2560 end,
    GetEffectiveScale = function() return 1.0 end,
    GetScale = function() return 1.0 end,
}

local timers = {}
C_Timer = {
    After = function(_, fn) table.insert(timers, fn) end,
}
local function flushTimers()
    local t = timers
    timers = {}
    for _, fn in ipairs(t) do fn() end
end

hooksecurefunc = function(t, name, fn)
    if type(t) == "string" then return end
    local orig = t[name]
    t[name] = function(...)
        local r = orig and orig(...)
        fn(...)
        return r
    end
end

local function makeMockFrame(name, w, h)
    local f = {
        name = name, w = w or 192, h = h or 192,
        shown = false, alpha = 1, points = {}, scripts = {}, scale = 1,
        userPlaced = false,
    }
    function f:SetSize(w,h) self.w=w; self.h=h end
    function f:GetTop() return self:GetBottom()+self.h end
    function f:GetName() return self.name end
    function f:GetWidth() return self.w end
    function f:GetHeight() return self.h end
    function f:SetHeight(h) self.h = h end
    function f:SetWidth(w) self.w = w end
    function f:GetEffectiveScale() return self.scale end
    function f:GetScale() return self.scale end
    function f:SetScale(s) self.scale = s end
    function f:ClearAllPoints() self.points = {} end
    function f:SetScrollChild(c) self.scrollChild = c end
    function f:SetVerticalScroll(v) self.verticalScroll = v end
    function f:SetPoint(pt, relTo, relPt, x, y)
        table.insert(self.points, { point = pt, relTo = relTo, relPt = relPt, x = x or 0, y = y or 0 })
    end
    function f:GetNumPoints() return #self.points end
    function f:GetPoint(i)
        local p = self.points[i or 1]
        if p then return p.point, p.relTo, p.relPt, p.x, p.y end
    end
    function f:GetLeft()
        local p = self.points[#self.points]
        return p and p.x or 0
    end
    function f:GetBottom()
        local p = self.points[#self.points]
        return p and p.y or 0
    end
    function f:IsShown() return self.shown end
    function f:Show()
        self.shown = true
        if self.scripts["OnShow"] then self.scripts["OnShow"](self) end
    end
    function f:Hide()
        self.shown = false
        if self.scripts["OnHide"] then self.scripts["OnHide"](self) end
    end
    function f:SetAlpha(a) self.alpha = a end
    function f:GetAlpha() return self.alpha end
    function f:HookScript(scriptName, fn)
        local orig = self.scripts[scriptName]
        self.scripts[scriptName] = function(...)
            if orig then orig(...) end
            fn(...)
        end
    end
    function f:SetScript(scriptName, fn) self.scripts[scriptName] = fn end
    function f:SetMovable() end
    function f:SetClampedToScreen() end
    function f:RegisterForDrag() end
    function f:EnableMouse() end
    function f:StartMoving() end
    function f:StopMovingOrSizing() end
    function f:SetUserPlaced(val) self.userPlaced = val end
    function f:IsUserPlaced() return self.userPlaced end
    return f
end

CreateFrame = function(frameType, name, parent, template)
    local f = makeMockFrame(name or ("mock_" .. tostring({})), 192, 192)
    f.template = template
    f.parent = parent
    return f
end

MinimapCluster = makeMockFrame("MinimapCluster", 192, 192)
MinimapZoneTextButton = makeMockFrame("MinimapZoneTextButton", 140, 24)
MinimapBorderTop = makeMockFrame("MinimapBorderTop", 192, 32)
_G["MinimapCluster"] = MinimapCluster
_G["MinimapZoneTextButton"] = MinimapZoneTextButton
_G["MinimapBorderTop"] = MinimapBorderTop

_G.NUM_CONTAINER_FRAMES = 5
for i = 1, 5 do
    _G["ContainerFrame" .. i] = makeMockFrame("ContainerFrame" .. i, 192, 250)
end
ContainerFrame1.TitleContainer = makeMockFrame("ContainerFrame1TitleContainer", 192, 32)
ContainerFrame1.IsProtected = function() return true end
ContainerFrameCombinedBags = makeMockFrame("ContainerFrameCombinedBags", 320, 220)
_G["ContainerFrameCombinedBags"] = ContainerFrameCombinedBags

ChatFrame1 = makeMockFrame("ChatFrame1", 560, 340)
ChatFrame1:Show()
_G.ChatFrame1 = ChatFrame1
addon.db.savedWorkspacePositions.ChatFrame1 = {
    x = 180, y = 720,
    canvasWidth = metrics.workspaceWidth or 1440,
    canvasHeight = metrics.screenHeight,
    canvasLeft = 0, canvasBottom = 0,
}

local origBlizzardCalled = false
_G.UpdateContainerFrameAnchors = function()
    origBlizzardCalled = true
end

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
assert(loadfile("Core/CanvasPanelLifecycle.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasPanelPlacement.lua"))("Offhand", addon)
assert(loadfile("Core/Canvas.lua"))("Offhand", addon)
assert(loadfile("Core/HUDCompatibility.lua"))("Offhand", addon)
dofile("tests/support/core-bridges.lua").Load(addon, { "Bridges/Bagnon/Bridge.lua" })
assert(loadfile("Core/HUDTransientPolicy.lua"))("Offhand", addon)
assert(loadfile("Core/HUDRecovery.lua"))("Offhand", addon)
assert(loadfile("Core/HUDTransientFrames.lua"))("Offhand", addon)
assert(loadfile("Core/SeamRedirect.lua"))("Offhand", addon)

addon.Canvas:EnableFreeDragging()
addon.SeamRedirect:HookFrames()

assert(_G.UpdateContainerFrameAnchors ~= nil, "UpdateContainerFrameAnchors must be defined")
assert(addon.HUD.bagHooksInstalled == true, "Bag hooks must be marked installed")

-- Blizzard applies a late primary-chat anchor during cold startup. A saved
-- Offhand placement must win on the next frame rather than silently returning
-- to Mainhand until another layout pass occurs.
ChatFrame1.points = {}
ChatFrame1:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
flushTimers()
local repairedChatPoint = ChatFrame1.points[#ChatFrame1.points]
assert(repairedChatPoint and repairedChatPoint.point == "TOPLEFT"
    and repairedChatPoint.x == 180 and repairedChatPoint.y == 720,
    "late Blizzard chat anchors must be repaired to the saved workspace position")

ChatFrame1.isStaticDocked = true
ChatFrame1.OnEditModeEnter = function() end
ChatFrame1.OnEditModeExit = function() end
ChatFrame1.isInEditMode = true
ChatFrame1.points = {}
ChatFrame1:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
flushTimers()
assert(ChatFrame1.points[#ChatFrame1.points].point == "CENTER",
    "Retail chat repair must yield while Blizzard Edit Mode is active")
ChatFrame1.isInEditMode = false
ChatFrame1:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
flushTimers()
repairedChatPoint = ChatFrame1.points[#ChatFrame1.points]
assert(repairedChatPoint and repairedChatPoint.point == "TOPLEFT"
    and repairedChatPoint.x == 180 and repairedChatPoint.y == 720,
    "Retail saved workspace chat must be repaired after Edit Mode releases it")

assert(MinimapZoneTextButton._OffhandHooked == true, "MinimapZoneTextButton must be hooked")
assert(MinimapBorderTop._OffhandHooked == true, "MinimapBorderTop must be hooked")
assert(MinimapCluster._OffhandHooked == true, "MinimapCluster itself must be hooked")

addon.HUD:AlignHUDFrames()
local pt = MinimapCluster.points[#MinimapCluster.points]
assert(pt.point == "TOPRIGHT", "Initial MinimapCluster point must be TOPRIGHT")
assert(pt.x == metrics.gameRight, "Initial MinimapCluster x must be gameRight")

MinimapZoneTextButton.scripts["OnDragStart"](MinimapZoneTextButton)
assert(MinimapCluster._OffhandDragging == true, "MinimapCluster._OffhandDragging must be true during drag")

local pointCountBefore = #MinimapCluster.points
addon.HUD:AlignHUDFrames()
assert(#MinimapCluster.points == pointCountBefore, "AlignHUDFrames must NOT touch MinimapCluster while actively dragging")

MinimapCluster.points = { { point = "BOTTOMLEFT", relTo = UIParent, relPt = "BOTTOMLEFT", x = 200, y = 800 } }
MinimapZoneTextButton.scripts["OnDragStop"](MinimapZoneTextButton)

assert(MinimapCluster._OffhandDragging == false, "MinimapCluster._OffhandDragging must be reset after drag stop")
assert(addon.db.savedWorkspacePositions["MinimapCluster"] ~= nil, "MinimapCluster must be saved to workspace positions")
assert(addon.db.savedWorkspacePositions["MinimapCluster"].x >= 12, "MinimapCluster x must be clamped within deck")

flushTimers()
local postDragPt = MinimapCluster.points[#MinimapCluster.points]
assert(postDragPt.point == "TOPLEFT", "MinimapCluster on workspace must remain at BOTTOMLEFT point")
assert(postDragPt.x < metrics.deckWidth, "MinimapCluster must remain on workspace after timers fire")

local cf1 = _G["ContainerFrame1"]
assert(cf1._OffhandHandle == nil,
    "Protected individual bags must not receive an addon-owned drag overlay")
assert(cf1.TitleContainer._OffhandPersistenceHooked == true,
    "Protected individual bags must observe their native title drag")
cf1:Show()
cf1.points = { { point = "BOTTOMLEFT", relTo = UIParent, relPt = "BOTTOMLEFT", x = 100, y = 400 } }
cf1.TitleContainer.scripts["OnDragStart"]()
cf1.TitleContainer.scripts["OnDragStop"]()
assert(addon.db.savedWorkspacePositions["ContainerFrame1"] ~= nil, "ContainerFrame1 must be saved to workspace")

local combined = _G.ContainerFrameCombinedBags
assert(combined.TitleContainer == nil, "Combined bag title must begin unavailable to exercise delayed creation")
combined.TitleContainer = makeMockFrame("ContainerFrameCombinedBagsTitleContainer", 320, 32)
combined:Show()
assert(combined.TitleContainer._OffhandPersistenceHooked == true,
    "Delayed combined bag TitleContainer must be hooked when the parent first shows")
combined.TitleContainer.scripts["OnDragStart"](combined.TitleContainer)
assert(combined._OffhandDragging == true, "Combined bag must be marked as dragging from its native title")
combined.points = { { point = "BOTTOMLEFT", relTo = UIParent, relPt = "BOTTOMLEFT", x = 120, y = 500 } }
combined.TitleContainer.scripts["OnDragStop"](combined.TitleContainer)
assert(addon.db.savedWorkspacePositions["ContainerFrameCombinedBags"] ~= nil,
    "Combined bag native title drag must save the workspace position")
assert(addon.db.savedWorkspacePositions["ContainerFrame1"] == nil,
    "Combined bag workspace placement must retire the inactive individual backpack root")
assert(combined._OffhandDragging == false, "Combined bag drag state must clear after its native title drag")

-- Forever's native ContainerFrames are protected item-action ancestors. Even
-- title-only hooks can taint a later right-click UseContainerItem call, so the
-- whole native bag tree must remain untouched.
local foreverBag = makeMockFrame("ContainerFrame99", 192, 250)
foreverBag.TitleContainer = makeMockFrame("ContainerFrame99TitleContainer", 192, 32)
local rootMouseChanges, movableChanges, clampChanges, startMovingCalls = 0, 0, 0, 0
local titleMouseChanges, titleDragRegistrations = 0, 0
foreverBag.EnableMouse = function() rootMouseChanges = rootMouseChanges + 1 end
foreverBag.SetMovable = function() movableChanges = movableChanges + 1 end
foreverBag.SetClampedToScreen = function() clampChanges = clampChanges + 1 end
foreverBag.StartMoving = function() startMovingCalls = startMovingCalls + 1 end
foreverBag.TitleContainer.EnableMouse = function(_, enabled)
    if enabled then titleMouseChanges = titleMouseChanges + 1 end
end
foreverBag.TitleContainer.RegisterForDrag = function(_, button)
    if button == "LeftButton" then titleDragRegistrations = titleDragRegistrations + 1 end
end
addon.isForever = true
addon.Canvas:TryMakeFrameDraggable(foreverBag)
assert(foreverBag.TitleContainer._OffhandPersistenceHooked == nil,
    "Forever native bag titles must remain wholly Blizzard-owned")
assert(foreverBag._OffhandHandle == nil and foreverBag._OffhandMovable == nil,
    "Forever native bags must not receive Offhand's generic drag surface")
assert(rootMouseChanges == 0,
    "Forever native bag roots must never have mouse input enabled over the item grid")
assert(titleMouseChanges == 0 and titleDragRegistrations == 0
        and movableChanges == 0 and clampChanges == 0 and startMovingCalls == 0,
    "Forever native bags must receive no Offhand input or movement mutations")
addon.isForever = false

-- Switching Blizzard's presentation must transfer the one backpack-family
-- workspace position to the newly active root in either direction.
combined:Hide()
cf1:Show()
assert(addon.db.savedWorkspacePositions["ContainerFrame1"] ~= nil
    and addon.db.savedWorkspacePositions["ContainerFrameCombinedBags"] == nil,
    "switching to individual bags must transfer the combined workspace anchor")
cf1:Hide()
combined:Show()
assert(addon.db.savedWorkspacePositions["ContainerFrameCombinedBags"] ~= nil
    and addon.db.savedWorkspacePositions["ContainerFrame1"] == nil,
    "switching back to combined bags must transfer the individual workspace anchor")

-- Moving the combined presentation to Mainhand must clear stale workspace
-- ownership from both roots while preserving the explicit hardware-drop point.
addon.db.savedWorkspacePositions["ContainerFrame1"] = { x = 100, y = 400 }
combined:Show()
combined.TitleContainer.scripts["OnDragStart"](combined.TitleContainer)
combined.points = { { point = "BOTTOMLEFT", relTo = UIParent, relPt = "BOTTOMLEFT", x = 1800, y = 500 } }
combined.TitleContainer.scripts["OnDragStop"](combined.TitleContainer)
assert(addon.db.savedWorkspacePositions["ContainerFrame1"] == nil
    and addon.db.savedWorkspacePositions["ContainerFrameCombinedBags"] == nil,
    "moving either backpack presentation to Mainhand must clear both workspace roots")
local combinedMainhandPoint = combined.points[#combined.points]
assert(combinedMainhandPoint and combinedMainhandPoint.point == "TOPLEFT"
    and combinedMainhandPoint.x == 1800 and combinedMainhandPoint.y == 720
    and combined.userPlaced == true
    and addon.db.savedMainPositions.ContainerFrameCombinedBags
    and addon.db.savedMainPositions.ContainerFrameCombinedBags.x == 1800,
    "combined bags must retain an explicit Mainhand seam-side drop")

addon.db.savedWorkspacePositions["ContainerFrameCombinedBags"] = nil
combined.points = { { point = "BOTTOMLEFT", relTo = UIParent, relPt = "BOTTOMLEFT", x = 140, y = 520 } }
combined:Hide()
assert(addon.db.savedWorkspacePositions["ContainerFrameCombinedBags"] == nil and not combined:IsShown(),
    "Closing a combined bag must not run drag-stop persistence or resurrect it")

addon.isForever = true
local mirrored
addon.ForeverPersistence = {
    SaveWorkspacePosition = function(_, name, position, width, height)
        mirrored = { name = name, x = position.x, y = position.y, width = width, height = height }
    end,
    ClearPosition = function() mirrored = nil end,
}
combined:Show()
combined.points = { { point = "BOTTOMLEFT", relTo = UIParent, relPt = "BOTTOMLEFT", x = 260, y = 640 } }
combined:SetSize(410, 275)
assert(addon.Canvas:CaptureForeverFramePosition(combined) == true,
    "Forever read-only sampler must capture an Edit Mode bag move")
assert(mirrored and mirrored.name == "ContainerFrameCombinedBags" and mirrored.x == 260,
    "Forever Edit Mode capture must mirror the new combined bag position")
assert(mirrored.width == 410 and mirrored.height == 275,
    "Forever Edit Mode capture must mirror the resized combined bag dimensions")

local editModeChat = makeMockFrame("ChatFrame1", 560, 340)
editModeChat:Show()
editModeChat.points = { { point = "BOTTOMLEFT", relTo = UIParent, relPt = "BOTTOMLEFT", x = 180, y = 420 } }
assert(addon.Canvas:CaptureForeverFramePosition(editModeChat) == true,
    "Forever read-only sampler must capture an Edit Mode chat move")
assert(mirrored and mirrored.name == "ChatFrame1" and mirrored.x == 180,
    "Forever Edit Mode capture must mirror the new chat position")
assert(mirrored.width == 560 and mirrored.height == 340,
    "Forever Edit Mode capture must mirror the resized chat dimensions")

addon.isForever = false
combined:Hide()
cf1:Show()
cf1.TitleContainer.scripts["OnDragStart"]()
cf1.points = { { point = "BOTTOMLEFT", relTo = UIParent, relPt = "BOTTOMLEFT", x = 100, y = 400 } }
cf1.TitleContainer.scripts["OnDragStop"]()
for i = 2, 5 do
    _G["ContainerFrame" .. i]:Show()
end

origBlizzardCalled = false
_G.UpdateContainerFrameAnchors()
assert(origBlizzardCalled == false, "Blizzard's original UpdateContainerFrameAnchors must be intercepted by Offhand")

for i = 1, 5 do
    local frame = _G["ContainerFrame" .. i]
    local lastP = frame.points[#frame.points]
    assert(lastP ~= nil, "ContainerFrame" .. i .. " must have points")
    local expectedPoint = (i == 1) and "TOPLEFT" or "BOTTOMRIGHT"
    assert(lastP.point == expectedPoint, "ContainerFrame" .. i .. " must be anchored " .. expectedPoint)
    assert(lastP.relTo == UIParent, "ContainerFrame" .. i .. " must be anchored to UIParent (no relative chaining cycles)")
    assert(lastP.x < metrics.deckWidth, "ContainerFrame" .. i .. " must be on workspace")
    assert(frame:GetAlpha() == 1, "ContainerFrame" .. i .. " must have alpha 1")
end

_G.Bagnon = { version = "1.0" }
assert(addon.HasCustomBagAddon() == true, "HasCustomBagAddon must return true when Bagnon is present")
origBlizzardCalled = false
_G.UpdateContainerFrameAnchors()
assert(origBlizzardCalled == true, "UpdateContainerFrameAnchors must yield and invoke original function when custom bag addon is active")

MinimapCluster = makeMockFrame("MinimapCluster", 192, 192)
MinimapBorderTop = {}
MinimapZoneTextButton = makeMockFrame("MinimapZoneTextButton", 140, 24)
addon.Canvas:EnableFreeDragging()
assert(not MinimapBorderTop._OffhandHooked, "Wrath border artwork must be skipped")
assert(MinimapCluster._OffhandHooked and MinimapZoneTextButton.scripts.OnDragStart,
    "Wrath's interactive handles must still receive their drag hooks")

-- The CoA client writes BuffFrame's point on every no-enchant update.
-- Only the screen-relative root of its native chain may move with the world.
do
    addon.isLegacyWrath, addon.clientBuild = true, "12340"
    ConsolidatedBuffs = makeMockFrame("ConsolidatedBuffs")
    VanityBuffs = makeMockFrame("VanityBuffs")
    BuffFrame = makeMockFrame("BuffFrame")
    WorldFrame = makeMockFrame("WorldFrame")
    local writes = 0
    function ConsolidatedBuffs:SetPoint(point, relative, relativePoint, x, y)
        writes = writes + 1
        self.points = {{point=point, relTo=relative, relPt=relativePoint, x=x, y=y}}
    end
    ConsolidatedBuffs:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -180, -13)
    BuffFrame:SetPoint("TOPRIGHT", ConsolidatedBuffs, "TOPRIGHT", 0, 0)
    addon.HUD:PositionWrathBuffAnchor(false)
    assert(writes == 1)
    addon.HUD:PositionWrathBuffAnchor(true)
    addon.HUD:PositionWrathBuffAnchor(true)
    local _, relative, _, x, y = ConsolidatedBuffs:GetPoint()
    assert(writes == 2 and relative == WorldFrame and x == -180 and y == -13)
    addon.HUD:AlignHUDFrames()
    assert(select(2, BuffFrame:GetPoint()) == ConsolidatedBuffs)
    addon.HUD:PositionWrathBuffAnchor(false)
    assert(writes == 3 and select(2, ConsolidatedBuffs:GetPoint()) == UIParent)
    ConsolidatedBuffs:SetPoint("TOPRIGHT", MinimapCluster, "TOPRIGHT", 0, 0)
    addon.HUD:PositionWrathBuffAnchor(true)
    assert(writes == 4, "preserve an externally anchored aura group")
end

-- Original Wrath has no VanityBuffs. Its no-enchant render path places the
-- same BuffFrame on ConsolidatedBuffs, including on a restored window.
do
    local function auraFrame(name)
        local frame = makeMockFrame(name)
        frame.writes = 0
        local set = frame.SetPoint
        function frame:SetPoint(...)
            self.points = {} -- These single-anchor frames replace the same named point.
            self.writes = self.writes + 1
            set(self, ...)
        end
        return frame
    end
    VanityBuffs = nil
    ConsolidatedBuffs = auraFrame("ConsolidatedBuffs")
    BuffFrame = auraFrame("BuffFrame")
    TemporaryEnchantFrame = auraFrame("TemporaryEnchantFrame")
    ConsolidatedBuffs:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -180, -13)
    TemporaryEnchantFrame:SetPoint("TOPRIGHT", ConsolidatedBuffs, "TOPRIGHT", 0, 0)
    TemporaryEnchantFrame_Hide = function()
        BuffFrame:SetPoint("TOPRIGHT", ConsolidatedBuffs, "TOPRIGHT", 0, 0)
    end
    TemporaryEnchantFrame_Hide()
    local nativeSetPoint = BuffFrame.SetPoint
    addon.HUD:HookFrames()
    assert(BuffFrame.SetPoint == nativeSetPoint, "stock Wrath's native aura update must not install the HUD repair hook")
    for _, spanned in ipairs({false, true, true, false}) do
        addon.HUD:PositionWrathBuffAnchor(spanned)
        local _, parent, _, x, y = ConsolidatedBuffs:GetPoint(1)
        assert(parent == (spanned and WorldFrame or UIParent) and x == -180 and y == -13)
        for i = 1, 30 do
            local queued = #timers
            TemporaryEnchantFrame_Hide()
            assert(#timers == queued, "a native buff refresh must not queue a HUD layout")
        end
        local before = BuffFrame.writes
        addon.HUD:AlignHUDFrames(metrics)
        assert(BuffFrame.writes == before and select(2, BuffFrame:GetPoint(1)) == ConsolidatedBuffs,
            "Offhand must leave the native buff anchor intact")
    end
    assert(ConsolidatedBuffs.writes == 3, "only Span and Restore need to write the stock root")
    -- Showing consolidated auras moves the enchant row to its left. Buffs and
    -- debuffs then use different native anchors that follow the same root.
    TemporaryEnchantFrame:SetPoint("TOPRIGHT", ConsolidatedBuffs, "TOPLEFT", -6, 0)
    BuffButton1, DebuffButton1 = auraFrame("BuffButton1"), auraFrame("DebuffButton1")
    BuffButton1:SetPoint("TOPRIGHT", TemporaryEnchantFrame, "TOPLEFT", -5, 0)
    DebuffButton1:SetPoint("TOPRIGHT", ConsolidatedBuffs, "BOTTOMRIGHT", 0, -62)
    addon.HUD:PositionWrathBuffAnchor(true)
    addon.HUD:AlignHUDFrames(metrics)
    assert(TemporaryEnchantFrame.writes == 2 and BuffButton1.writes == 1 and DebuffButton1.writes == 1)
    addon.HUD:PositionWrathBuffAnchor(false)
    local owner = addon.Bridges.IsExternallyOwnedFrame
    addon.Bridges.IsExternallyOwnedFrame = function(_, frame) return frame == BuffFrame end
    local writes = ConsolidatedBuffs.writes
    addon.HUD:PositionWrathBuffAnchor(true)
    assert(ConsolidatedBuffs.writes == writes, "yield the native group to its HUD bridge")
    addon.Bridges.IsExternallyOwnedFrame = owner
    ConsolidatedBuffs:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -410, -90)
    addon.HUD:PositionWrathBuffAnchor(true)
    assert(ConsolidatedBuffs.writes == writes + 1, "keep custom stock aura offsets on their chosen monitor")
    function ConsolidatedBuffs:GetParent() return UIParent end
    ConsolidatedBuffs:SetPoint("TOPRIGHT", nil, "TOPRIGHT", -179.99999, -13)
    addon.HUD:PositionWrathBuffAnchor(true)
    assert(select(2, ConsolidatedBuffs:GetPoint(1)) == WorldFrame, "respect the native implicit parent and rounded offsets")
    ConsolidatedBuffs:SetPoint("TOPRIGHT", MinimapCluster, "TOPRIGHT", -180, -13)
    addon.HUD:PositionWrathBuffAnchor(false)
    assert(select(2, ConsolidatedBuffs:GetPoint(1)) == MinimapCluster, "restoring must preserve a new anchor owner")
    ConsolidatedBuffs:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -180, -13)
    addon.isLegacyWrath = false
    addon.HUD:PositionWrathBuffAnchor(true)
    assert(select(2, ConsolidatedBuffs:GetPoint(1)) == UIParent, "modern layouts must not take the Wrath path")
end

print("PASS: Minimap, native bags, CoA and stock Wrath buff anchors verified")

