local _, Offhand = ...
local Windows = {}
local resilience = Offhand.AddonResilience
Offhand.LearnedAddonWindows = Windows

-- Probe the ordinary frame API without reading or moving a player's windows.
-- Older clients can still browse their addon list without these capabilities.
Windows.supportsPlacement = not Offhand.isLegacyWrath and C_AddOns ~= nil
    and type(C_AddOns.GetNumAddOns) == "function" and type(C_AddOns.GetAddOnInfo) == "function"
    and type(C_AddOns.IsAddOnLoaded) == "function" and type(InCombatLockdown) == "function"
    and C_Timer ~= nil and type(C_Timer.NewTicker) == "function" and UIParent ~= nil
    and type(UIParent.GetSourceLocation) == "function" and type(UIParent.IsForbidden) == "function"
    and type(UIParent.IsProtected) == "function" and type(UIParent.GetChildren) == "function"
    and type(UIParent.GetNumChildren) == "function" and type(UIParent.GetHighestFrameLevel) == "function"

local MAX_WINDOWS, MAX_CHILDREN = 32, 256
local regions = Offhand.WorkspaceRegions
local active = {}
local selectableStrata = {LOW = true, MEDIUM = true, HIGH = true,
    DIALOG = true, FULLSCREEN = true, FULLSCREEN_DIALOG = true}
-- Text and timer alerts are often message frames or status bars.
local fixedKinds = {Frame = true, Button = true, MessageFrame = true,
    ScrollingMessageFrame = true, StatusBar = true}

local function Plain(value)
    return not issecretvalue or not issecretvalue(value)
end

local function Finite(value)
    return Plain(value) and type(value) == "number" and value > -math.huge and value < math.huge
end

local function ValidName(name)
    return Plain(name) and type(name) == "string" and #name <= 128
        and name:match("^[%a_][%w_]*$") ~= nil
end

local function CanInspect()
    return Windows.supportsPlacement and not (Offhand.Bridges and Offhand.Bridges:HasRole("hud.controller"))
        and not Offhand._displayGeometryTransitionActive
        and not (InCombatLockdown and InCombatLockdown())
        and not (Offhand.IsGamepadUIEnabled and Offhand:IsGamepadUIEnabled())
        and not (EditModeManagerFrame and EditModeManagerFrame:IsShown())
        and not (Offhand.Bridges and Offhand.Bridges:IsEditModeActive())
end

local function Metrics()
    local metrics = Offhand.db and Offhand.db.enabled and Offhand.Viewport
        and Offhand.Viewport:GetMetrics()
    return metrics and metrics.isSpanned and metrics or nil
end

local function Unsafe(frame)
    if not Plain(frame) or not frame or not frame.IsForbidden or not frame.IsProtected then return true end
    local forbidden = frame:IsForbidden()
    if not Plain(forbidden) or forbidden then return true end
    local protected = frame:IsProtected()
    if not Plain(protected) or protected then return true end
    if frame.IsAnchoringRestricted then
        local restricted = frame:IsAnchoringRestricted()
        if not Plain(restricted) or restricted then return true end
    end
    if frame.IsAnchoringSecret then
        local secret = frame:IsAnchoringSecret()
        if not Plain(secret) or secret then return true end
    end
    return false
end

