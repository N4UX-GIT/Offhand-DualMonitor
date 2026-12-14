--[[
    Offhand: Multi-Monitor Setup Addon
    Bridges/DialogueUI/Bridge.lua: built-in bridge for Dialogue UI

    This is the former Core/DialogueUICompat.lua moved behind the bridge
    contract. It reads the game rectangle, the
    Mainhand frame and pixel-height ratio, and queues its tooltip for popup
    bounds through Offhand.API only.

    Unlike the default-anchor bridges it is not limited to the Forever client,
    and it registers before Dialogue UI exists: the core module always kept a
    loader waiting for the vendor's ADDON_LOADED, so a Dialogue UI that loads
    after Offhand is still attached. Until then it hooks nothing.
--]]

-- Dialogue UI positions its presentation frames against UIParent. On a
-- spanned window that is the complete monitor canvas, not the bounded game
-- viewport. Translate only Dialogue UI's own UIParent-relative anchors to the
-- addon-owned Mainhand region while leaving its sizing, animations, camera,
-- interaction scripts, and saved variables under Dialogue UI ownership.
-- Besides the quest, book and settings roots and the quest root's children,
-- that covers the LFG alert under the alert frame, the book's screen
-- vignette and the parentless copy-text clipboard. The parentless reward
-- tooltip and the quest-complete flyout are queued for popup bounds.
local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or API.BRIDGE_CONTRACT ~= 1 or type(API.RegisterBridge) ~= "function"
    or type(API.GetGameRect) ~= "function" or type(API.GetMainhandFrame) ~= "function"
    or type(API.GetMainhandPixelHeightRatio) ~= "function" or type(API.QueuePopupBounds) ~= "function"
    or type(API.GetBridgeNamespace) ~= "function" then return end

local Compat = {}

local observed = setmetatable({}, { __mode = "k" })
local observedTooltips = setmetatable({}, { __mode = "k" })
local itemTooltipProcessorRegistered = false
local rewriting = setmetatable({}, { __mode = "k" })
local abs = math.abs

local function ReadNumber(frame, method)
    if not frame or type(frame[method]) ~= "function" then return nil end
    local ok, value = pcall(frame[method], frame)
    if ok then return tonumber(value) end
end

local function FormatNumber(value)
    return value and string.format("%.2f", value) or "n/a"
end

local function Round(value)
    return math.floor(value + 0.5)
end

local frameSizeMultipliers = {
    [0] = 0.9,
    [1] = 1.0,
    [2] = 1.1,
    [3] = 1.25,
    [4] = 1.4,
}

local function GetDialogueFrameSizeMultiplier()
    local db = _G.DialogueUI_DB
    local index = db and tonumber(db.FrameSize) or nil
    if db and db.MobileDeviceMode then index = 4 end
    return frameSizeMultipliers[index]
end

local function Near(a, b)
    return a and b and abs(a - b) < 0.001
end

local function IsLoaded()
    if C_AddOns and C_AddOns.IsAddOnLoaded then
        local ok, loaded = pcall(C_AddOns.IsAddOnLoaded, "DialogueUI")
        if ok then return loaded == true end
    elseif IsAddOnLoaded then
        local ok, loaded = pcall(IsAddOnLoaded, "DialogueUI")
        if ok then return loaded == true end
    end
    return _G.DUIQuestFrame ~= nil
end

local function CanTouch(frame)
    if not frame or not frame.ClearAllPoints or not frame.SetPoint
        or not frame.GetNumPoints or not frame.GetPoint then return false end
    if frame.IsForbidden then
        local ok, forbidden = pcall(frame.IsForbidden, frame)
        if not ok or forbidden then return false end
    end
    if frame.IsProtected then
        local ok, protected = pcall(frame.IsProtected, frame)
        if not ok or protected then return false end
    end
    return true
end

function Compat:ShouldConstrain()
    local ok, rect = pcall(API.GetGameRect)
    return ok and type(rect) == "table" and rect.isSpanned == true
end

function Compat:GetScaleRatio()
    local ok, ratio = pcall(API.GetMainhandPixelHeightRatio)
    return ok and tonumber(ratio) or 1
