--[[
    Offhand: Multi-Monitor Workspace Addon
    Core/WorkspaceBehavior.lua: bounded lock-open policy and CharacterFrame scaling
--]]

local _, Offhand = ...

local Behavior = {
    characterState = setmetatable({}, { __mode = "k" }),
    refreshQueued = false,
    sessionReady = false,
    enterWorldGeneration = 0,
}
Offhand.WorkspaceBehavior = Behavior

local function InCombat()
    return InCombatLockdown and InCombatLockdown() or false
end

local function IsVisible(frame)
    if not frame then return false end
    if frame.IsVisible then return frame:IsVisible() end
    return frame.IsShown and frame:IsShown() or false
end

local function IsSpanned()
    local viewport = Offhand.Viewport
    if not viewport or not viewport.GetMetrics then return false end
    local metrics = viewport:GetMetrics()
    return metrics and metrics.isSpanned == true
end

-- A replacement bag root whose open state lives in the custom bag workspace
-- record (rule customBagRoot).
local function IsCustomBagRoot(name)
    return Offhand.Bridges ~= nil and Offhand.Bridges:MatchName("customBagRoot", name)
end

local function WindowType(name)
    if name == "WorldMapFrame" then return "map" end
    if name == "CharacterFrame" or (Offhand.isLegacyWrath and name == "AscensionCharacterFrame") then
        return "character"
    end
    if (type(name) == "string" and name:match("^ContainerFrame%d+$"))
        or name == "ContainerFrameCombinedBags"
        or IsCustomBagRoot(name) then
        return "bags"
    end
end

local function LockTypes()
    local db = Offhand.db
    if not db then return nil end
    db.lockedWorkspaceWindowTypes = db.lockedWorkspaceWindowTypes or {
        map = true, bags = true, character = true,
    }
    return db.lockedWorkspaceWindowTypes
end

function Behavior:IsLockSupported()
    -- Forever's panel manager participates in protected Edit Mode and secret
    -- value flows. Keep the stronger lock policy out of that client until each
    -- native panel path has passed live taint testing.
    return not Offhand.isForever
end

function Behavior:IsWindowTypeLocked(kind)
    local db = Offhand.db
    local types = LockTypes()
    return self:IsLockSupported() and db and db.enabled
        and db.lockWorkspaceWindows == true and types and types[kind] ~= false
end

function Behavior:IsFrameLocked(frame, name)
    name = name or (frame and frame.GetName and frame:GetName())
    local kind = WindowType(name)
    if not kind or not self:IsWindowTypeLocked(kind) or not IsSpanned() then return false end
    local saved = Offhand.db and Offhand.db.savedWorkspacePositions
    return type(saved) == "table" and saved[name] ~= nil
end

function Behavior:SetLockEnabled(enabled)
    if not Offhand.db then return false end
    enabled = enabled == true and self:IsLockSupported()
    Offhand.db.lockWorkspaceWindows = enabled
    if enabled then
        -- A lock implies both Escape and reload persistence. Keeping those
        -- settings active lets Canvas use its existing client-specific openers.
        Offhand.db.persistentWorkspacePanels = true
        Offhand.db.restoreWorkspaceOnReload = true
    end
    self:Refresh()
    if Offhand.WorkspaceChrome and Offhand.WorkspaceChrome.Refresh then
        Offhand.WorkspaceChrome:Refresh()
    end
    return enabled
end

function Behavior:SetWindowTypeLocked(kind, enabled)
    if kind ~= "map" and kind ~= "bags" and kind ~= "character" then return false end
    local types = LockTypes()
    if not types then return false end
    types[kind] = enabled == true
    self:Refresh()
    if Offhand.WorkspaceChrome and Offhand.WorkspaceChrome.Refresh then
        Offhand.WorkspaceChrome:Refresh()
    end
    return types[kind]
end

Behavior.MIN_CHARACTER_SCALE = 0.35
Behavior.MAX_CHARACTER_SCALE = 1.50

local function ClampCharacterScale(value)
    return math.max(Behavior.MIN_CHARACTER_SCALE, math.min(Behavior.MAX_CHARACTER_SCALE, tonumber(value) or 1))