local function OrdinaryTree(frame)
    local todo = {frame}
    local index = 1
    while index <= #todo do
        local node = todo[index]
        if Unsafe(node) or not node.GetNumChildren or not node.GetChildren then return false end
        local count = node:GetNumChildren()
        if not Finite(count) or count < 0 or count > MAX_CHILDREN - #todo then return false end
        if count > 0 then
            local children = {node:GetChildren()}
            if #children ~= count then return false end
            for _, child in ipairs(children) do todo[#todo + 1] = child end
        end
        index = index + 1
    end
    return true
end

local function Identity(frame, fixed)
    if Unsafe(frame) or frame:GetParent() ~= UIParent or not frame.GetSourceLocation then return end
    local kind = frame:GetObjectType()
    if fixed then
        if not fixedKinds[kind] or frame:IsMovable() then return end
    elseif kind ~= "Frame" or not frame:IsMovable() then return end
    local name = frame:GetName()
    if not ValidName(name) or _G[name] ~= frame or (UIPanelWindows and UIPanelWindows[name])
        or Offhand.HUDCompatibility.IsBlizzardEditModeOwnedFrame(frame, name)
        or (not fixed and Offhand.HUDCompatibility and Offhand.HUDCompatibility.ShouldPreservePopupPosition(frame, name, true))
        or (Offhand.db.savedWorkspacePositions and Offhand.db.savedWorkspacePositions[name])
        or (Offhand.db.savedMainPositions and Offhand.db.savedMainPositions[name]) then return end
    if frame.GetAttribute then
        local panel = frame:GetAttribute("UIPanelLayout-defined")
        if not Plain(panel) or panel then return end
    end

    local location = frame:GetSourceLocation()
    if not Plain(location) or type(location) ~= "string" or #location > 512 then return end
    location = location:gsub("\\", "/")
    local owner, file = location:match("^@?[Ii]nterface/[Aa]dd[Oo]ns/([%w_ %-]+)/([^:]+)")
    if not owner or not file or #file > 256 or not file:match("^[%w_ %./%-]+$") then return end
    file = file:lower()
    if ("/" .. file):match("/libs?/") or ("/" .. file):match("/libraries/") then return end
    local lower = owner:lower()
    if lower == "offhand" or lower:match("^blizzard_") then return end
    for known, entry in pairs(Offhand.AddonWindowCatalog or {}) do
        local prefix = type(entry) == "table" and entry.suitePrefix
        if lower == known:lower() or (type(prefix) == "string" and lower:sub(1, #prefix) == prefix) then
            local adapter = Offhand.CanvasAddonEscape
            if not adapter or not adapter:CanLearnPlacement(frame, name, known, file) then return end
            break
        end
    end
    if not Offhand.CanvasCompatibility.IsAddonLoaded(owner) then return end
    if not fixed and Offhand.HUDCompatibility.IsExternallyOwnedHUDFrame
        and Offhand.HUDCompatibility.IsExternallyOwnedHUDFrame(frame, name) then return end
    return name, owner, file
end

local function Anchor(frame)
    if frame:GetNumPoints() ~= 1 then return end
    local point, parent, relative, x, y = frame:GetPoint(1)
    if not Plain(parent) or parent ~= UIParent or not Plain(point) or not Plain(relative)
        or type(point) ~= "string" or type(relative) ~= "string" or not Finite(x) or not Finite(y) then return end
    return {point, parent, relative, x, y}
end

local function SameAnchor(a, b)
    return a and b and a[1] == b[1] and a[2] == b[2] and a[3] == b[3]
        and math.abs(a[4] - b[4]) < 0.01 and math.abs(a[5] - b[5]) < 0.01
end

local function SetAnchor(frame, target, rollback)
    if resilience then return resilience:Anchor(frame, target, rollback) end
    local function Apply(anchor)
        frame:ClearAllPoints()
        frame:SetPoint(unpack(anchor))
    end
    local ok = pcall(Apply, target)
    if not ok then pcall(Apply, rollback) end
    return ok
end

local function Rect(frame)
    local x, y, width, height = regions:FrameRect(frame)
    if Finite(x) and Finite(y) and Finite(width) and Finite(height) and width > 0 and height > 0 then
        return x, y, width, height
    end
end

local function Destination(metrics, id, side)
    if side == "MAINHAND" then
        return metrics.gameLeft, metrics.gameBottom,
            metrics.gameRight - metrics.gameLeft, metrics.gameTop - metrics.gameBottom
    end
    if id and not regions:Get(metrics, id) then return end
    local bounds = regions:ForRegion(metrics, id)
    local left, bottom, width, height = bounds.workspaceLeft, bounds.workspaceBottom,
        bounds.workspaceWidth, bounds.workspaceHeight
    if Finite(left) and Finite(bottom) and Finite(width) and Finite(height) and width > 0 and height > 0 then
        return left, bottom, width, height, bounds.workspaceRegionID
    end
end

local function CatalogAllowsRecord(owner, file)
    local lower = type(owner) == "string" and owner:lower() or ""
    for known, entry in pairs(Offhand.AddonWindowCatalog or {}) do
        local knownLower = known:lower()
        local prefix = type(entry) == "table" and entry.suitePrefix
        if lower == knownLower or (type(prefix) == "string" and lower:sub(1, #prefix) == prefix) then
            if lower ~= knownLower or type(entry) ~= "table" then return false end
            for _, role in pairs(entry) do
                if type(role) == "table" and role.learnPlacementFile == file then
                    return true
                end
            end
            return false
        end
    end
    return true
end

local function ValidRecord(record)
    return type(record) == "table" and type(record.owner) == "string" and type(record.file) == "string"
        and (record.side == nil or (record.side == "MAINHAND" and record.region == nil))
        and (record.region == nil or type(record.region) == "string")
        and Finite(record.x) and record.x >= 0 and record.x <= 1
        and Finite(record.y) and record.y >= 0 and record.y <= 1
end

local function Move(frame, record, metrics, state)
    local oldX, oldY, width, height = Rect(frame)
    local left, bottom, availableWidth, availableHeight = Destination(metrics, record.region, record.side)
    if not width or not left or width > availableWidth or height > availableHeight then return false, "layout" end
    local current = Anchor(frame)
    if not current or not OrdinaryTree(frame) then return false, "restricted" end
    local x = left + math.min(record.x * availableWidth, availableWidth - width)
    local y = bottom + math.max(record.y * availableHeight, height)
    local factor = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    if not Finite(factor) or factor <= 0 then return false end
    local target = {"TOPLEFT", UIParent, "BOTTOMLEFT", x / factor, y / factor}
    if math.abs(x - oldX) < 0.01 and math.abs(y - oldY) < 0.01 then return true end
    local original = SameAnchor(current, state.applied) and state.original or current
    if not SetAnchor(frame, target, current) then return false, "anchor-rejected" end
    local applied = Anchor(frame)
    if not SameAnchor(applied, target) then return false end
    state.original, state.applied = original, applied
    return true
end

local function Release(state)
    if not state.applied then return true end
    if Unsafe(state.frame) then return false end
    if state.frame:GetParent() ~= UIParent then return true end
    local _, owner, file = Identity(state.frame)
    if owner ~= state.record.owner or file ~= state.record.file then return true end
    local current = Anchor(state.frame)
    if not SameAnchor(current, state.applied) then return true end
    return OrdinaryTree(state.frame) and SetAnchor(state.frame, state.original, current)
end

-- The generic popup recovery already knows the frame and can cheaply yield to
-- a placement from this session. It does not read identities on its hot path.
function Windows:OwnsPosition(frame, name)
    local state = name and active[name]
    local records = Offhand.db and Offhand.db.enabled and Offhand.db.learnedAddonWindows
    return state ~= nil and state.frame == frame and state.placed
        and type(records) == "table" and records[name] == state.record
end

-- An addon may start the root moving from a child (DingXP's XP bar does
-- this). Observe the native move, without replacing either drag handler.
local watched = setmetatable({}, {__mode = "k"})
local function WatchMoves(frame, name)
    if watched[frame] or not hooksecurefunc
        or not frame.StartMoving or not frame.StopMovingOrSizing then return end
    watched[frame] = true
    -- Some addons bind the original native methods directly as scripts before
    -- we observe the root. Those calls bypass method post-hooks.
    local directStart = frame.GetScript and frame:GetScript("OnDragStart") == frame.StartMoving
    local directStop = frame.GetScript and frame:GetScript("OnDragStop") == frame.StopMovingOrSizing
    local function CanTrack()
        local picker = Offhand.AddonWindowSelection
        return Windows:OwnsPosition(frame, name) and CanInspect()
            and not (picker and picker:IsActive()) and not Unsafe(frame) and frame:IsVisible()
    end
    local dragging, startX, startY
    local function Start(fromDragScript)
        dragging = nil
        if not CanTrack() then return end
        if not fromDragScript and IsMouseButtonDown then
            -- Forever can restrict input reads from a native method hook.
            -- In that case use the paired move and measured displacement.
            local ok, down = pcall(IsMouseButtonDown)
            if ok and Plain(down) and down == false then return end
        end
        local ok, x, y = pcall(Rect, frame)
        if ok and x then dragging, startX, startY = active[name], x, y end
    end
    local function SaveDrop(state)
        if active[name] ~= state or not CanTrack() then return end
        local metrics, record = Metrics(), state.record
        if not metrics then return end
        local actual, owner, file = Identity(frame)
        if actual ~= name or owner ~= record.owner or file ~= record.file or not OrdinaryTree(frame) then return end
        local x, y, w, h = Rect(frame)
        if not x or (math.abs(x-startX) < 0.01 and math.abs(y-startY) < 0.01) then return end
        local side
        if x >= metrics.gameLeft and x+w <= metrics.gameRight and y-h >= metrics.gameBottom and y <= metrics.gameTop then
            side = "MAINHAND"
        end
        local region = not side and regions:Destination(metrics, x, y, w, h) or nil
        local left, bottom, width, height, id = Destination(metrics, region, side)
        if not left or x < left or x+w > left+width or y-h < bottom or y > bottom+height then return end
        record.side, record.region = side, id
        record.x, record.y = (x-left)/width, (y-bottom)/height
        state.applied, state.original = nil, nil
    end
    local function Stop()
        local state = dragging
        dragging = nil
        if state then pcall(SaveDrop, state) end
    end
    hooksecurefunc(frame, "StartMoving", function() Start(false) end)
    hooksecurefunc(frame, "StopMovingOrSizing", Stop)
    if directStart then frame:HookScript("OnDragStart", function() Start(true) end) end
    if directStop then frame:HookScript("OnDragStop", Stop) end
end

local function Restore(name, record, metrics, frame)
    local state = active[name]
    if state and state.record ~= record then return "releasing" end
    local restricted = frame and Unsafe(frame)
    if not frame or restricted or not frame:IsVisible() then
        if state then state.visible, state.placed = false, false end
        if restricted then return "restricted" end
        return
    end
    if state and state.visible then
        if state.applied and not SameAnchor(Anchor(frame), state.applied) then
            state.placed = false
            return "yielded"
        end
        return
    end
    local actual, owner, file = Identity(frame)
    if not actual then return "ineligible" end
    if actual ~= name or owner ~= record.owner or file ~= record.file then return "changed" end
    state = state or {frame = frame, record = record}
    active[name] = state
    local placed, reason = Move(frame, record, metrics, state)
    state.visible, state.placed = placed, placed
    if placed then
        WatchMoves(frame, name)
        if Offhand.SpanFonts then Offhand.SpanFonts:RefreshWindow(frame) end
        return
    end
    return reason or "unavailable"
end

function Windows:Refresh()
    local records = Offhand.db and Offhand.db.learnedAddonWindows
    if not next(active) and (type(records) ~= "table" or not next(records)) then return end
    if not CanInspect() then return end
    local metrics = Metrics()
    for name, state in pairs(active) do
        if _G[name] ~= state.frame then
            active[name] = nil
        elseif not metrics or type(records) ~= "table" or records[name] ~= state.record then
            local ok, released = pcall(Release, state)
            if ok and released then active[name] = nil end
        end
    end
    if not metrics or type(records) ~= "table" then return end
    local count = 0
    for name, record in pairs(records) do
        count = count + 1
        if count > MAX_WINDOWS then break end
        if ValidName(name) and ValidRecord(record) and not CatalogAllowsRecord(record.owner, record.file) then
            records[name] = nil
        elseif ValidName(name) and ValidRecord(record) then
            local frame = _G[name]
            if not resilience or resilience:Ready(record, frame) then
                local ok, reason = pcall(Restore, name, record, metrics, frame)
                if not ok then reason = "inspection-error" end
                if resilience then
                    resilience:Observe(record, frame, reason, not ok or reason == "anchor-rejected")
                end
            end
        end
    end
end

function Windows:GetSelectionMetrics()
    if CanInspect() and not (GameMenuFrame and GameMenuFrame:IsShown()) then return Metrics() end
end

local function DescribeSelection(frame)
    if Unsafe(frame) or not frame:IsVisible() then return end
    local name, owner, file = Identity(frame)
    if not name or not Anchor(frame) or not OrdinaryTree(frame) then return end
    local x, y, width, height = Rect(frame)
    if not x then return end
    local alpha = frame:GetEffectiveAlpha()
    if not Finite(alpha) or alpha <= 0 then return end
    local strata, level = frame:GetFrameStrata(), frame:GetHighestFrameLevel(true)
    if not Plain(strata) or not selectableStrata[strata] or not Finite(level) or level < 0 or level >= 10000 then
        return
    end
    local records = Offhand.db and Offhand.db.learnedAddonWindows
    local remembered = type(records) == "table" and ValidRecord(records[name]) or false
    return {frame = frame, name = name, owner = owner, file = file, db = Offhand.db,
        remembered = remembered, x = x, y = y, width = width, height = height, strata = strata, level = level + 1}
end

function Windows:DescribeSelection(frame)
    local ok, selection = pcall(DescribeSelection, frame)
    if ok then return selection end
end

-- The scanner uses the picker's identity, subtree and rollback checks. A
-- scanner rule may only acquire a stock center or update its own last write.
function Windows:CanScan()
    return CanInspect()
end

-- Inspect a hidden alert without showing it. Buttons require a source-matched
-- bridge declaration. Arbitrary buttons and composite roots are inventory only.
function Windows:InspectFixedRoot(frame)
    if not CanInspect() then return end
    local name, owner, file = Identity(frame, true)
    if not name then return end
    local info = {name=name, owner=owner, file=file, frame=frame}
    local bridge = Offhand.Bridges:Get(owner)
    local declared = bridge and bridge.placementFiles and bridge.placementFiles[name] == file
    if frame:GetObjectType() == "Button" and not declared then return info end
    if (Offhand.AddonScanner:HasPlacementOwner(owner, name) and not declared)
        or Offhand.HUDCompatibility.ShouldPreservePopupPosition(frame, name, true)
        or Offhand.HUDCompatibility.IsExternallyOwnedHUDFrame(frame, name)
        or not selectableStrata[frame:GetFrameStrata()] or not OrdinaryTree(frame) then return info end
    local anchor = Anchor(frame)
    if not anchor then return info end
    local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local width, height = frame:GetWidth() * scale, frame:GetHeight() * scale
    if not Finite(width) or not Finite(height) or width <= 0 or height <= 0 then return info end
    info.current, info.width, info.height, info.scale = anchor, width, height, scale
    if declared and bridge.GetDefaultPlacement and bridge:GetDefaultPlacement(name) then
        local spot = bridge.defaultAnchors[name]
        info.default = {spot[1], UIParent, spot[2], spot[3], spot[4]}
    end
    return info
end

Windows.SamePlacementAnchor = SameAnchor
function Windows.SetPlacementAnchor(frame, target, rollback)
    if not SetAnchor(frame, target, rollback) then return false end
    local ok, result = pcall(Anchor, frame)
    return ok and SameAnchor(result, target)
end

-- The ticker can skip walking an unchanged window's children. All writes
-- still go through a fresh identity, anchor and subtree check.
function Windows.FixedAnchorUnchanged(frame, state)
    if Unsafe(frame) or frame:GetParent() ~= UIParent then return false end
    return frame:GetWidth() == state.width and frame:GetHeight() == state.height
        and frame:GetEffectiveScale() / UIParent:GetEffectiveScale() == state.scale
        and SameAnchor(Anchor(frame), state.applied)
end

function Windows:ScanPosition(selection, metrics, state, apply)
    local frame = selection.frame
    local point = Anchor(frame)
    local placed = frame.IsUserPlaced and frame:IsUserPlaced()
    if not point or not Plain(placed) or placed ~= false then return end
    local centered = point[1] == "CENTER" and point[3] == "CENTER"
        and point[4] == 0 and point[5] == 0
    if not centered and not (state and SameAnchor(point, state.applied)) then return end
    if not apply or not metrics or not metrics.isSpanned then return true end
    local l, b, r, t = metrics.gameLeft, metrics.gameBottom, metrics.gameRight, metrics.gameTop
    if not Finite(l) or not Finite(b) or not Finite(r) or not Finite(t)
        or selection.width > r-l or selection.height > t-b then return end
    local scale, parentScale = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if not Finite(scale) or scale <= 0 or not Finite(parentScale) or parentScale <= 0 then return end
    local factor = parentScale / scale
    if not Finite(factor) or factor <= 0 then return end
    local target = {"CENTER", UIParent, "BOTTOMLEFT", (l+r)*factor/2, (b+t)*factor/2}
    if state and SameAnchor(point, target) then return true, state end
    if not SetAnchor(frame, target, point) then return nil, nil, "anchor-rejected" end
    if not SameAnchor(Anchor(frame), target) then return nil, nil, "yielded" end
    return true, {frame = frame, original = centered and point or state.original, applied = target}
end

function Windows:ReleaseScanPosition(state)
    if Unsafe(state.frame) then return false end
    if state.rule then
        local _, owner, file = Identity(state.frame)
        if owner ~= state.rule.owner or file ~= state.rule.file then return true end
    end
    local placed = state.frame.IsUserPlaced and state.frame:IsUserPlaced()
    if not Plain(placed) then return false end
    if placed or state.frame:GetParent() ~= UIParent or not SameAnchor(Anchor(state.frame), state.applied) then return true end
    return OrdinaryTree(state.frame) and SetAnchor(state.frame, state.original, state.applied)
end

function Windows:FindSelections(saved)
    local ok, children = pcall(function()
        local count = UIParent:GetNumChildren()
        if Finite(count) and count > 0 and count <= 4096 then return {UIParent:GetChildren()} end
    end)
    local results = {}
    if not ok or not children then return results end
    for _, frame in ipairs(children) do
        if Plain(frame) and not saved[frame] then
            local selection = self:DescribeSelection(frame)
            if selection then
                results[#results + 1] = selection
                if #results >= MAX_WINDOWS then break end
            end
        end
    end
    return results
end

local function Remember(selection)
    if not CanInspect() or selection.db ~= Offhand.db then return false end
    local metrics = Metrics()
    if not metrics or not selection.frame:IsVisible() then return false end
    local frame, name = selection.frame, selection.name
    local actual, owner, file = Identity(frame)
    if actual ~= name or owner ~= selection.owner or file ~= selection.file then return false end
    local records = Offhand.db.learnedAddonWindows
    if records ~= nil and type(records) ~= "table" then return false end
    records = records or {}
    if not records[name] then
        local count = 0
        for _ in pairs(records) do count = count + 1 end
        if count >= MAX_WINDOWS then return false end
    end

    local x, y, width, height = Rect(frame)
    if not x then return false end
    local destination = regions:Destination(metrics, x, y, width, height)
    local left, bottom, availableWidth, availableHeight, id =
        Destination(metrics, destination ~= "MAINHAND" and destination or nil)
    if not left then return false end
    if x < left or x + width > left + availableWidth
        or y - height < bottom or y > bottom + availableHeight then
        x, y = left + (availableWidth - width) / 2, bottom + (availableHeight + height) / 2
    end
    local record = {owner = owner, file = file, region = id,
        x = (x - left) / availableWidth, y = (y - bottom) / availableHeight}
    if not ValidRecord(record) then return false end
    local previous = active[name]
    local state = {frame = frame, record = record, visible = true, placed = true}
    if previous and previous.frame == frame then
        state.original, state.applied = previous.original, previous.applied
    end
    if not Move(frame, record, metrics, state) then return false end
    records[name], active[name] = record, state
    Offhand.db.learnedAddonWindows = records
    WatchMoves(frame, name)
    return true
end

function Windows:RememberSelection(selection)
    local ok, saved = pcall(Remember, selection)
    return ok and saved
end

function Windows:ListNames()
    local records = Offhand.db and Offhand.db.learnedAddonWindows
    local names = {}
    for key, record in pairs(type(records) == "table" and records or {}) do
        if ValidName(key) and ValidRecord(record) and CatalogAllowsRecord(record.owner, record.file) then
            names[#names + 1] = key
        end
    end
    table.sort(names)
    return names
end

function Windows:ForgetName(name)
    local records = Offhand.db and Offhand.db.learnedAddonWindows
    if not ValidName(name) or type(records) ~= "table" or not records[name] then return false end
    records[name] = nil
    self:Refresh()
    return true
end

function Windows:Run(input)
    local L = Offhand.L
    local action, name = (input or ""):match("^(%S*)%s*(.-)%s*$")
    action = (action or ""):lower()
    if action == "list" then
        local names = self:ListNames()
        Offhand:Print(L["LEARN_WINDOW_LIST"], #names > 0 and table.concat(names, ", ") or NONE)
    elseif action == "forget" and ValidName(name) then
        if self:ForgetName(name) then
            Offhand:Print(L["LEARN_WINDOW_FORGOTTEN"], name)
        else
            Offhand:Print(L["LEARN_WINDOW_MISSING"], name)
        end
    elseif action == "" or action == "pick" then
        if Offhand.AddonWindowSelection then Offhand.AddonWindowSelection:Toggle() end
    elseif action == "next" or action == "add" or action == "done" then
        local picker = Offhand.AddonWindowSelection
        if picker then
            if action == "next" then picker:Cycle(1)
            elseif action == "add" then picker:AddFocused()
            else picker:Stop() end
        end
    else
        Offhand:Print(L["LEARN_WINDOW_HELP"])
    end
end