end

-- Convert Mainhand dimensions from UIParent units to the quest frame's
-- current local units. Use the full panel height during the Unfold intro.
local function QuestRoom(frame, rect)
    local ui = ReadNumber(UIParent, "GetEffectiveScale")
    local scale = ReadNumber(frame, "GetEffectiveScale")
    local w, h = ReadNumber(frame, "GetWidth"), ReadNumber(frame, "GetHeight")
    if not ui or ui <= 0 or not scale or scale <= 0 or not w or not h or w <= 0 or h <= 0
        or not rect.width or not rect.height or rect.width <= 0 or rect.height <= 0 then return end
    return rect.width * ui / scale, rect.height * ui / scale, w, math.max(h, tonumber(frame.frameHeight) or 0)
end

function Compat:ApplyScale(frame, state, constrain, questRect)
    if not state.scaleOwner or not frame.GetScale or not frame.SetScale then return false end
    local ok, current = pcall(frame.GetScale, frame)
    if not ok or not current or current <= 0 then return false end

    if constrain then
        -- Keep the first native scale as the stable baseline. Dialogue UI can
        -- reassert SetScale while rebuilding its frame-size setting. Treating
        -- that transient value as a new baseline compounds our viewport ratio
        -- and leaves Large permanently looking like a smaller preset.
        local desired = (state.nativeScale or current) * self:GetScaleRatio()
        if questRect then
            local width, height, w, h = QuestRoom(frame, questRect)
            if width then desired = math.min(desired, current * width / w, current * height / h) end
        end
        if desired > 0 and not Near(current, desired) then
            rewriting[frame] = true
            local applied = pcall(frame.SetScale, frame, desired)
            rewriting[frame] = nil
            if not applied then return false end
        end
        state.appliedScale = desired
        return true
    end

    if state.appliedScale then
        if Near(current, state.appliedScale) and state.nativeScale
            and not Near(current, state.nativeScale) then
            rewriting[frame] = true
            pcall(frame.SetScale, frame, state.nativeScale)
            rewriting[frame] = nil
        end
        state.appliedScale = nil
    else
        state.nativeScale = current
    end
    return false
end

function Compat:NormalizeQuestFrameSize(frame)
    if not frame or frame ~= _G.DUIQuestFrame or not self:ShouldConstrain()
        or (InCombatLockdown and InCombatLockdown()) then return false end
    local state = observed[frame]
    local multiplier = GetDialogueFrameSizeMultiplier()
    local rawWidth = tonumber(frame.frameWidth)
    local rawHeight = tonumber(frame.frameHeight)
    if not state or not state.baseFrameHeight or not state.baseFrameRatio or not multiplier
        or not rawWidth or not rawHeight or rawWidth <= 0 or rawHeight <= 0
        or not frame.SetSize then return false end

    -- Capture the correct reload-time viewport once, before Offhand's bounded
    -- WorldFrame can affect Dialogue UI. Live preset changes can then be
    -- rebuilt from Dialogue UI's own selected multiplier without consulting
    -- the now-constrained WorldFrame a second time.
    local height = Round(state.baseFrameHeight * multiplier)
    local width = Round(height * state.baseFrameRatio)
    local correction = height / rawHeight
    if Near(rawWidth, width) and Near(rawHeight, height) then
        state.normalizedCorrection = 1
        return false
    end
    local deltaWidth = width - rawWidth

    state.writingQuestHeight = true
    pcall(frame.SetSize, frame, width, height)
    state.writingQuestHeight = nil
    frame.frameWidth = width
    frame.frameHeight = height
    if tonumber(frame.halfFrameWidth) then
        frame.halfFrameWidth = Round(frame.halfFrameWidth + 0.5 * deltaWidth)
    end
    if tonumber(frame.quarterFrameWidth) then
        frame.quarterFrameWidth = Round(frame.quarterFrameWidth + 0.25 * deltaWidth)
    end
    frame.contentWidth = width
    if frame.ContentFrame and frame.ContentFrame.SetWidth then
        pcall(frame.ContentFrame.SetWidth, frame.ContentFrame, width)
    end
    if frame.ScrollFrame then
        local scrollHeight = ReadNumber(frame.ScrollFrame, "GetHeight")
        if scrollHeight then
            frame.scrollFrameBaseHeight = scrollHeight
            frame.scrollViewHeight = scrollHeight
        end
    end
    state.normalizedCorrection = correction
    return true