end

function Behavior:GetCharacterScale()
    local value = Offhand.db and tonumber(Offhand.db.characterWorkspaceScale) or 1
    return ClampCharacterScale(value)
end

function Behavior:SetCharacterScale(value)
    if not Offhand.db then return false end
    Offhand.db.characterWorkspaceScale = ClampCharacterScale(value)
    self:RefreshCharacterScale()
    return true
end

function Behavior:RefreshCharacterScale(metrics, onWorkspace)
    local name = Offhand.isLegacyWrath and _G.AscensionCharacterFrame and "AscensionCharacterFrame" or "CharacterFrame"
    local frame = _G[name]
    if not frame or not frame.GetScale or not frame.SetScale or InCombat() then return false end
    local state = self.characterState[frame]
    if not state then
        state = { nativeScale = frame:GetScale(), appliedScale = nil }
        self.characterState[frame] = state
    end

    local db = Offhand.db
    if onWorkspace == nil then
        onWorkspace = db and db.savedWorkspacePositions and db.savedWorkspacePositions[name] ~= nil
    end
    metrics = metrics or (Offhand.Viewport and Offhand.Viewport:GetMetrics())
    local owned = db and db.enabled and metrics and metrics.isSpanned and onWorkspace
        and not (Offhand.CanvasCompatibility
            and Offhand.CanvasCompatibility.ShouldYieldFrameToExternalOwner("CharacterFrame"))
    local multiplier = self:GetCharacterScale()

    if owned then
        local current = frame:GetScale()
        if state.appliedScale and math.abs(current - state.appliedScale) > 0.001 then
            -- Blizzard or another owner established a new native baseline.
            state.nativeScale = current
        end
        local desired = state.nativeScale * multiplier
        if Offhand.isForever and Offhand.WorkspaceScale then
            desired = Offhand.WorkspaceScale:LimitToWorkspace(frame,metrics,desired)
        end
        if math.abs(current - desired) > 0.001 then frame:SetScale(desired) end
        state.appliedScale = desired
        return true
    end

    if state.appliedScale then
        local current = frame:GetScale()
        if math.abs(current - state.appliedScale) <= 0.001
            and math.abs(current - state.nativeScale) > 0.001 then
            frame:SetScale(state.nativeScale)
        end
        state.appliedScale = nil
    else
        state.nativeScale = frame:GetScale()
    end
    return false
end

function Behavior:RestoreLockedWindows()
    if not self.sessionReady or not self:IsLockSupported() or InCombat() or not Offhand.db
        or not Offhand.db.enabled or not Offhand.db.lockWorkspaceWindows
        or not IsSpanned() then return false end
    local saved = Offhand.db.savedWorkspacePositions
    if type(saved) ~= "table" then return false end

    local types = LockTypes()
    local needsRestore = false
    Offhand.db.openWorkspacePanels = Offhand.db.openWorkspacePanels or {}
    for name, position in pairs(saved) do
        local kind = WindowType(name)
        if kind and types[kind] ~= false and type(position) == "table" then
            local frame = _G[name]
            Offhand.db.openWorkspacePanels[name] = true
            if kind == "bags" then
                if name == "ContainerFrameCombinedBags" or name:match("^ContainerFrame%d+$") then
                    Offhand.db.nativeBackpackWorkspaceOpen = true
                elseif IsCustomBagRoot(name) then
                    local recordKey = Offhand.Bridges:GetSettingKey("customBagWorkspacePanels")
                    if recordKey then Offhand.db[recordKey] = { [name] = position } end
                end
            end
            if not IsVisible(frame) then needsRestore = true end
        end
    end

    if needsRestore and Offhand.Canvas and Offhand.Canvas.RestorePersistentFrames then
        -- Use the shorter active-lock settlement path. The normal login/reload
        -- restoration remains owned by Canvas and must complete only once.
        Offhand.Canvas:RestorePersistentFrames("lock")
    end
    return needsRestore
end

function Behavior:Refresh()
    self:RefreshCharacterScale()
    self:RestoreLockedWindows()
