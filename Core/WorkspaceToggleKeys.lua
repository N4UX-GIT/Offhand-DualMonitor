-- Temporarily mask a keyboard toggle only while its actual window is on Offhand.
-- The first open, explicit close and Mainhand toggle stay with the original owner.
local _, Offhand = ...
local Keys = {}
Offhand.WorkspaceToggleKeys = Keys
local owner, observer, elapsed
local bound, wanted = {}, {}
local assignments, verdicts = {}, {}
local spanned
local locations = setmetatable({}, {__mode = "k"})
local workspaceRevision, mainhandRevision, parentScale
local click = "CLICK OffhandWorkspaceToggleKey:LeftButton"
-- Bag providers add their own inventory toggle actions (MergeProviderActions).
local inventoryAction = {TOGGLEBACKPACK=true, OPENALLBAGS=true}
-- Forever's numbered bindings count from the outermost bag toward the backpack.
local bagIDByAction = {TOGGLEBAG1=4, TOGGLEBAG2=3, TOGGLEBAG3=2, TOGGLEBAG4=1, TOGGLEREAGENTBAG1=5}
for action in pairs(bagIDByAction) do inventoryAction[action] = true end
local providerAction = {}

local function Visible(frame)
    return frame and frame.IsVisible and (not frame.IsForbidden or not frame:IsForbidden()) and frame:IsVisible()
end

local function OnWorkspace(frame, useLastLocation)
    if not Visible(frame) then return false end
    if spanned == nil then
        local metrics = Offhand.Viewport and Offhand.Viewport:GetMetrics()
        spanned = metrics and metrics.isSpanned == true or false
        -- ApplyFullLayout refreshes these bindings before Mainhand publishes
        -- its settled monitor rectangles. A still-open frame can keep the
        -- same UI coordinates while the workspace underneath it changes.
        local api = Offhand.API
        local workspace = api and api.GetWorkspaceGeometryRevision and api.GetWorkspaceGeometryRevision()
        local mainhand = api and api.GetGeometryRevision and api.GetGeometryRevision()
        local scale = UIParent and UIParent:GetEffectiveScale()
        if workspace ~= workspaceRevision or mainhand ~= mainhandRevision or scale ~= parentScale then
            for root in pairs(locations) do locations[root] = nil end
            workspaceRevision, mainhandRevision, parentScale = workspace, mainhand, scale
        end
    end
    if not spanned then return false end
    local x, y, w, h = frame:GetRect()
    local last = locations[frame]
    if not x or not y or not w or not h or w <= 0 or h <= 0 then
        return useLastLocation and last and last.workspace or false
    end
    local scale = frame:GetEffectiveScale()
    if last and last.x == x and last.y == y and last.w == w and last.h == h and last.scale == scale then
        return last.workspace
    end
    local workspace = Offhand.Canvas.IsFrameOnWorkspace(frame)
    locations[frame] = {x=x, y=y, w=w, h=h, scale=scale, workspace=workspace}
    return workspace
end