end

function Compat:FinishQuestLayout(frame)
    if not frame or frame ~= _G.DUIQuestFrame or not self:ShouldConstrain()
        or (InCombatLockdown and InCombatLockdown()) then return false end
    local state = observed[frame]
    if not state then return false end

    -- The Unfold intro starts at half of Dialogue UI's declared frameHeight.
    -- A live Frame Size rebuild can retain that intermediate height even
    -- though UpdateFrameSize has already calculated the new preset. Complete
    -- the rebuild with Dialogue UI's own target value, without touching its
    -- width, content flow, animation choice, or saved setting.
    local before = ReadNumber(frame, "GetHeight")
    local target = tonumber(frame.frameHeight)
    if target and target > 0 and frame.GetHeight and frame.SetHeight then
        local current = ReadNumber(frame, "GetHeight")
        if current and not Near(current, target) then
            state.writingQuestHeight = true
            pcall(frame.SetHeight, frame, target)
            state.writingQuestHeight = nil
        end
    end
    state.lastFinish = {
        before = before,
        target = target,
        after = ReadNumber(frame, "GetHeight"),
        generation = self.questLayoutGeneration or 0,
    }
    self:RewriteAnchors(frame)
    return true
end

function Compat:RecordQuestGeometry(frame, kind, width, height)
    local state = observed[frame]
    if not state then return end
    state.geometryWrites = state.geometryWrites or {}
    local entry = string.format("%s:%sx%s%s", kind,
        FormatNumber(width), FormatNumber(height),
        state.writingQuestHeight and "*" or "")
    state.geometryWrites[#state.geometryWrites + 1] = entry
    while #state.geometryWrites > 8 do table.remove(state.geometryWrites, 1) end
end

function Compat:QueueQuestLayoutFinish(frame)
    self.questLayoutGeneration = (self.questLayoutGeneration or 0) + 1
    local generation = self.questLayoutGeneration
    local function finish()
        if generation ~= Compat.questLayoutGeneration then return end
        Compat:FinishQuestLayout(frame)
    end
    if C_Timer and C_Timer.After then
        -- The zero-delay pass follows Dialogue UI's deferred content reflow.
        -- The bounded second pass follows its 0.75 second Unfold animation.
        C_Timer.After(0, finish)
        C_Timer.After(0.8, finish)
    else
        finish()
    end
end

local function CapturePoints(frame)
    local points = {}
    local ok, count = pcall(frame.GetNumPoints, frame)
    if not ok then return points end
    for index = 1, count do
        local point = { pcall(frame.GetPoint, frame, index) }
        if not point[1] or not point[2] then return {} end
        points[#points + 1] = {
            point = point[2], relativeTo = point[3], relativePoint = point[4],
            x = point[5] or 0, y = point[6] or 0,
        }
    end
    return points
end

function Compat:RewriteAnchors(frame)
    if rewriting[frame] or not CanTouch(frame) or (InCombatLockdown and InCombatLockdown()) then return false end
    local state = observed[frame]
    if not state then return false end
    local mainhand = API.GetMainhandFrame()
    if not mainhand then return false end

    local rect = API.GetGameRect()
    local constrain = rect and rect.isSpanned
    local points = CapturePoints(frame)
    local center = frame == _G.DUIQuestFrame and #points == 1 and points[1]
    if center and (center.point ~= "CENTER" or center.relativePoint ~= "CENTER" or
        (center.relativeTo and center.relativeTo ~= UIParent and center.relativeTo ~= mainhand)) then
        center = nil
    end
    self:ApplyScale(frame, state, constrain, center and constrain and rect)
    local changed = false
    if center then
        local x, y = center.x, center.y
        local last = state.centerOffset
        if center.relativeTo == mainhand and last and Near(x, last.fitX) and Near(y, last.fitY) then
            x, y = last.x, last.y
        end
        local fitX, fitY = x, y
        if constrain then
            local width, height, w, h = QuestRoom(frame, rect)
            if width then
                local dx, dy = math.max(0, (width - w) / 2), math.max(0, (height - h) / 2)
                fitX, fitY = math.max(-dx, math.min(dx, x)), math.max(-dy, math.min(dy, y))
            end
        end
        changed = not Near(fitX, center.x) or not Near(fitY, center.y)
        center.x, center.y = fitX, fitY
        state.centerOffset = constrain and (fitX ~= x or fitY ~= y)
            and {x = x, y = y, fitX = fitX, fitY = fitY} or nil
    else
        state.centerOffset = nil
    end
    for _, point in ipairs(points) do
        local relativeTo = point.relativeTo
        if constrain and (relativeTo == nil or relativeTo == UIParent) then
            point.relativeTo = mainhand
            changed = true
        elseif not constrain and relativeTo == mainhand then
            point.relativeTo = UIParent
            changed = true
        end
    end
    if not changed then return false end

    rewriting[frame] = true
    -- A tooltip can carry a whole chain of relative anchors. Keep the
    -- full replay for those, and verify ordinary single and paired points.
    local ok, placed = API.CallBridgeFeature("DialogueUI", "rewrite", function()
        if #points <= 2 then
            local function tuple(p)
                if p then return {p.point, p.relativeTo, p.relativePoint, p.x, p.y} end
            end
            return API.PlaceBridgeWindow("DialogueUI", "rewrite", frame, tuple(points[1]), tuple(points[2]))
        end
        frame:ClearAllPoints()
        for _, point in ipairs(points) do
            frame:SetPoint(point.point, point.relativeTo, point.relativePoint, point.x, point.y)
        end
        return true
    end)
    rewriting[frame] = nil
    return ok and placed
end

function Compat:Observe(frame, scaleOwner)
    if not frame or not CanTouch(frame) then return false end
    local state = observed[frame]
    if state then
        if scaleOwner then state.scaleOwner = true end
        self:RewriteAnchors(frame)
        return true
    end
    state = { scaleOwner = scaleOwner == true }
    if scaleOwner and frame.GetScale then
        local ok, scale = pcall(frame.GetScale, frame)
        if ok and scale and scale > 0 then state.nativeScale = scale end
    end
    if frame == _G.DUIQuestFrame then
        local multiplier = GetDialogueFrameSizeMultiplier()
        local frameWidth = tonumber(frame.frameWidth)
        local frameHeight = tonumber(frame.frameHeight)
        if multiplier and frameWidth and frameHeight and frameHeight > 0 then
            state.baseFrameHeight = frameHeight / multiplier
            state.baseFrameRatio = frameWidth / frameHeight
        end
    end
    observed[frame] = state
    if frame == _G.DUIQuestFrame and frame.HookScript then
        frame:HookScript("OnShow", function(self) Compat:RewriteAnchors(self) end)
    end
    if hooksecurefunc then
        hooksecurefunc(frame, "SetPoint", function()
            Compat:RewriteAnchors(frame)
        end)
        if scaleOwner and frame.SetScale then
            hooksecurefunc(frame, "SetScale", function()
                Compat:RewriteAnchors(frame)
            end)
        end
        if frame == _G.DUIQuestFrame and type(frame.UpdateFrameSize) == "function" then
            if frame.SetHeight then
                hooksecurefunc(frame, "SetHeight", function(self, height)
                    Compat:RecordQuestGeometry(self, "H", ReadNumber(self, "GetWidth"), tonumber(height))
                end)
            end
            if frame.SetSize then
                hooksecurefunc(frame, "SetSize", function(self, width, height)
                    Compat:RecordQuestGeometry(self, "S", tonumber(width), tonumber(height))
                end)
            end
            hooksecurefunc(frame, "UpdateFrameSize", function(self)
                Compat:NormalizeQuestFrameSize(self)
                Compat:FinishQuestLayout(self)
                Compat:QueueQuestLayoutFinish(self)
            end)
        end
    end
    self:RewriteAnchors(frame)
    return true
end

local function IsDialogueTooltip(frame)
    return frame and type(frame.ProcessInfo) == "function"
        and type(frame.ProcessItemExternal) == "function"
        and type(frame.ToggleAlternateInfo) == "function"
        and type(frame.ReprocessInfo) == "function"
end

local function GetVisiblePreview(frame)
    local preview = frame.usePreviewModel and frame.PreviewModel
    if not preview then return end
    local model = preview.Model1
    if model and model.IsVisible and model:IsVisible() then return model end
    local scene = preview.ModelScene
    if scene and scene.IsVisible and scene:IsVisible() then return scene end
end

local function RestoreTooltipScale(frame, state)
    local owned = state.applied and CanTouch(frame) and Near(frame:GetScale(), state.applied)
    if owned then
        frame:SetScale(state.native)
    end
    state.native, state.applied = nil, nil
    return owned
end

local function FitRewardTooltip(frame, limit)
    local state = observedTooltips[frame]
    if not state or not CanTouch(frame) or not frame.SetScale then return false end
    local quest = _G.DUIQuestFrame
    if not quest or not quest:IsVisible() then return RestoreTooltipScale(frame, state) end
    local current = frame:GetScale()
    if not Near(current, state.applied) then state.native, state.applied = current, nil end
    local desired = math.min(state.native * Compat:GetScaleRatio(), limit)
    if desired <= 0 or Near(current, desired) then return false end
    frame:SetScale(desired)
    state.applied = desired
    return true
end

function Compat:QueueTooltip(frame)
    if API.IsPopupRedirectEnabled and not API.IsPopupRedirectEnabled() then
        if not (InCombatLockdown and InCombatLockdown()) then
            RestoreTooltipScale(frame, observedTooltips[frame])
        end
    else
        API.QueuePopupBounds(frame, GetVisiblePreview, FitRewardTooltip)
    end
end

function Compat:ObserveTooltip(frame)
    if not IsDialogueTooltip(frame) or observedTooltips[frame] or not CanTouch(frame) then return false end
    local state = {}
    observedTooltips[frame] = state

    -- Dialogue UI's custom reward tooltip is an anonymous top-level Frame, so
    -- Offhand's normal named GameTooltip discovery cannot see it. Clamp only
    -- this distinctive private tooltip after Dialogue UI completes each
    -- anchor and layout transaction. Its content, comparison mode, styling,
    -- and owner remain entirely under Dialogue UI control.
    if frame.HookScript then
        frame:HookScript("OnShow", function(self) Compat:QueueTooltip(self) end)
        frame:HookScript("OnHide", function(self)
            if not (InCombatLockdown and InCombatLockdown()) then RestoreTooltipScale(self, state) end
        end)
    end
    if hooksecurefunc then
        if frame.SetPoint then
            hooksecurefunc(frame, "SetPoint", function(self)
                Compat:QueueTooltip(self)
            end)
        end
        if type(frame.Layout) == "function" then
            hooksecurefunc(frame, "Layout", function(self)
                Compat:QueueTooltip(self)
            end)
        end
    end
    self:QueueTooltip(frame)
    return true
end

local function ObserveRewardItemTooltip(frame)
    Compat:ObserveTooltip(frame)
    -- A true result tells Dialogue UI to show the tooltip again.
    return false
end

local function Children(frame)
    if not frame or not frame.GetChildren then return {} end
    local children = { pcall(frame.GetChildren, frame) }
    if not table.remove(children, 1) then return {} end
    return children
end

function Compat:FindDialogueTooltip()
    for _, child in ipairs(Children(UIParent)) do
        if IsDialogueTooltip(child) then return child end
    end
end

local function ObserveChildren(frame)
    for _, child in ipairs(Children(frame)) do Compat:Observe(child) end
end

local function AnchoredToUIParent(frame)
    local ok, count = pcall(frame.GetNumPoints, frame)
    if not ok or type(count) ~= "number" then return false end
    for index = 1, count do
        local got, _, relativeTo = pcall(frame.GetPoint, frame, index)
        if got and relativeTo == UIParent then return true end
    end
    return false
end

-- A few frames one level further down are anchored to UIParent itself: the
-- LFG "Ready To Enter" alert under the alert frame sits at UIParent's top
-- (AlertFrame.lua), which on monitors stacked with the game below is the
-- upper monitor. Only frames with such an explicit UIParent anchor are
-- observed; every other grandchild keeps its anchors untouched.
local function ObserveUIParentGrandchildren(root)
    for _, child in ipairs(Children(root)) do
        for _, grandchild in ipairs(Children(child)) do
            if not observed[grandchild] and CanTouch(grandchild) and AnchoredToUIParent(grandchild) then
                Compat:Observe(grandchild)
            end
        end
    end
end

local function IsDialogueClipboard(frame)
    return type(frame) == "table" and type(frame.ShowContent) == "function"
        and type(frame.CloseIfShown) == "function" and type(frame.CloseIfFromSameSender) == "function"
end

-- The reward tooltip (Tooltip_Base.lua CreateTooltipBase) and the copy-text
-- clipboard (Clipboard.lua) are made without a parent, so neither is among
-- UIParent's children. Without this the tooltip was only found once an item
-- reward had been processed, and any earlier hover was clamped to the whole
-- spanned screen. The clipboard is anchored to UIParent's centre, the seam,
-- on first use; it is observed like the presentation roots. Both are found by
-- their own methods in a bounded walk after Dialogue UI loads.
local parentless = {}

local function InspectParentless(frame)
    if not CanTouch(frame) or not frame.GetParent or frame:GetParent() then return end
    local tooltip = not parentless.tooltip and IsDialogueTooltip(frame)
    local clipboard = not parentless.clipboard and IsDialogueClipboard(frame)
    if not tooltip and not clipboard then return end
    local location = frame.GetSourceLocation and frame:GetSourceLocation()
    if type(location) == "string" then
        local owner = location:lower():gsub("\\", "/"):match("interface/addons/([^/]+)/")
        if owner and owner ~= "dialogueui" then return end
    end
    if tooltip then
        Compat:ObserveTooltip(frame)
        parentless.tooltip = observedTooltips[frame] ~= nil
    elseif clipboard then
        parentless.clipboard = Compat:Observe(frame, true)
    end
end

function Compat:ScanParentless()
    if parentless.done or parentless.pending or type(EnumerateFrames) ~= "function"
        or (InCombatLockdown and InCombatLockdown()) then return end
    for _ = 1, 64 do
        local ok, frame = pcall(EnumerateFrames, parentless.cursor)
        if not ok then
            parentless.cursor = nil
            return
        end
        if frame then pcall(InspectParentless, frame) end
        if not frame or (parentless.tooltip and parentless.clipboard) then
            parentless.done, parentless.cursor = true, nil
            return
        end
        parentless.cursor = frame
    end
    if C_Timer and C_Timer.After then
        parentless.pending = true
        C_Timer.After(0, function()
            parentless.pending = nil
            Compat:ScanParentless()
        end)
    end
end

local questFlyout

local function IsQuestFlyout(frame)
    return type(frame) == "table" and type(frame.SetQuestData) == "function"
        and type(frame.SetWatchedQuest) == "function" and type(frame.SetQuestRewards) == "function"
        and type(frame.DisplayErrorMessage) == "function"
end

local function QueueQuestFlyout(frame)
    if not (InCombatLockdown and InCombatLockdown()) then API.QueuePopupBounds(frame) end
end

-- The quest-complete flyout (QuestFlyout.lua) is a child of UIParent made on
-- the first auto-completed quest. Dialogue UI places it at the cursor but
-- never below half of UIParent's height, which on monitors stacked with the
-- game below is the upper monitor. It is queued for popup bounds whenever it
-- is placed or shown; it moves only while popup redirection is on.
function Compat:ObserveQuestFlyout()
    if questFlyout then return false end
    for _, child in ipairs(Children(UIParent)) do
        if IsQuestFlyout(child) and CanTouch(child) then
            questFlyout = child
            if child.HookScript then child:HookScript("OnShow", QueueQuestFlyout) end
            if hooksecurefunc then hooksecurefunc(child, "SetPoint", QueueQuestFlyout) end
            QueueQuestFlyout(child)
            return true
        end
    end
    return false
end

-- Dialogue UI makes the flyout inside its QUEST_COMPLETE handler, which it
-- calls as a method of the quest frame.
local questCompleteHooked = false
local function WatchQuestComplete(quest)
    if questCompleteHooked or type(quest.HandleQuestComplete) ~= "function" or not hooksecurefunc then return end
    questCompleteHooked = true
    hooksecurefunc(quest, "HandleQuestComplete", function() Compat:ObserveQuestFlyout() end)
end

function Compat:Attach()
    if not IsLoaded() then return false end
    local quest = _G.DUIQuestFrame
    if quest then
        self:Observe(quest, true)
        -- Dialogue UI reparents its banner, alert, chat, friendship, and status
        -- frames directly under the quest root. Only their UIParent-relative
        -- points are translated; ordinary child-to-owner anchors are retained.
        ObserveChildren(quest)
        ObserveUIParentGrandchildren(quest)
        WatchQuestComplete(quest)
    end
    local book = _G.DUIBookFrame
    self:Observe(book, true)
    -- The book's screen-darkening texture runs from the screen's top to its
    -- bottom (BookUI.lua Reposition): it follows Mainhand like its frame.
    if book and book.ScreenVignette then self:Observe(book.ScreenVignette) end
    self:Observe(_G.DUIDialogSettings, true)
    -- The private reward tooltip may have no UIParent parent. Dialogue UI
    -- supplies the actual frame after processing its item data.
    local api = _G.DialogueUIAPI
    if not itemTooltipProcessorRegistered and api and type(api.AddItemTooltipProcessorExternal) == "function" then
        itemTooltipProcessorRegistered = pcall(api.AddItemTooltipProcessorExternal, ObserveRewardItemTooltip)
    end
    self:ObserveTooltip(self:FindDialogueTooltip())
    self:ScanParentless()
    self:ObserveQuestFlyout()
    return quest ~= nil
end

function Compat:Refresh()
    if InCombatLockdown and InCombatLockdown() then return end
    self:Attach()
    for frame in pairs(observed) do self:RewriteAnchors(frame) end
    for frame, state in pairs(observedTooltips) do
        if self:ShouldConstrain() and frame:IsVisible() then self:QueueTooltip(frame)
        else RestoreTooltipScale(frame, state) end
    end
end

function Compat:GetDiagnostics()
    local count = 0
    for _ in pairs(observed) do count = count + 1 end
    local tooltipCount, visibleTooltip = 0, "hidden"
    for frame, tooltipState in pairs(observedTooltips) do
        tooltipCount = tooltipCount + 1
        if frame:IsVisible() then
            visibleTooltip = string.format("scale=%s fitted=%s model=%s",
                FormatNumber(ReadNumber(frame, "GetScale")), FormatNumber(tooltipState.applied),
                GetVisiblePreview(frame) and "shown" or "hidden")
        end
    end
    local quest = _G.DUIQuestFrame
    local state = quest and observed[quest] or nil
    local questBounds = "hidden"
    if quest and quest:IsVisible() then
        local rect = API.GetGameRect()
        local left, right = ReadNumber(quest, "GetLeft"), ReadNumber(quest, "GetRight")
        local bottom, top = ReadNumber(quest, "GetBottom"), ReadNumber(quest, "GetTop")
        local scale, ui = ReadNumber(quest, "GetEffectiveScale"), ReadNumber(UIParent, "GetEffectiveScale")
        questBounds = "unavailable"
        if rect and left and right and bottom and top and scale and ui and ui > 0 then
            local factor = scale / ui
            questBounds = string.format("overflow L/R/B/T=%.1f/%.1f/%.1f/%.1f UI",
                math.max(0, rect.left - left * factor), math.max(0, right * factor - rect.right),
                math.max(0, rect.bottom - bottom * factor), math.max(0, top * factor - rect.top))
        end
    end
    local finish = state and state.lastFinish or nil
    local onUpdate = quest and quest.GetScript and quest:GetScript("OnUpdate") or nil
    local clips = quest and quest.GetClipsChildren and quest:GetClipsChildren() or nil
    local writes = state and state.geometryWrites and table.concat(state.geometryWrites, ",") or "none"
    return string.format("DialogueUI=%s | MainhandConfinement=%s | ObservedFrames=%d | Tooltips=%d | QuestScale=%s | QuestEffectiveScale=%s | QuestSize=%sx%s | Declared=%sx%s | Baseline=%s | Preset=%s | Normalize=%sx | FromHeight=%s | IntroT=%s | OnUpdate=%s | Clips=%s | Finish=%s>%s>%s@g%d | Writes=%s",
        IsLoaded() and "loaded" or "absent",
        self:ShouldConstrain() and "active" or "inactive", count, tooltipCount,
        FormatNumber(ReadNumber(quest, "GetScale")),
        FormatNumber(ReadNumber(quest, "GetEffectiveScale")),
        FormatNumber(ReadNumber(quest, "GetWidth")),
        FormatNumber(ReadNumber(quest, "GetHeight")),
        FormatNumber(quest and tonumber(quest.frameWidth)),
        FormatNumber(quest and tonumber(quest.frameHeight)),
        FormatNumber(state and state.baseFrameHeight),
        FormatNumber(GetDialogueFrameSizeMultiplier()),
        FormatNumber(state and state.normalizedCorrection),
        FormatNumber(quest and tonumber(quest.fromHeight)),
        FormatNumber(quest and tonumber(quest.t)),
        onUpdate and "active" or "none",
        clips == nil and "n/a" or (clips and "yes" or "no"),
        FormatNumber(finish and finish.before),
        FormatNumber(finish and finish.target),
        FormatNumber(finish and finish.after),
        finish and finish.generation or 0,
        writes) .. " | QuestBounds=" .. questBounds .. " | RewardTooltip=" .. visibleTooltip
end

-- The refresh cadence stays this file's own events. Its long report is
-- offered to the debug diagnostics mode only, never to the compact line.
local bridge = { contract = API.BRIDGE_CONTRACT }

function bridge:Refresh(reason)
    -- The popup preference can change without changing the Mainhand rectangle.
    if reason == "layout" and not (InCombatLockdown and InCombatLockdown()) then
        for frame in pairs(observedTooltips) do
            if frame:IsVisible() then Compat:QueueTooltip(frame) end
        end
    end
end

function bridge:GetDebugDiagnostics()
    return "Dialogue UI", Compat:GetDiagnostics()
end

if not API.RegisterBridge("DialogueUI", bridge) then return end
API.GetBridgeNamespace("DialogueUI").Compat = Compat
if API.RegisterGeometryCallback then
    API.RegisterGeometryCallback(bridge, function()
        API.CallBridgeFeature("DialogueUI", "geometry", Compat.Refresh, Compat)
        return true
    end)
end

local loader = CreateFrame and CreateFrame("Frame") or nil
if loader then
    loader:RegisterEvent("ADDON_LOADED")
    loader:RegisterEvent("PLAYER_ENTERING_WORLD")
    loader:RegisterEvent("DISPLAY_SIZE_CHANGED")
    loader:RegisterEvent("UI_SCALE_CHANGED")
    loader:RegisterEvent("PLAYER_REGEN_ENABLED")
    loader:SetScript("OnEvent", function(_, event, addonName)
        if event ~= "ADDON_LOADED" or addonName == "DialogueUI" or addonName == "Offhand" then
            API.CallBridgeFeature("DialogueUI", "event", Compat.Refresh, Compat)
        end
    end)
end

API.CallBridgeFeature("DialogueUI", "attach", Compat.Attach, Compat)