end

function Behavior:QueueRefresh()
    if self.refreshQueued then return end
    self.refreshQueued = true
    local function Run()
        Behavior.refreshQueued = false
        Behavior:Refresh()
    end
    if C_Timer and C_Timer.After then C_Timer.After(0, Run) else Run() end
end

function Offhand:InitializeWorkspaceBehavior()
    Behavior:Refresh()
    if C_Timer and C_Timer.NewTicker and not Behavior.ticker then
        Behavior.ticker = C_Timer.NewTicker(0.5, function() Behavior:Refresh() end)
    end
end

-- Keep contextual B independent of Blizzard's shared Escape dispatcher.
-- Registering an addon callback sorts that private handler list in addon
-- context and can contaminate even its earlier native casting handler.
local function EnsureGamepadBackOwner(self)
    local owner = self.gamepadBackOwner
    if not owner then
        if not CreateFrame or not RegisterStateDriver then return nil end
        owner = CreateFrame("Frame", "OffhandGamepadWorkspaceBack", UIParent, "SecureHandlerStateTemplate")
        if not owner or not owner.SetAttribute then return nil end
        owner:SetAttribute("_onstate-combat", [[
            if newstate == "combat" then self:ClearBindings() end
        ]])
        RegisterStateDriver(owner, "combat", "[combat] combat; nocombat")
        self.gamepadBackOwner = owner
    end
    return owner
end

local function FooterOwnsBack(panel, footer, groupName)
    return footer and footer.parentFrame == panel and footer.isShown
        and footer.bindings and footer.bindings.name == groupName
end

local function ReadsFalse(query, ...)
    if type(query) ~= "function" then return false end
    local ok, value = pcall(query, ...)
    return ok and not (issecretvalue and issecretvalue(value)) and value == false
end

-- Forever reuses a single click button per key. Match the active binding
-- group, including the map and bag footers that replace SmartNavigation Back.
local function NativeNavigationOwnsBack(key, panel)
    local manager = GamepadSharedUtility and GamepadSharedUtility.InputBindingManager
    local binding = manager and manager.activeBindings and manager.activeBindings[key]
    if not binding or not binding.isActive or binding.type ~= "InputFunctionBinding"
        or not binding.set or not binding.set.name then return false end
    local groupName = binding.set.name
    if panel == WorldMapFrame then
        if FooterOwnsBack(panel, panel.worldMapFooter, groupName) then
            -- Map Back returns from quest details before closing the window.
            local details = QuestMapFrame and QuestMapFrame.DetailsFrame
            return details and ReadsFalse(details.IsShown, details)
        elseif FooterOwnsBack(panel, panel.questLogFooter, groupName) then
            local search = QuestScrollFrame and QuestScrollFrame.SearchBox
            return search and ReadsFalse(search.HasFocus, search)
        end
    elseif panel == ContainerFrameCombinedBags and FooterOwnsBack(panel, panel.gamepadFooter, groupName) then
        -- A held item's Back action is ClearCursor.
        return ReadsFalse(CursorHasItem)
    end
    local group = SmartNavigation and SmartNavigation.navigationBindings
    return group and group.name == groupName
end

-- FrameHidden normally selects the first remaining window. Remember a
-- passive workspace backpack before MerchantFrame opens all bags, then let
-- Blizzard perform the return to gameplay as part of its own close action.
local passiveBag, returnMerchant
local function IsCurrentBackpack(bags, frame)
    if frame == _G.ContainerFrameCombinedBags then
        return frame:IsShown() and not (Offhand.HasCustomBagAddon and Offhand.HasCustomBagAddon())
    end
    return bags:GetVisibleBindingRoot() == frame
end