local function InventoryOnWorkspace(action)
    local id = bagIDByAction[action]
    local bags = Offhand.BagPersistence
    if bags and bags.GetVisibleBindingRoot
        and (id or action == "TOGGLEBACKPACK" or action == "OPENALLBAGS") then
        -- A bag provider can route the stock inventory bindings through its
        -- own root, including the numbered keys (RoutesInventoryBindings).
        local bag = bags:GetVisibleBindingRoot()
        if bag then return OnWorkspace(bag, true) end
    end
    if id then
        local manager = _G.ContainerFrameSettingsManager
        if not manager or not manager.IsUsingCombinedBags then return false end
        if manager:IsUsingCombinedBags(id) then return OnWorkspace(_G.ContainerFrameCombinedBags) end
        -- Blizzard’s enumerator builds its shared frame list on first use.
        -- Inspect only existing roots so that keyboard polling leaves that to Blizzard.
        for index = 1, NUM_CONTAINER_FRAMES or 13 do
            local frame = _G["ContainerFrame" .. index]
            if Visible(frame) and frame.GetID and frame:GetID() == id then
                return OnWorkspace(frame)
            end
        end
        return false
    end
    local bridges = Offhand.Bridges
    -- A bag provider's own toggle action asks for its own window only. This
    -- runs inside ShouldMask's pcall.
    if providerAction[action] then
        return OnWorkspace(bridges and bridges.GetBagToggleFrame and bridges:GetBagToggleFrame(action))
    end
    if bags and Offhand.HasCustomBagAddon and Offhand.HasCustomBagAddon() then
        for _, frame in pairs(bags.frames) do
            if OnWorkspace(frame) then return true end
        end
        -- Each bag provider's inventory window (GetToggleFrame(nil)), in
        -- provider order, with the bridges' own bag frames at order 60.
        local providers = bridges and bridges.GetBagProviders and bridges:GetBagProviders() or {}
        local index = 1
        while providers[index] and providers[index].order < 60 do
            local toggleFrame = providers[index].provider.GetToggleFrame
            if type(toggleFrame) == "function" and OnWorkspace(toggleFrame(nil)) then return true end
            index = index + 1
        end
        if bridges and bridges:IsBagOnWorkspace(OnWorkspace) then return true end
        while providers[index] do
            local toggleFrame = providers[index].provider.GetToggleFrame
            if type(toggleFrame) == "function" and OnWorkspace(toggleFrame(nil)) then return true end
            index = index + 1
        end
    end
    if Visible(_G.ContainerFrameCombinedBags) then return OnWorkspace(_G.ContainerFrameCombinedBags) end
    local found = false
    for n = 1, NUM_CONTAINER_FRAMES or 13 do
        local frame = _G["ContainerFrame" .. n]
        if Visible(frame) and frame.GetID then
            local id = frame:GetID()
            if type(id) == "number" and id >= 0 and id <= (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4)
                and (action == "OPENALLBAGS" or id == 0) then
                -- With bags on both screens, preserve the native all-bags toggle.
                if not OnWorkspace(frame) then return false end
                found = true
            end
        end
    end
    return found
end

function Keys:Available()
    return Offhand.isForever and type(GetBindingKey) == "function" and type(GetBindingAction) == "function"
        and type(SetOverrideBindingClick) == "function" and type(ClearOverrideBindings) == "function"
        and type(RegisterStateDriver) == "function"
end

local function ShouldMask(action, gamepadBagOnly)
    if gamepadBagOnly then
        -- ReadKeys excludes PAD inputs. Limit this exception to stock inventory
        -- keys routed through the visible, opted-in replacement backpack.
        if not inventoryAction[action] or providerAction[action] then return false end
        local bags = Offhand.BagPersistence
        return bags and bags.GetVisibleBindingRoot and OnWorkspace(bags:GetVisibleBindingRoot(true), true)
    end
    if action == "TOGGLEWORLDMAP" then return OnWorkspace(WorldMapFrame) end
    return InventoryOnWorkspace(action)
end

local function ReadKeys(action)
    for _, key in ipairs({GetBindingKey(action)}) do
        -- Match the input token, so NUMPAD keys remain keyboard bindings.
        if key ~= "ESCAPE" and not key:match("%f[%w]PAD%w+$") then
            assignments[key] = action
        end
    end
end