local function ObserveMerchantFocus(active, manager)
    local merchant = _G.MerchantFrame
    local bags, canvas = Offhand.BagPersistence, Offhand.Canvas
    local frames = manager and manager.shownFrames
    local eligible = active and merchant and not merchant:IsForbidden() and not merchant:IsProtected()
        and bags and not bags.paused and bags.GetVisibleBindingRoot and canvas and canvas.IsFrameOnWorkspace
        and frames and manager.ReturnToPlayerControl and manager.DisableReturnToPlayerControl
    local shown = eligible and merchant:IsShown()
    if returnMerchant then
        if shown and merchant == returnMerchant and manager.focusedFrame == merchant
            and manager.isUIFocused and merchant.returnToPlayerControl == true
            and #frames == 2 and (frames[1] == passiveBag or frames[2] == passiveBag)
            and IsCurrentBackpack(bags, passiveBag)
            and canvas.IsFrameOnWorkspace(passiveBag) then return end
        -- Native frame paging clears the flag itself. Respect that decision.
        if manager and manager.DisableReturnToPlayerControl and not returnMerchant:IsForbidden()
            and not returnMerchant:IsProtected()
            and returnMerchant.returnToPlayerControl == true then
            manager:DisableReturnToPlayerControl(returnMerchant)
        end
        returnMerchant, passiveBag = nil, nil
    end
    if not eligible then passiveBag = nil; return end
    if not shown then
        -- Defer provider and workspace lookups until a merchant actually opens.
        passiveBag = manager.isUIFocused == false and #frames == 1 and frames[1] or nil
        return
    end
    if not passiveBag then return end
    if manager.isUIFocused and manager.focusedFrame == merchant and #frames == 2
        and ((frames[1] == merchant and frames[2] == passiveBag)
            or (frames[2] == merchant and frames[1] == passiveBag))
        and merchant.returnToPlayerControl == nil and IsCurrentBackpack(bags, passiveBag)
        and not passiveBag.dismissOnUnfocus and canvas.IsFrameOnWorkspace(passiveBag) then
        manager:ReturnToPlayerControl(merchant)
        returnMerchant = merchant
    else
        passiveBag = nil
    end
end

-- The native combined bag can own the footer while the merchant is open.
-- Releasing focus there strands the interaction. Route that one hardware
-- press to Blizzard's close button so its panel manager runs normal cleanup.
local merchantClose = "CLICK MerchantFrameCloseButton:LeftButton"
local function WorkspaceBackAction(manager, panel, key)
    local merchant = _G.MerchantFrame
    if panel ~= _G.ContainerFrameCombinedBags or not merchant or merchant:IsForbidden()
        or not merchant:IsShown() then return "TOGGLEUIFOCUS" end
    local frames = manager.shownFrames
    local button = _G.MerchantFrameCloseButton
    if not frames or #frames ~= 2 or not ((frames[1] == panel and frames[2] == merchant)
        or (frames[1] == merchant and frames[2] == panel))
        or merchant:IsProtected() or not button or button:IsForbidden() or button:GetParent() ~= merchant
        or (Offhand.HasCustomBagAddon and Offhand.HasCustomBagAddon()) then return end
    local binding = GamepadSharedUtility.InputBindingManager.activeBindings[key]
    if FooterOwnsBack(panel, panel.gamepadFooter, binding.set.name) then return merchantClose end
end

function Behavior:RefreshGamepadWorkspaceBack()
    if not Offhand.isForever then return false end
    if InCombat() then return false end
    local mainhand = Offhand.Mainhand
    local active = Offhand.db and Offhand.db.enabled
        and Offhand.db.persistentWorkspacePanels ~= false
        and not (Offhand.Bridges and Offhand.Bridges:HasRole("hud.controller"))
        and mainhand and mainhand:IsNativeGamepadInterface()
        and mainhand:GetRect().isSpanned
        and not (Offhand.IsBlizzardInputReserved and Offhand:IsBlizzardInputReserved())
    local panels = active and mainhand:GetShownForeverGamepadWorkspacePanels() or {}
    local menuShown = GameMenuFrame and GameMenuFrame.IsShown and GameMenuFrame:IsShown()

    local focused = GamepadMode and GamepadMode.FrameControlsManager
    pcall(ObserveMerchantFocus, active and not menuShown, focused)
    active = active and #panels > 0 or false
    local focusedFrame = focused and focused.isUIFocused and focused.focusedFrame
    local bindBack = false
    if active and not menuShown then
        for _, panel in ipairs(panels) do
            if panel == focusedFrame and not panel.dismissOnUnfocus then
                local registry = Offhand.CanvasPanelRegistry
                local name = panel.GetName and panel:GetName()
                -- NPC/interaction windows must retain native close and cleanup.
                -- TOGGLEUIFOCUS only releases focus when dismissOnUnfocus is nil.
                local interaction = registry and registry.IsContextBoundPanel
                    and registry.IsContextBoundPanel(name)
                if not interaction then bindBack = true end
                break
            end
        end
    end
    local key = GAMEPAD_FACE_RIGHT or "PAD2"
    local current = bindBack and GetBindingAction and GetBindingAction(key, true)
    bindBack = bindBack and not (issecretvalue and issecretvalue(current)) and NativeNavigationOwnsBack(key, focusedFrame)
        and (current == "CLICK InputFunctionBindingButton_" .. key .. ":LeftButton"
            or (self.gamepadBackBound and current == self.gamepadBackBound))
        and WorkspaceBackAction(focused, focusedFrame, key)
    local owner = self.gamepadBackOwner or (bindBack and EnsureGamepadBackOwner(self))
    if not owner or not SetOverrideBinding or not ClearOverrideBindings then return active end
    if bindBack then
        if self.gamepadBackBound ~= bindBack or current ~= bindBack then
            -- Dispatch the original hardware input straight to Blizzard's
            -- binding. Do not run a native focus method from addon Lua.
            SetOverrideBinding(owner, true, key, bindBack)
            self.gamepadBackBound = bindBack
        end
    elseif self.gamepadBackBound then
        ClearOverrideBindings(owner)
        self.gamepadBackBound = nil
    end
    return active
end

local function ReadDiagnosticString(fn, ...)
    if type(fn) ~= "function" then return "?" end
    local ok, value = pcall(fn, ...)
    if not ok or (issecretvalue and issecretvalue(value)) or type(value) ~= "string" then return "?" end
    return value ~= "" and value or "-"
end

function Behavior:GetGamepadStickDiagnostics()
    local key = GAMEPAD_STICK_LEFT_PRESS or "PADLSTICK"
    -- The gameplay assignment lives in the native controller context. Read
    -- the effective action separately while the panel's bindings are active.
    local ok, context = pcall(self.GetGamepadFocusBindingContext, self)
    local base = "?"
    if ok and not (issecretvalue and issecretvalue(context)) and context ~= nil then
        base = ReadDiagnosticString(GetBindingAction, key, false, context)
    end
    return key .. "=" .. base .. "/" .. ReadDiagnosticString(GetBindingAction, key, true)
end