local function UpdateBindings()
    if InCombatLockdown() then return end
    for key in pairs(wanted) do wanted[key] = nil end
    for action in pairs(verdicts) do verdicts[action] = nil end
    spanned = nil
    local db = Offhand.db
    if db and db.enabled and (db.keepMapToggleOpen or db.keepBagToggleOpen)
        and not (Offhand.Bridges and Offhand.Bridges:HasRole("hud.controller"))
        and not Offhand._displayGeometryTransitionActive and not Offhand._loggingOut
        and Offhand.Canvas
        and not (Offhand.IsBlizzardInputReserved and Offhand:IsBlizzardInputReserved())
        and not (EditModeManagerFrame and EditModeManagerFrame.IsEditModeActive and EditModeManagerFrame:IsEditModeActive()) then
        local gamepadBagOnly = not Offhand.Canvas.CanManagePanelsFromAddon()
        -- Geometry is checked at the ownership boundary for each shown root.
        for key, action in pairs(assignments) do
            local current = GetBindingAction(key, true)
            if current == click then current = bound[key] end
            if current == action or (inventoryAction[action] and inventoryAction[current]) then
                -- In Gamepad UI all stock inventory keys share one root.
                local route = gamepadBagOnly and inventoryAction[current] and not providerAction[current]
                    and "OPENALLBAGS" or current
                if verdicts[route] == nil then
                    local ok, value = pcall(ShouldMask, current, gamepadBagOnly)
                    verdicts[route] = ok and value == true
                end
                if verdicts[route] then wanted[key] = current end
            end
        end
    end
    local changed = false
    for key, action in pairs(bound) do if wanted[key] ~= action then changed = true end end
    for key, action in pairs(wanted) do
        if bound[key] ~= action or GetBindingAction(key, true) ~= click then changed = true end
    end
    if not changed then return end
    if not owner then
        owner = CreateFrame("Button", "OffhandWorkspaceToggleKey", UIParent, "SecureHandlerStateTemplate")
        owner:SetAttribute("_onstate-combat", [[if newstate == "combat" then self:ClearBindings() end]])
        RegisterStateDriver(owner, "combat", "[combat] combat; nocombat")
    end
    ClearOverrideBindings(owner)
    bound, wanted = wanted, bound
    for key in pairs(bound) do SetOverrideBindingClick(owner, true, key, "OffhandWorkspaceToggleKey", "LeftButton") end
end

local function Poll(_, delta)
    elapsed = elapsed + delta
    if elapsed >= 0.05 then elapsed = 0; UpdateBindings() end
end

-- Adds the bag providers' toggle actions (bridges load after this file).
local function MergeProviderActions()
    local bridges = Offhand.Bridges
    if not bridges or type(bridges.GetBagToggleActions) ~= "function" then return end
    for _, action in ipairs(bridges:GetBagToggleActions()) do
        inventoryAction[action] = true
        providerAction[action] = true
    end
end

function Keys:Update(frame)
    if frame and not Visible(frame) then locations[frame] = nil end
    if observer then UpdateBindings() end
end

local function EnsureObserver()
    if observer then return true end
    if not Keys:Available() then return false end
    observer = CreateFrame("Frame")
    for _, event in ipairs({"PLAYER_ENTERING_WORLD", "UPDATE_BINDINGS", "PLAYER_REGEN_ENABLED", "BAG_UPDATE_DELAYED",
        "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED"}) do
        observer:RegisterEvent(event)
    end
    observer:SetScript("OnEvent", function(_, event)
        if event == "BAG_UPDATE_DELAYED" then Keys:Update() else Keys:Refresh() end
    end)
    return true
end

local trackingInventory
function Keys:Refresh()
    if not EnsureObserver() then return end
    MergeProviderActions()
    for frame in pairs(locations) do locations[frame] = nil end
    local db = Offhand.db
    local active = db and db.enabled and (db.keepMapToggleOpen or db.keepBagToggleOpen)
    local trackInventory = active and db.keepBagToggleOpen
    if not InCombatLockdown() then
        local bags = Offhand.BagPersistence
        if trackInventory and not trackingInventory and bags and bags.RoutesInventoryBindings
            and bags:RoutesInventoryBindings() then
            bags:Discover(true)
        end
        trackingInventory = trackInventory
    end
    for key in pairs(assignments) do assignments[key] = nil end
    if active then
        if db.keepMapToggleOpen then ReadKeys("TOGGLEWORLDMAP") end
        if db.keepBagToggleOpen then for action in pairs(inventoryAction) do ReadKeys(action) end end
    end
    observer:SetScript("OnUpdate", active and Poll or nil)
    elapsed = 0
    UpdateBindings()
end

EnsureObserver()