local function ReadGamepadRoutes(self)
    local focused = GamepadMode and GamepadMode.FrameControlsManager
    if not focused then return "escape:native,back:native,menu:native" end
    local panel, uiFocus = focused.focusedFrame, focused.isUIFocused
    local focusText = issecretvalue and issecretvalue(uiFocus) and "?" or (uiFocus and "UI" or "world")
    local frameName = "?"
    if not (issecretvalue and issecretvalue(panel)) then
        frameName = panel and ReadDiagnosticString(panel.GetName, panel) or "-"
    end
    local routes = {}
    for index = 1, 4 do
        local key = "PAD" .. index
        routes[index] = key .. "=" .. ReadDiagnosticString(GetBindingAction, key, false)
            .. "/" .. ReadDiagnosticString(GetBindingAction, key, true)
    end
    routes[#routes + 1] = self:GetGamepadStickDiagnostics()
    return string.format("escape:native,back:%s,menu:native,focus:%s,frame:%s,combat:%s,base/effective:%s",
        self.gamepadBackBound and not InCombat() and (self.gamepadBackBound == merchantClose and "merchant" or "focus") or "native",
        focusText, frameName,
        InCombat() and "yes" or "no", table.concat(routes, ","))
end

function Behavior:CaptureGamepadCombatBindings()
    -- Opening chat to request diagnostics can itself change UI focus.
    -- Keep one read-only snapshot of the native routes at combat entry.
    self.combatEntryRoutes = ReadGamepadRoutes(self)
end

function Behavior:GetGamepadWorkspaceBackDiagnostics()
    local routes = ReadGamepadRoutes(self)
    if self.combatEntryRoutes then return routes .. " | LastCombatEntry=" .. self.combatEntryRoutes end
    return routes
end

-- A normal Blizzard binding allows keyboard and PAD assignments without
-- reserving or rewriting any of the player's existing controller buttons.
function Behavior:GetGamepadFocusBindingContext()
    if not Offhand.isForever or not C_KeyBindings
        or type(C_KeyBindings.GetBindingContextForAction) ~= "function" then return nil end
    return C_KeyBindings.GetBindingContextForAction("TOGGLEUIFOCUS")
end

function Behavior:GetGamepadFocusBindingKeys()
    local context = self:GetGamepadFocusBindingContext()
    if context == nil or type(GetBindingKey) ~= "function" then return end
    return GetBindingKey("TOGGLEUIFOCUS", nil, context)
end

-- Configure Blizzard's own contextual action. The eventual press must execute
-- the native binding directly, without RunBinding from an addon Lua callback.
function Behavior:AssignGamepadFocusBinding(key, replaceConflict)
    if InCombat() then return false, "combat" end
    local context = self:GetGamepadFocusBindingContext()
    if context == nil or type(SetBinding) ~= "function"
        or type(GetBindingAction) ~= "function" or type(SaveBindings) ~= "function"
        or type(GetCurrentBindingSet) ~= "function" then return false, "unavailable" end
    if type(key) ~= "string" or not key:match("^[%w%-]+$")
        or not key:match("PAD%w+$") then return false, "key" end
    local previous = GetBindingAction(key, nil, context)
    if previous and previous ~= "" and previous ~= "TOGGLEUIFOCUS"
        and not replaceConflict then return false, "conflict", previous end
    if not SetBinding(key, "TOGGLEUIFOCUS", context) then return false, "binding" end
    SaveBindings(GetCurrentBindingSet())
    return true
end

function Offhand_ToggleSettings()
    if not Offhand.Options then return end
    -- Options:Open already toggles the existing panel when it is visible.
    Offhand.Options:Open()
end

-- Forever already owns the complete UI focus transition behind its hidden
-- TOGGLEUIFOCUS binding. Expose a normal, player-assignable Offhand binding
-- that delegates to that native action during the original hardware event.
-- Do not reproduce the transition or inspect FrameControlsManager state here.
function Offhand_ToggleGamepadUIFocus()
    if not Offhand.isForever or not Offhand.db or not Offhand.db.enabled then
        return false, "disabled"
    end

    local mainhand = Offhand.Mainhand
    if not mainhand or type(mainhand.IsNativeGamepadInterface) ~= "function"
        or not mainhand:IsNativeGamepadInterface() then
        return false, "gamepad"
    end

    if type(RunBinding) ~= "function" then return false, "binding" end
    RunBinding("TOGGLEUIFOCUS")
    return true
end

local events = CreateFrame("Frame")
for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD", "PLAYER_REGEN_ENABLED"}) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LEAVING_WORLD" then
        Behavior.enterWorldGeneration = Behavior.enterWorldGeneration + 1
        Behavior.sessionReady = false
        return
    end
    if event == "PLAYER_ENTERING_WORLD" then
        Behavior.enterWorldGeneration = Behavior.enterWorldGeneration + 1
        local generation = Behavior.enterWorldGeneration
        Behavior.sessionReady = false
        local function EnableAfterStartupRestore()
            if generation ~= Behavior.enterWorldGeneration then return end
            Behavior.sessionReady = true
            Behavior:Refresh()
        end
        -- Canvas restores the saved reload state at 0.5 to 2.0 seconds.
        -- Begin active lock enforcement only after those native openers and
        -- Blizzard's own panel settlement have completed.
        if C_Timer and C_Timer.After then
            C_Timer.After(2.25, EnableAfterStartupRestore)
        else
            EnableAfterStartupRestore()
        end
        return
    end
    Behavior:QueueRefresh()
end)
