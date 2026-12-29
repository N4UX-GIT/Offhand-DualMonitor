-- Forever native Gamepad presentation adapters and their owned state.
local _, Offhand = ...
local Mainhand = assert(Offhand.Mainhand, "Offhand Mainhand geometry must load before Gamepad adapters")
local Geometry = assert(Offhand.MainhandGeometry, "Offhand Mainhand geometry must load before Gamepad adapters")
local Compatibility = assert(Offhand.MainhandCompatibility, "Offhand Mainhand compatibility must load before Gamepad adapters")
local Number = Geometry.Number
local IsPlayerCombatRestricted = Geometry.IsPlayerCombatRestricted
local NativeGamepadInterface = Compatibility.IsNativeGamepadInterface

-- An external controller addon owns the protected controller HUD.
local function HasExternalController()
    return Offhand.Bridges and Offhand.Bridges:HasRole("hud.controller") or false
end

local gamepadMainMenuController
local gamepadMainMenuFrame
local gamepadMainMenuState = setmetatable({}, { __mode = "k" })
local gamepadMainMenuStatus = "unavailable"
local gamepadReticleStatus = "unavailable"
local gamepadLootStatus = "unavailable"
local catalogShopStatus
local gamepadDestinationPanelState = setmetatable({}, { __mode = "k" })
local gamepadDestinationPanelStatus = {}
local gamepadDestinationDragHandles = setmetatable({}, { __mode = "k" })
local fullscreenMapState
local ownerWindowedLayout
local GAMEPAD_INTERFACE_SETTLE_SECONDS = 1.0
local GAMEPAD_ACTIVE_PANEL_INTERVAL = 0.05
local GAMEPAD_INACTIVE_PANEL_INTERVAL = 0.20
local GAMEPAD_MAP_SCALE_MIN = 0.50
local GAMEPAD_MAP_SCALE_MAX = 2.50
local GAMEPAD_MAP_SCALE_STEP = 0.05

-- Forever's native radial Main Menu is not part of Edit Mode. It is also a
-- gamepad input surface, so Offhand must not install scripts, hooks, fields, or
-- handlers anywhere in its Blizzard-owned tree. Locate its visual container
-- from Blizzard's localized labels, then let one addon-owned observer adjust
-- only that container's root anchor outside combat. Protected roots use a
-- direct UIParent anchor instead of depending on an addon-owned frame.
local gamepadMainMenuGlobalNames = {
    "GamepadRadial",
    "GamepadMainMenuFrame", "GamepadMenuFrame", "GamepadRadialMenuFrame",
    "GamepadMenuRadialFrame", "MainMenuRadialFrame", "GamepadRadialFrame",
}

local function IsReadableMenuText(value)
    -- GetText can succeed while returning a secret string from an unrelated
    -- unit/resource frame. Check before comparing it or using it as a key.
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, value)
        if not ok or secret then return false end
    end
    return type(value) == "string" and value ~= ""
end

local function GamepadMainMenuTextSets()
    local titles = {}
    local options = {}
    local function Add(set, value)
        if IsReadableMenuText(value) then set[value] = true end
    end
    Add(titles, _G.FRAME_LABEL_MAIN_MENU)
    Add(titles, "Main Menu")
    for _, key in ipairs({
        "RADIAL_LABEL_GAME_MENU", "RADIAL_LABEL_QUEST_MAPS",
        "RADIAL_LABEL_PROFESSIONS", "RADIAL_LABEL_SPELLBOOK",
        "RADIAL_LABEL_TARGET_EMOTES",
    }) do
        Add(options, _G[key])
    end
    Add(options, "Game Menu")
    Add(options, "Quest & Maps")
    Add(options, "Professions")
    Add(options, "Spellbook")
    Add(options, "Emotes")
    return titles, options
end

local function FrameParent(frame)
    if not frame or type(frame.GetParent) ~= "function" then return nil end
    local ok, parent = pcall(frame.GetParent, frame)
    return ok and parent or nil
end

local function FrameDimensions(frame)
    if not frame or type(frame.GetWidth) ~= "function"
        or type(frame.GetHeight) ~= "function" then return nil end
    local okW, width = pcall(frame.GetWidth, frame)
    local okH, height = pcall(frame.GetHeight, frame)
    if not okW or not okH then return nil end
    return Number(width), Number(height)
end

local function IsEligibleGamepadMenuContainer(frame)
    if not frame or frame == UIParent or type(frame.ClearAllPoints) ~= "function"
        or type(frame.SetPoint) ~= "function" then return false end
    if type(frame.IsForbidden) == "function" then
        local ok, forbidden = pcall(frame.IsForbidden, frame)
        if not ok or forbidden then return false end
    end
    local width, height = FrameDimensions(frame)
    local rect = Mainhand:GetRect()
    local parentWidth = UIParent and UIParent.GetWidth and UIParent:GetWidth() or rect.width
    local parentHeight = UIParent and UIParent.GetHeight and UIParent:GetHeight() or rect.height
    return width and height and width >= 280 and height >= 280
        and width <= parentWidth * 1.05
        and height <= parentHeight * 1.05
end

local function IsProtectedGamepadMenuContainer(frame)
    if not frame or type(frame.IsProtected) ~= "function" then return false end
    local ok, protected = pcall(frame.IsProtected, frame)
    return ok and protected and true or false
end

local function FindEligibleAncestor(frame)
    local depth = 0
    while frame and frame ~= UIParent and depth < 12 do
        if IsEligibleGamepadMenuContainer(frame) then return frame end
        frame = FrameParent(frame)
        depth = depth + 1
    end
end

local function LowestCommonAncestor(first, second)
    local ancestors = {}
    local depth = 0
    while first and depth < 16 do
        ancestors[first] = true
        first = FrameParent(first)
        depth = depth + 1
    end
    depth = 0
    while second and depth < 16 do
        if ancestors[second] then return second end
        second = FrameParent(second)
        depth = depth + 1
    end
end

local function FindLabeledGamepadMainMenu(includeHidden)
    local titles, options = GamepadMainMenuTextSets()
    local titleOwners, optionOwners = {}, {}
    local seen, visited = {}, 0

    local function IsVisible(frame)
        if includeHidden then return true end
        if not frame or frame == UIParent or type(frame.IsShown) ~= "function" then
            return true
        end
        local ok, shown = pcall(frame.IsShown, frame)
        return ok and shown and true or false
    end

    local function InspectText(owner, object)
        if not object or type(object.GetText) ~= "function" then return end
        local ok, value = pcall(object.GetText, object)
        if not ok or not IsReadableMenuText(value) then return end
        if titles[value] then titleOwners[#titleOwners + 1] = owner end
        if options[value] then optionOwners[#optionOwners + 1] = owner end
    end

    local function Walk(frame, depth)
        if not frame or seen[frame] or depth > 14 or visited >= 5000
            or not IsVisible(frame) then return end
        seen[frame] = true
        visited = visited + 1
        InspectText(frame, frame)
        if type(frame.GetRegions) == "function" then
            local regions = { pcall(frame.GetRegions, frame) }
            if regions[1] then
                for index = 2, #regions do InspectText(frame, regions[index]) end
            end
        end
        if type(frame.GetChildren) == "function" then
            local children = { pcall(frame.GetChildren, frame) }
            if children[1] then
                -- Load-on-demand Gamepad overlays are normally among the most
                -- recently created UIParent children. Search in reverse order
                -- so the bounded scan reaches the visible radial before older
                -- action bars, unit frames, and addon trees consume the budget.
                for index = #children, 2, -1 do Walk(children[index], depth + 1) end
            end
        end
    end

    local function CandidateFromLabels()
        for _, titleOwner in ipairs(titleOwners) do
            for _, optionOwner in ipairs(optionOwners) do
                local candidate = FindEligibleAncestor(LowestCommonAncestor(titleOwner, optionOwner))
                    or FindEligibleAncestor(optionOwner)
                    or FindEligibleAncestor(titleOwner)
                if candidate then return candidate end
            end
        end
    end

    Walk(UIParent, 0)
    local candidate = CandidateFromLabels()
    if candidate then return candidate end

    -- Some Forever builds do not expose the radial through UIParent's direct
    -- child traversal even though its frames are globally enumerable. This
    -- fallback inspects visible frames only and does not recurse into their
    -- trees, keeping the late-overlay discovery bounded.
    if type(EnumerateFrames) == "function" then
        local current
        for _ = 1, 15000 do
            local ok, nextFrame = pcall(EnumerateFrames, current)
            if not ok or not nextFrame then break end
            current = nextFrame
            if not seen[current] and IsVisible(current) then
                seen[current] = true
                InspectText(current, current)
                if type(current.GetRegions) == "function" then
                    local regions = { pcall(current.GetRegions, current) }
                    if regions[1] then
                        for index = 2, #regions do
                            InspectText(current, regions[index])
                        end
                    end
                end
            end
        end
        return CandidateFromLabels()
    end
end

local function FindGamepadMainMenuFrame(includeHidden)
    if gamepadMainMenuFrame then return gamepadMainMenuFrame end
    for _, name in ipairs(gamepadMainMenuGlobalNames) do
        local candidate = _G[name]
        if IsEligibleGamepadMenuContainer(candidate) then
            gamepadMainMenuFrame = candidate
            gamepadMainMenuStatus = "located:" .. name
            return candidate
        end
    end
    local candidate = FindLabeledGamepadMainMenu(includeHidden)
    if candidate then
        gamepadMainMenuFrame = candidate
        local name = candidate.GetName and candidate:GetName()
        gamepadMainMenuStatus = "located:" .. (name or "anonymous")
        return candidate
    end
    gamepadMainMenuStatus = "not-found"
end

local function CaptureGamepadMainMenuPoints(frame)
    local state = gamepadMainMenuState[frame]
    if state then return state end
    state = { points = {} }
    if type(frame.GetNumPoints) == "function" and type(frame.GetPoint) == "function" then
        local ok, count = pcall(frame.GetNumPoints, frame)
        if ok then
            for index = 1, count do
                local point = { pcall(frame.GetPoint, frame, index) }
                if point[1] then
                    state.points[#state.points + 1] = {
                        point[2], point[3], point[4], point[5] or 0, point[6] or 0,
                    }
                end
            end
        end
    end
    gamepadMainMenuState[frame] = state
    return state
end

local function RestoreGamepadMainMenu(frame, state)
    if not state or not state.applied or IsPlayerCombatRestricted() then return false end
    if #state.points == 0 then return false end
    local applied = state.applied
    if type(frame.GetNumPoints) == "function" and type(frame.GetPoint) == "function" then
        local okCount, count = pcall(frame.GetNumPoints, frame)
        local okPoint, point, relativeTo, relativePoint, x, y =
            pcall(frame.GetPoint, frame, 1)
        local ownsAnchor = okCount and count == 1 and okPoint
            and point == "CENTER" and relativeTo == applied.relativeTo
            and relativePoint == "CENTER"
            and math.abs((x or 0) - applied.x) < 0.01
            and math.abs((y or 0) - applied.y) < 0.01
        if not ownsAnchor then
            state.applied = nil
            gamepadMainMenuStatus = "ownership-changed"
            return false
        end
    end
    local ok = pcall(function()
        frame:ClearAllPoints()
        for _, point in ipairs(state.points) do
            frame:SetPoint(point[1], point[2], point[3], point[4], point[5])
        end
    end)
    if not ok then
        gamepadMainMenuStatus = "restore-blocked"
        return false
    end
    state.applied = nil
    gamepadMainMenuStatus = "native"
    return true
end

function Mainhand:CenterForeverGamepadMainMenu()
    if not Offhand.isForever or HasExternalController() then return false, "unsupported" end
    local frame = FindGamepadMainMenuFrame()
    if not frame then return false, "not-found" end
    local state = CaptureGamepadMainMenuPoints(frame)
    if #state.points == 0 then
        gamepadMainMenuStatus = "unanchored"
        return false, "unanchored"
    end
    local rect = self:GetRect()
    local active = Offhand.db and Offhand.db.enabled and rect.isSpanned
        and NativeGamepadInterface()
    if not active then
        RestoreGamepadMainMenu(frame, state)
        return false, "inactive"
    end
    if IsPlayerCombatRestricted() then return false, "combat" end
    if not IsEligibleGamepadMenuContainer(frame) then return false, "restricted" end
    local relativeTo, x, y
    if IsProtectedGamepadMenuContainer(frame) then
        local parentWidth = UIParent and UIParent.GetWidth and UIParent:GetWidth() or 0
        local parentHeight = UIParent and UIParent.GetHeight and UIParent:GetHeight() or 0
        local frameScale = frame.GetEffectiveScale and frame:GetEffectiveScale() or 1
        local parentScale = UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1
        if not Number(frameScale) or not Number(parentScale)
            or frameScale <= 0 or parentScale <= 0 then return false, "scale" end
        relativeTo = UIParent
        x = (rect.left + rect.right - parentWidth) / 2
        y = (rect.bottom + rect.top - parentHeight) / 2
        x = x / (frameScale / parentScale)
        y = y / (frameScale / parentScale)
    else
        relativeTo = self:CreateAnchor()
        x, y = 0, 0
        if not relativeTo then return false, "anchor" end
    end
    local correct = false
    if type(frame.GetNumPoints) == "function" and type(frame.GetPoint) == "function" then
        local okCount, count = pcall(frame.GetNumPoints, frame)
        local okPoint, point, currentRelativeTo, relativePoint, currentX, currentY =
            pcall(frame.GetPoint, frame, 1)
        correct = okCount and count == 1 and okPoint and point == "CENTER"
            and currentRelativeTo == relativeTo and relativePoint == "CENTER"
            and math.abs((currentX or 0) - x) < 0.01
            and math.abs((currentY or 0) - y) < 0.01
    end
    if not correct then
        local ok = pcall(function()
            frame:ClearAllPoints()
            frame:SetPoint("CENTER", relativeTo, "CENTER", x, y)
        end)
        if not ok then
            gamepadMainMenuStatus = "move-blocked"
            return false, "restricted"
        end
    end
    state.applied = { relativeTo = relativeTo, x = x, y = y }
    local name = frame.GetName and frame:GetName()
    gamepadMainMenuStatus = "centered:" .. (name or "anonymous")
    return true
end

function Mainhand:GetForeverGamepadMainMenuDiagnostics()
    return gamepadMainMenuStatus
end

-- Native Gamepad navigation opens these destinations at fixed UIParent
-- anchors and does not expose them through Edit Mode. Keep their native input,
-- focus, visibility, and close behavior intact. The adapter only translates a
-- shown root to the physical Mainhand center from an addon-owned observer.
-- Protected roots are denied except for the explicit position-only allowlist
-- below. Their drag surface remains an addon-owned UIParent sibling and only
-- commits the same permitted root-anchor operation after a hardware gesture.
-- LootFrame is intentionally absent: it has a separate bounded, real-loot
-- bounds correction below. Its Edit Mode and FocusGamepad paths remain native.
local gamepadDestinationPanelNames = {
    "CharacterFrame",
    "WorldMapFrame",
    "FlightMapFrame",
    "TaxiFrame",
    "PlayerSpellsFrame",
    "ProfessionsBookFrame",
    "ProfessionsFrame",
    "TradeSkillFrame",
    "CraftFrame",
    "ChannelFrame",
    "QuestFrame",
    "QuestLogFrame",
    "GossipFrame",
    "MerchantFrame",
    "MailFrame",
    "OpenMailFrame",
    "BankFrame",
    "GuildBankFrame",
    "ClassTrainerFrame",
    "PetStableFrame",
    "StableFrame",
    "InspectFrame",
    "TradeFrame",
    "DressUpFrame",
    "ItemTextFrame",
    "GuildRegistrarFrame",
    "TabardFrame",
    "AuctionHouseFrame",
    "AuctionFrame",
    "CooldownViewerSettings",
    "ContainerFrameCombinedBags",
    "ContainerFrame1",
    "LegacySystemFrame",
    "FriendsFrame",
    "GuildFrame",
    "CommunitiesFrame",
    "PVEFrame",
    "LFGParentFrame",
    "AchievementFrame",
    "CollectionsJournal",
    "EncounterJournal",
    "MacroFrame",
    "CalendarFrame",
    "SettingsPanel",
    "InterfaceOptionsFrame",
    "VideoOptionsFrame",
    "AudioOptionsFrame",
    "AddonList",
    "HelpFrame",
}

-- FriendsFrame is the ordinary root, but Forever builds have also exposed the
-- same shown Social surface through one of these compatibility names. Resolve
-- only the first shown candidate so Offhand never reanchors both a wrapper and
-- its child in the same pass.
local gamepadDestinationPanelAliases = {
    FriendsFrame = { "SocialUIFrame", "FriendsListFrame", "SocialFrame" },
}

-- These Gamepad destinations have protected roots, but Forever does not
-- provide an Edit Mode system or a public placement API for either window.
-- Moving only the root anchor out of combat is the smallest useful exception:
-- do not add scripts or children and do not make the frame itself movable.
local protectedGamepadDestinationPositionNames = {
    PlayerSpellsFrame = true,
    FlightMapFrame = true,
    ProfessionsBookFrame = true,
    ProfessionsFrame = true,
    ChannelFrame = true,
    QuestFrame = true,
    GossipFrame = true,
    LegacySystemFrame = true,
    FriendsFrame = true,
    SocialUIFrame = true,
    CommunitiesFrame = true,
    LFGParentFrame = true,
    CollectionsJournal = true,
}

local function IsNativeBagDestinationName(name)
    return name == "ContainerFrameCombinedBags" or name == "ContainerFrame1"
end

local function ResolveGamepadDestinationPanel(name)
    local primary = _G[name]
    if primary and primary.IsShown and primary:IsShown() then return primary, true end
    local aliases = gamepadDestinationPanelAliases[name]
    if aliases then
        for _, alias in ipairs(aliases) do
            local candidate = _G[alias]
            if candidate and candidate.IsShown and candidate:IsShown() then
                return candidate, true
            end
        end
    end
    return primary, false
end

local function IsProtectedGamepadDestinationPositionName(name)
    return name and protectedGamepadDestinationPositionNames[name] == true
end

local function IsUsableGamepadDestinationPanel(frame, suppliedName)
    if not frame or frame == UIParent or type(frame.ClearAllPoints) ~= "function"
        or type(frame.SetPoint) ~= "function" then return false, "invalid" end
    if Offhand.IsBridgeParkedPanel then
        local parked, reason = Offhand.IsBridgeParkedPanel(frame)
        if parked then return false, reason end
    end
    if type(frame.IsForbidden) == "function" then
        local ok, forbidden = pcall(frame.IsForbidden, frame)
        if not ok or forbidden then return false, "forbidden" end
    end
    if type(frame.IsProtected) == "function" then
        local ok, protected = pcall(frame.IsProtected, frame)
        if not ok or protected then
            local name = suppliedName or (frame.GetName and frame:GetName())
            if not ok or not IsProtectedGamepadDestinationPositionName(name) then
                return false, "protected"
            end
            return true, "protected-position"
        end
    end
    return true
end

local function CanDragGamepadDestinationPanel(frame, suppliedName)
    if not frame then return false end
    local name = suppliedName or (frame.GetName and frame:GetName())
    if type(frame.IsProtected) == "function" then
        local ok, protected = pcall(frame.IsProtected, frame)
        if not ok then return false end
        if protected then
            return IsProtectedGamepadDestinationPositionName(name)
        end
    end
    return true
end

local function CaptureDestinationPanelPoints(frame)
    local state = gamepadDestinationPanelState[frame]
    if state then return state end
    state = { points = {} }
    if type(frame.IsClampedToScreen) == "function" then
        local ok, clamped = pcall(frame.IsClampedToScreen, frame)
        if ok then
            state.clampedKnown = true
            state.clamped = clamped and true or false
        end
    end
    if type(frame.GetNumPoints) == "function" and type(frame.GetPoint) == "function" then
        local ok, count = pcall(frame.GetNumPoints, frame)
        if ok then
            for index = 1, count do
                local point = { pcall(frame.GetPoint, frame, index) }
                if point[1] then
                    state.points[#state.points + 1] = {
                        point[2], point[3], point[4], point[5] or 0, point[6] or 0,
                    }
                end
            end
        end
    end
    gamepadDestinationPanelState[frame] = state
    return state
end

local function RestoreDestinationPanel(frame, state, name)
    if not state or not state.applied or IsPlayerCombatRestricted() then return false end
    local usable, reason = IsUsableGamepadDestinationPanel(frame, name)
    if not usable or #state.points == 0 then return false, reason or "unanchored" end
    local ownsAnchor = false
    if type(frame.GetNumPoints) == "function" and type(frame.GetPoint) == "function" then
        local okCount, count = pcall(frame.GetNumPoints, frame)
        local okPoint, point, relativeTo, relativePoint, x, y = pcall(frame.GetPoint, frame, 1)
        ownsAnchor = okCount and count == 1 and okPoint and point == "CENTER"
            and relativeTo == UIParent and relativePoint == "CENTER"
            and math.abs((x or 0) - state.applied.x) < 0.01
            and math.abs((y or 0) - state.applied.y) < 0.01
    end
    if not ownsAnchor then
        state.applied = nil
        return false, "ownership-changed"
    end
    local ok = pcall(function()
        frame:ClearAllPoints()
        for _, point in ipairs(state.points) do
            frame:SetPoint(point[1], point[2], point[3], point[4], point[5])
        end
        if not IsProtectedGamepadDestinationPositionName(name)
            and state.clampedKnown and frame.SetClampedToScreen then
            frame:SetClampedToScreen(state.clamped)
        end
    end)
    if not ok then return false, "restore-blocked" end
    state.applied = nil
    return true, "native"
end

local function DestinationPanelCenter()
    local rect = Mainhand:GetRect()
    local parentWidth = UIParent and UIParent.GetWidth and UIParent:GetWidth() or 0
    local parentHeight = UIParent and UIParent.GetHeight and UIParent:GetHeight() or 0
    return rect, (rect.left + rect.right - parentWidth) / 2,
        (rect.bottom + rect.top - parentHeight) / 2
end

local function DestinationPanelOffset(name, state)
    local offsets = type(OffhandCharDB) == "table"
        and OffhandCharDB.foreverGamepadPanelOffsets or nil
    local saved = offsets and offsets[name] or nil
    local x = saved and Number(saved.x) or nil
    local y = saved and Number(saved.y) or nil
    if x and y then return x, y end
    local transient = state and state.offset or nil
    return transient and Number(transient.x) or 0,
        transient and Number(transient.y) or 0
end

local function SaveDestinationPanelOffset(name, state, x, y)
    x, y = Number(x) or 0, Number(y) or 0
    state.offset = { x = x, y = y }
    if type(OffhandCharDB) ~= "table" then return end
    OffhandCharDB.foreverGamepadPanelOffsets =
        OffhandCharDB.foreverGamepadPanelOffsets or {}
    OffhandCharDB.foreverGamepadPanelOffsets[name] = { x = x, y = y }
end

local function CenterDestinationPanel(frame, suppliedName, verticalFraction)
    local usable, reason = IsUsableGamepadDestinationPanel(frame, suppliedName)
    if not usable then return false, reason end
    local state = CaptureDestinationPanelPoints(frame)
    if #state.points == 0 then return false, "unanchored" end
    local rect, x, y = DestinationPanelCenter()
    if not rect.isSpanned then return false, "span" end
    local name = suppliedName or (frame.GetName and frame:GetName())
    if verticalFraction then
        y = y + (verticalFraction - 0.5) * rect.height
    else
        local offsetX, offsetY = DestinationPanelOffset(name, state)
        x, y = x + offsetX, y + offsetY
    end
    local frameScale = frame.GetEffectiveScale and frame:GetEffectiveScale() or 1
    local parentScale = UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1
    if not Number(frameScale) or not Number(parentScale)
        or frameScale <= 0 or parentScale <= 0 then return false, "scale" end
    x = x / (frameScale / parentScale)
    y = y / (frameScale / parentScale)

    local correct = false
    if type(frame.GetNumPoints) == "function" and type(frame.GetPoint) == "function" then
        local okCount, count = pcall(frame.GetNumPoints, frame)
        local okPoint, point, relativeTo, relativePoint, currentX, currentY =
            pcall(frame.GetPoint, frame, 1)
        correct = okCount and count == 1 and okPoint and point == "CENTER"
            and relativeTo == UIParent and relativePoint == "CENTER"
            and math.abs((currentX or 0) - x) < 0.01
            and math.abs((currentY or 0) - y) < 0.01
    end
    if not correct then
        local ok = pcall(function()
            if not IsProtectedGamepadDestinationPositionName(name)
                and frame.SetClampedToScreen then frame:SetClampedToScreen(false) end
            frame:ClearAllPoints()
            frame:SetPoint("CENTER", UIParent, "CENTER", x, y)
        end)
        if not ok then return false, "move-blocked" end
        if name == "PlayerSpellsFrame" and Offhand.PopupBounds then
            Offhand.PopupBounds:RefreshMovedSpellBookTooltip(frame)
        end
    end
    state.applied = { x = x, y = y }
    if IsNativeBagDestinationName(name) then
        state.nativeInitialized = true
        state.nativeBagScale = frameScale
        state.nativeBagParentScale = parentScale
    end
    return true, "centered"
end

local function RepairCombatBagDestination(frame, state)
    local bags = Offhand.CanvasForeverBags
    if not state or not state.applied then return false, "combat-bag-uninitialized" end
    if not bags or not bags.CanRepairCombatAnchor
        or not bags.CanRepairCombatAnchor(frame, state) then
        return false, "combat-bag-restricted"
    end
    local plain = bags.IsPlainValue
    local function Finite(value)
        return plain(value) and type(value) == "number" and value == value
            and math.abs(value) ~= math.huge
    end
    local x, y = state.applied.x, state.applied.y
    if not Finite(x) or not Finite(y) then return false, "combat-bag-position" end
    local scaleOK, scale = pcall(frame.GetEffectiveScale, frame)
    local parentOK, parentScale = pcall(UIParent.GetEffectiveScale, UIParent)
    if not scaleOK or not parentOK or not Finite(scale) or not Finite(parentScale)
        or scale <= 0 or parentScale <= 0 or scale ~= state.nativeBagScale
        or parentScale ~= state.nativeBagParentScale then return false, "combat-bag-scale" end
    local function Matches()
        local okCount, count = pcall(frame.GetNumPoints, frame)
        local ok, point, relative, relativePoint, currentX, currentY = pcall(frame.GetPoint, frame, 1)
        if not okCount or not Finite(count) or count < 1 or not ok or not plain(point)
            or not plain(relative) or not plain(relativePoint) or not Finite(currentX)
            or not Finite(currentY) then return nil end
        return count == 1 and point == "CENTER" and relative == UIParent and relativePoint == "CENTER"
            and math.abs(currentX - x) < 0.01 and math.abs(currentY - y) < 0.01
    end
    local matches = Matches()
    if matches == nil then return false, "combat-bag-anchor" end
    if not matches then
        -- Restore only the last out-of-combat root anchor. Do not run ordinary
        -- centering, clamping, chrome, open/close, drag or persistence in combat.
        local ok = pcall(function()
            frame:ClearAllPoints()
            frame:SetPoint("CENTER", UIParent, "CENTER", x, y)
        end)
        if not ok or not Matches() then
            state.combatPlacementFailed = true
            return false, "combat-bag-move-blocked"
        end
    end
    return true, "combat-bag-positioned"
end

local function ReadAnchors(frame)
    local anchors = {}
    for index = 1, frame:GetNumPoints() do
        anchors[index] = { frame:GetPoint(index) }
    end
    return anchors
end

local function OwnsFullscreenBox(frame, region, x, y)
    if frame:GetNumPoints() ~= 2 then return false end
    local lower, lowerRegion, lowerPoint, lowerX, lowerY = frame:GetPoint(1)
    local upper, upperRegion, upperPoint, upperX, upperY = frame:GetPoint(2)
    return lower == "BOTTOMLEFT" and lowerRegion == region and lowerPoint == lower
        and upper == "TOPRIGHT" and upperRegion == region and upperPoint == upper
        and math.abs((lowerX or 0) - x) < 0.01 and math.abs((lowerY or 0) - y) < 0.01
        and math.abs((upperX or 0) + x) < 0.01 and math.abs((upperY or 0) + y) < 0.01
end

local function SetFullscreenBox(frame, region, x, y)
    frame:ClearAllPoints()
    frame:SetPoint("BOTTOMLEFT", region, "BOTTOMLEFT", x, y)
    frame:SetPoint("TOPRIGHT", region, "TOPRIGHT", -x, -y)
end

local function RestoreFullscreenBox(frame, anchors)
    frame:ClearAllPoints()
    for _, point in ipairs(anchors) do frame:SetPoint(unpack(point, 1, 5)) end
end

local function IsMapOnWorkspace(map)
    local canvas = Offhand.Canvas
    if not canvas or not canvas.IsFrameOnWorkspace then return false end
    local ok, workspace = pcall(canvas.IsFrameOnWorkspace, map)
    return ok and workspace
end

-- The windowed workspace layout a fullscreen-handling map owner leaves
-- behind, read before it maximizes the map.
local function ReadOwnerWindowedLayout(map)
    if not IsMapOnWorkspace(map) then return nil end
    local ok, layout = pcall(function()
        local anchors, width, height = ReadAnchors(map), map:GetWidth(), map:GetHeight()
        if #anchors == 0 or width <= 0 or height <= 0 then return end
        return { map = map, anchors = anchors, width = width, height = height }
    end)
    return ok and layout or nil
end

local function UpdateFullscreenMap(map, maximized, active, inCombat, ownerHandlesFullscreen, windowHeld)
    if inCombat then return "combat" end
    local state = fullscreenMapState
    local ok, status = pcall(function()
        if state and (not active or not maximized or state.map ~= map
            or state.ownerHandlesFullscreen ~= ownerHandlesFullscreen) then
            if OwnsFullscreenBox(state.blackout, state.region, 0, 0) then
                RestoreFullscreenBox(state.blackout, state.blackoutAnchors)
            end
            local ownsBox = OwnsFullscreenBox(state.map, state.region, state.x, state.y)
            local windowed = state.windowedLayout
            if not windowHeld and windowed and active and ownerHandlesFullscreen and not maximized and state.map == map
                and map:IsShown() and (ownsBox or not IsMapOnWorkspace(map)) then
                -- Such an owner may only reapply a position it saved itself.
                -- Return a workspace map to its visible pre-maximize layout
                -- when native minimize and the owner leave it on Mainhand.
                RestoreFullscreenBox(map, windowed.anchors)
                if math.abs(map:GetWidth() - windowed.width) > 0.5
                    or math.abs(map:GetHeight() - windowed.height) > 0.5 then
                    map:SetSize(windowed.width, windowed.height)
                end
            elseif not windowHeld and ownsBox then
                RestoreFullscreenBox(state.map, state.mapAnchors)
            end
            fullscreenMapState, state = nil, nil
        end
        if not active or not maximized then return "native" end
        local blackout, canvas = map.BlackoutFrame, map.ScrollContainer
        if map:GetParent() ~= UIParent or not WorldMapMixin or type(map.Maximize) ~= "function"
            or (map.Maximize ~= WorldMapMixin.Maximize and not ownerHandlesFullscreen)
            or not IsUsableGamepadDestinationPanel(map, "WorldMapFrame")
            or not IsUsableGamepadDestinationPanel(blackout) or not canvas then return "fullscreen-native" end

        local region = Mainhand:CreateAnchor()
        local rect = Mainhand:GetRect()
        local scale = map:GetEffectiveScale() / UIParent:GetEffectiveScale()
        if scale <= 0 or canvas:GetEffectiveScale() ~= map:GetEffectiveScale() then return "fullscreen-native" end
        if not state or not OwnsFullscreenBox(map, region, state.x, state.y) then
            local width, height = map:GetWidth(), map:GetHeight()
            local canvasWidth, canvasHeight = canvas:GetWidth(), canvas:GetHeight()
            local mapAnchors, blackoutAnchors = ReadAnchors(map), ReadAnchors(blackout)
            if canvasWidth <= 0 or canvasHeight <= 0 or #mapAnchors == 0 or #blackoutAnchors == 0 then
                return "fullscreen-native"
            end
            state = {
                map = map, blackout = blackout, region = region, mapAnchors = mapAnchors,
                ownerHandlesFullscreen = ownerHandlesFullscreen,
                windowedLayout = ownerHandlesFullscreen and ownerWindowedLayout
                    and ownerWindowedLayout.map == map and ownerWindowedLayout or nil,
                blackoutAnchors = state and state.blackoutAnchors or blackoutAnchors,
                canvasWidth = canvasWidth, canvasHeight = canvasHeight,
                chromeWidth = width - canvasWidth, chromeHeight = height - canvasHeight,
            }
        end
        local width, height = rect.width / scale, rect.height / scale
        local fit = math.min((width - 30 - state.chromeWidth) / state.canvasWidth,
            (height - 16 - state.chromeHeight) / state.canvasHeight)
        if fit <= 0 then return "fullscreen-native" end
        local x = (width - state.chromeWidth - state.canvasWidth * fit) / 2
        local y = (height - state.chromeHeight - state.canvasHeight * fit) / 2
        -- Two anchors bound the live layout while preserving the native size
        -- underneath. Blizzard still owns visibility, map mode, and focus.
        if not OwnsFullscreenBox(map, region, x, y) then SetFullscreenBox(map, region, x, y) end
        state.x, state.y = x, y
        fullscreenMapState = state
        if not OwnsFullscreenBox(blackout, region, 0, 0) then SetFullscreenBox(blackout, region, 0, 0) end
        return "fullscreen-mainhand"
    end)
    return ok and status or "fullscreen-blocked"
end

local UpdateDestinationPanelDragHandle

local function ResolveGamepadWorldMapOwner(frame, maximized, gamepad)
    local mapCompatibility = Offhand.CanvasCompatibility
    local externalMap = mapCompatibility and mapCompatibility.GetWorldMapExternalOwner
        and mapCompatibility.GetWorldMapExternalOwner() or nil
    local bridges = Offhand.Bridges
    local ownerFacts = externalMap and bridges and bridges:GetRoleEntry("map.owner", externalMap) or nil
    local windowHeld = externalMap and not maximized and bridges and bridges:CallMap(externalMap, "IsWindowHeld") or false
    if not windowHeld and gamepad and ownerFacts and ownerFacts.gamepadNative == true and WorldMapMixin
        and frame and frame.Maximize == WorldMapMixin.Maximize then
        -- This owner's Gamepad fallback leaves Blizzard's map unmodified.
        externalMap = nil
    end
    return externalMap, windowHeld, bridges
end

local function IsGamepadMapTargetOnWorkspace(frame, state)
    local rect = Mainhand:GetRect()
    local offsetX, offsetY = DestinationPanelOffset("WorldMapFrame", state or (frame and gamepadDestinationPanelState[frame]))
    local cx = (rect.left + rect.right) / 2 + offsetX
    local cy = (rect.bottom + rect.top) / 2 + offsetY
    local metrics = Offhand.Viewport and Offhand.Viewport:GetMetrics() or nil
    if metrics and metrics.workspaceRegions and Offhand.WorkspaceRegions then
        local id = Offhand.WorkspaceRegions:Destination(metrics, cx, cy, 0, 0)
        if id and id ~= "MAINHAND" then
            return true, Offhand.WorkspaceRegions:ForRegion(metrics, id)
        end
        return false, metrics
    end
    local insideMainhand = cx >= rect.left and cx <= rect.right and cy >= rect.bottom and cy <= rect.top
    if not insideMainhand and metrics and (metrics.workspaceWidth or metrics.deckWidth) then
        return true, metrics
    end
    return false, metrics
end

local function ComputeGamepadMapAutoFitScale(frame, state)
    local onWorkspace, metrics = IsGamepadMapTargetOnWorkspace(frame, state)
    if not metrics then return nil end
    local width = Number(frame.GetWidth and frame:GetWidth())
    local height = Number(frame.GetHeight and frame:GetHeight())
    local own = Number(frame.GetScale and frame:GetScale())
    local effective = Number(frame.GetEffectiveScale and frame:GetEffectiveScale())
    local parent = Number(UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale())
    local areaWidth = Number(onWorkspace and (metrics.workspaceWidth or metrics.deckWidth) or metrics.gameWidth)
    local areaHeight = Number(onWorkspace and metrics.workspaceHeight or metrics.gameHeight)
    if not width or width <= 0 or not height or height <= 0
        or not own or own <= 0 or not effective or effective <= 0 or not parent or parent <= 0
        or not areaWidth or areaWidth <= 24 or not areaHeight or areaHeight <= 24 then
        return nil
    end
    local inherited = effective / own / parent
    if not Number(inherited) or inherited <= 0 then return nil end
    return math.max(GAMEPAD_MAP_SCALE_MIN, math.min(GAMEPAD_MAP_SCALE_MAX,
        (areaWidth - 24) / width / inherited, (areaHeight - 24) / height / inherited))
end

local function RestoreGamepadWorldMapScale(frame, state)
    if not state or not state.appliedScale or IsPlayerCombatRestricted() then return false end
    if not IsUsableGamepadDestinationPanel(frame, "WorldMapFrame")
        or not frame.GetScale or not frame.SetScale then return false end
    local current = Number(frame:GetScale())
    if current and math.abs(current - state.appliedScale) < 0.001 then
        local target = Number(state.nativeScale) or 1
        if math.abs(current - target) > 0.001 then
            local ok = pcall(frame.SetScale, frame, target)
            if not ok then return false end
        end
    end
    state.appliedScale = nil
    return true
end

local function ApplyGamepadWorldMapScale(frame, state)
    if not frame or not frame.GetScale or not frame.SetScale or IsPlayerCombatRestricted()
        or not IsUsableGamepadDestinationPanel(frame, "WorldMapFrame") then
        return false
    end
    local pref = Offhand.db and Offhand.db.gamepadMapScale
    if pref == nil then
        if state and state.appliedScale then RestoreGamepadWorldMapScale(frame, state) end
        return false
    end
    state = state or CaptureDestinationPanelPoints(frame)
    local targetScale = (pref == "AUTO") and ComputeGamepadMapAutoFitScale(frame, state) or Number(pref)
    if not targetScale then return false end
    targetScale = math.max(GAMEPAD_MAP_SCALE_MIN, math.min(GAMEPAD_MAP_SCALE_MAX, targetScale))
    if not state.nativeScale then
        state.nativeScale = Number(frame:GetScale()) or 1
    end
    local current = Number(frame:GetScale())
    if not current or math.abs(current - targetScale) > 0.001 then
        local ok = pcall(frame.SetScale, frame, targetScale)
        if not ok then return false end
    end
    state.appliedScale = targetScale
    return true
end

-- Native Gamepad panels do not expose mouse movement and adding a grip to
-- their frame trees can contaminate Blizzard's protected focus transaction.
-- Each visible root receives its own independent UIParent sibling. Gamepad can
-- leave several destinations open at once, so one shared grip would strand all
-- but the first frame. A grip moves only itself during the gesture, then applies
-- the completed delta through the same root-only adapter used for centering.
local function EnsureDestinationPanelDragHandle(target, suppliedName)
    if not target or not CreateFrame or not UIParent then return nil end
    local existing = gamepadDestinationDragHandles[target]
    if existing then return existing end
    local template = BackdropTemplateMixin and "BackdropTemplate" or nil
    local targetName = target.GetName and target:GetName() or "Panel"
    local safeName = type(targetName) == "string"
        and targetName:gsub("[^%w_]", "") or "Panel"
    local globalName = targetName == "CharacterFrame"
        and "OffhandForeverGamepadPanelMover"
        or "OffhandForeverGamepadPanelMover_" .. safeName
    local isWorldMap = suppliedName == "WorldMapFrame" or targetName == "WorldMapFrame"
    local handle = CreateFrame("Frame", globalName,
        UIParent, template)
    if not handle then return nil end
    gamepadDestinationDragHandles[target] = handle
    handle._OffhandTarget = target
    handle._OffhandPanelName = suppliedName
    if handle.SetSize then handle:SetSize(isWorldMap and 176 or 128, 20) end
    if handle.SetFrameStrata then handle:SetFrameStrata("TOOLTIP") end
    if handle.SetFrameLevel then handle:SetFrameLevel(9000) end
    if handle.SetMovable then handle:SetMovable(true) end
    if handle.SetClampedToScreen then handle:SetClampedToScreen(true) end
    if handle.EnableMouse then handle:EnableMouse(true) end
    if handle.RegisterForDrag then handle:RegisterForDrag("LeftButton") end
    if handle.SetBackdrop then
        handle:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 1,
        })
        handle:SetBackdropColor(0.02, 0.02, 0.02, 0.88)
        handle:SetBackdropBorderColor(1, 0.74, 0.04, 0.95)
    end
    if handle.CreateFontString then
        local label = handle:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        if label then
            label:SetPoint("CENTER")
            label:SetText((Offhand.L and Offhand.L["GROUP_LOOT_MOVER_DRAG"])
                or "Drag to move")
        end
    end
    if isWorldMap then
        local function CreateScaleButton(anchorPoint, offsetX, text, delta)
            local btn = CreateFrame("Button", nil, handle, template)
            if not btn then return nil end
            if btn.SetSize then btn:SetSize(22, 18) end
            if btn.SetPoint then btn:SetPoint(anchorPoint, handle, anchorPoint, offsetX, 0) end
            if btn.SetFrameStrata then btn:SetFrameStrata("TOOLTIP") end
            if btn.SetFrameLevel and handle.GetFrameLevel then
                local level = tonumber(handle:GetFrameLevel()) or 9000
                btn:SetFrameLevel(level + 1)
            end
            if btn.SetBackdrop then
                btn:SetBackdrop({
                    bgFile = "Interface\\Buttons\\WHITE8X8",
                    edgeFile = "Interface\\Buttons\\WHITE8X8",
                    edgeSize = 1,
                })
                btn:SetBackdropColor(0.10, 0.08, 0.04, 0.95)
                btn:SetBackdropBorderColor(1, 0.74, 0.04, 0.85)
            end
            if btn.CreateFontString then
                local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                if fs then
                    fs:SetPoint("CENTER")
                    fs:SetText(text)
                end
            elseif btn.SetText then
                btn:SetText(text)
            end
            if btn.SetScript then
                btn:SetScript("OnClick", function()
                    Mainhand:StepForeverGamepadWorldMapScale(delta)
                end)
            end
            return btn
        end
        handle._OffhandShrinkButton = CreateScaleButton("LEFT", 2, "-", -1)
        handle._OffhandGrowButton = CreateScaleButton("RIGHT", -2, "+", 1)
        if handle.EnableMouseWheel then handle:EnableMouseWheel(true) end
        if handle.SetScript then
            handle:SetScript("OnMouseWheel", function(_, delta)
                Mainhand:StepForeverGamepadWorldMapScale(delta)
            end)
        end
    end
    if handle.SetScript then
        handle:SetScript("OnDragStart", function(self)
            if IsPlayerCombatRestricted() or not self._OffhandTarget then return end
            local x, y
            if self.GetCenter then x, y = self:GetCenter() end
            if not Number(x) or not Number(y) then return end
            self._OffhandDragStartX, self._OffhandDragStartY = x, y
            self._OffhandDragging = true
            if self.StartMoving then self:StartMoving() end
        end)
        handle:SetScript("OnDragStop", function(self)
            if self.StopMovingOrSizing then self:StopMovingOrSizing() end
            local target = self._OffhandTarget
            local startX, startY = self._OffhandDragStartX, self._OffhandDragStartY
            self._OffhandDragging = nil
            self._OffhandDragStartX, self._OffhandDragStartY = nil, nil
            if IsPlayerCombatRestricted() or not target or not startX or not startY then return end
            local name = self._OffhandPanelName
                or (target.GetName and target:GetName())
            local usable = IsUsableGamepadDestinationPanel(target, name)
            local x, y
            if self.GetCenter then x, y = self:GetCenter() end
            if not usable or not Number(x) or not Number(y) then return end
            local state = gamepadDestinationPanelState[target]
            if not name or not state then return end
            local oldX, oldY = DestinationPanelOffset(name, state)
            SaveDestinationPanelOffset(name, state,
                oldX + x - startX, oldY + y - startY)
            if name == "WorldMapFrame" and Offhand.db and Offhand.db.gamepadMapScale == "AUTO" then
                ApplyGamepadWorldMapScale(target, state)
            end
            CenterDestinationPanel(target, name)
            if UpdateDestinationPanelDragHandle then
                UpdateDestinationPanelDragHandle(target, true, name)
            end
        end)
    end
    if handle.Hide then handle:Hide() end
    return handle
end

local function GamepadDestinationDragHandlesEnabled()
    return not Offhand.db or Offhand.db.showGamepadPanelDragHandles ~= false
end

UpdateDestinationPanelDragHandle = function(target, active, suppliedName)
    local enabled = GamepadDestinationDragHandlesEnabled()
    local handle = target and gamepadDestinationDragHandles[target] or nil
    if not active and not handle then return end
    if not enabled then
        if handle and handle._OffhandDragging then
            if handle.StopMovingOrSizing then handle:StopMovingOrSizing() end
            handle._OffhandDragging = nil
            handle._OffhandDragStartX, handle._OffhandDragStartY = nil, nil
        end
        if handle and handle.Hide then handle:Hide() end
        return
    end
    handle = handle or (target and EnsureDestinationPanelDragHandle(target, suppliedName) or nil)
    if not handle then return end
    if suppliedName then handle._OffhandPanelName = suppliedName end
    if handle._OffhandDragging then return end
    if not active or not target or IsPlayerCombatRestricted() then
        if handle.Hide then handle:Hide() end
        return
    end
    local ok, handleX, handleY = pcall(function()
        local frameScale = (target.GetEffectiveScale and target:GetEffectiveScale()) or 1
        local parentScale = (UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
        if not Number(frameScale) or not Number(parentScale) or parentScale <= 0 then
            return nil
        end
        local factor = frameScale / parentScale
        local left = target.GetLeft and target:GetLeft() or nil
        local top = target.GetTop and target:GetTop() or nil
        local width = target.GetWidth and target:GetWidth() or nil
        if Number(left) and Number(top) and Number(width) then
            return (left + width / 2) * factor, top * factor + 4
        end
        -- Some protected Forever Social roots do not expose edge coordinates
        -- while focused. Their center and height remain sufficient to place an
        -- addon-owned sibling above the visible root without entering its tree.
        local centerX, centerY
        if target.GetCenter then centerX, centerY = target:GetCenter() end
        local height = target.GetHeight and target:GetHeight() or nil
        if Number(centerX) and Number(centerY) and Number(height) then
            return centerX * factor, (centerY + height / 2) * factor + 4
        end
    end)
    if not ok or not Number(handleX) or not Number(handleY) then
        if handle.Hide then handle:Hide() end
        return
    end
    if handle.ClearAllPoints and handle.SetPoint then
        handle:ClearAllPoints()
        handle:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", handleX, handleY)
    end
    if handle.Show then handle:Show() end
end

local function HideDestinationPanelDragHandles()
    for _, handle in pairs(gamepadDestinationDragHandles) do
        if handle._OffhandDragging then
            if handle.StopMovingOrSizing then handle:StopMovingOrSizing() end
            handle._OffhandDragging = nil
            handle._OffhandDragStartX, handle._OffhandDragStartY = nil, nil
        end
        if handle.Hide then handle:Hide() end
    end
end

function Mainhand:AreForeverGamepadDragHandlesShown()
    return GamepadDestinationDragHandlesEnabled()
end

function Mainhand:SetForeverGamepadDragHandlesShown(shown)
    if not Offhand.isForever or not Offhand.db then return false end
    Offhand.db.showGamepadPanelDragHandles = shown == true
    if not shown then
        for target in pairs(gamepadDestinationDragHandles) do
            UpdateDestinationPanelDragHandle(target, false)
        end
    else
        self:CenterForeverGamepadDestinationPanels()
    end
    return true
end

function Mainhand:CenterForeverGamepadDestinationPanels()
    if not Offhand.isForever then return 0 end
    -- InputDeviceInterfaceStyle is Forever's actual Gamepad UI setting, not a
    -- last-input hint. A saved Gamepad HUD may remain selected while the player
    -- explicitly returns to keyboard UI, but it must never keep Offhand's
    -- Gamepad-only panel anchors or drag handles active in that mode.
    local gamepad = NativeGamepadInterface()
    local spanned = not HasExternalController() and Offhand.db and Offhand.db.enabled and self:GetRect().isSpanned
    local active = spanned and gamepad
    local inCombat = IsPlayerCombatRestricted()
    local moved = 0
    local activeHandles = {}
    for _, name in ipairs(gamepadDestinationPanelNames) do
        local frame = ResolveGamepadDestinationPanel(name)
        local state = frame and gamepadDestinationPanelState[frame] or nil
        if state and not inCombat then state.combatPlacementFailed = nil end
        local replacementBag = IsNativeBagDestinationName(name)
            and Offhand.HasCustomBagAddon and Offhand.HasCustomBagAddon()
        local isWorldMap = name == "WorldMapFrame"
        local mapShown = isWorldMap and frame and frame.IsShown and frame:IsShown()
        local maximized = mapShown and frame.IsMaximized and frame:IsMaximized()
        local resolvedExternal, windowHeld, bridges = nil, false, Offhand.Bridges
        if mapShown then
            resolvedExternal, windowHeld, bridges = ResolveGamepadWorldMapOwner(frame, maximized, gamepad)
        end
        local externalMap = resolvedExternal
        -- In standard UI the owner's provider may take over the maximized map.
        local ownerFullscreen = not gamepad and externalMap ~= nil and bridges ~= nil
            and bridges:CallMap(externalMap, "HandlesFullscreen") == true
        local fullscreenStatus
        if isWorldMap and maximized then
            RestoreGamepadWorldMapScale(frame, state)
        end
        if isWorldMap and (maximized or fullscreenMapState) then
            fullscreenStatus = UpdateFullscreenMap(frame, maximized,
                spanned and (not externalMap or ownerFullscreen), inCombat, ownerFullscreen, windowHeld)
        end
        if isWorldMap and not inCombat then
            if not spanned or not ownerFullscreen or windowHeld then
                ownerWindowedLayout = nil
            elseif not maximized then
                ownerWindowedLayout = ReadOwnerWindowedLayout(frame)
            end
        end
        if maximized then
            gamepadDestinationPanelStatus[name] = fullscreenStatus
        elseif mapShown and externalMap then
            RestoreGamepadWorldMapScale(frame, state)
            gamepadDestinationPanelStatus[name] = "replacement-owned"
        elseif frame and replacementBag then
            local restored, reason = RestoreDestinationPanel(frame, state, name)
            gamepadDestinationPanelStatus[name] = restored and "replacement-owned"
                or (state and state.applied and (reason or "restore-deferred")
                    or "replacement-owned")
            UpdateDestinationPanelDragHandle(frame, false, name)
        elseif frame and not active then
            if isWorldMap then RestoreGamepadWorldMapScale(frame, state) end
            local shown = frame.IsShown and frame:IsShown() or false
            local _, protectionReason = IsUsableGamepadDestinationPanel(frame, name)
            if shown and protectionReason == "protected-position"
                and state and state.applied then
                -- Do not rewrite a visible protected panel while Forever is
                -- rebuilding focus and bindings for keyboard UI. Leave its
                -- native lifecycle in control, then restore the captured
                -- anchor after the panel is hidden.
                gamepadDestinationPanelStatus[name] = "native-visible"
            else
                local restored, reason = RestoreDestinationPanel(frame, state, name)
                gamepadDestinationPanelStatus[name] = restored and "native"
                    or (state and state.applied and (reason or "restore-deferred") or "inactive")
            end
        elseif frame and active and not inCombat then
            local shown = frame.IsShown and frame:IsShown() or false
            if shown then
                if isWorldMap then ApplyGamepadWorldMapScale(frame, state) end
                local centered, reason = CenterDestinationPanel(frame, name)
                gamepadDestinationPanelStatus[name] = reason or "unknown"
                if centered then moved = moved + 1 end
                if centered and GamepadDestinationDragHandlesEnabled()
                    and CanDragGamepadDestinationPanel(frame, name) then
                    UpdateDestinationPanelDragHandle(frame, true, name)
                    activeHandles[frame] = true
                end
            elseif state and state.applied then
                gamepadDestinationPanelStatus[name] = "centered-hidden"
            else
                gamepadDestinationPanelStatus[name] = "hidden"
            end
        elseif frame and inCombat then
            if active and IsNativeBagDestinationName(name) and frame.IsShown and frame:IsShown() then
                local repaired, reason = RepairCombatBagDestination(frame, state)
                gamepadDestinationPanelStatus[name] = reason
                if repaired then moved = moved + 1 end
            else
                gamepadDestinationPanelStatus[name] = "combat"
            end
        end
    end
    for frame, handle in pairs(gamepadDestinationDragHandles) do
        if not activeHandles[frame] and not handle._OffhandDragging and handle.Hide then
            handle:Hide()
        end
    end
    return moved
end

function Mainhand:CanScaleForeverGamepadWorldMap()
    if not Offhand.isForever or not NativeGamepadInterface() or HasExternalController()
        or not Offhand.db or not Offhand.db.enabled or not self:GetRect().isSpanned
        or IsPlayerCombatRestricted() then
        return false
    end
    local frame = _G.WorldMapFrame
    if not frame or not frame.GetScale or not frame.SetScale
        or not IsUsableGamepadDestinationPanel(frame, "WorldMapFrame")
        or (frame.IsMaximized and frame:IsMaximized()) then
        return false
    end
    local externalMap = ResolveGamepadWorldMapOwner(frame, false, true)
    return externalMap == nil
end

function Mainhand:GetForeverGamepadWorldMapScaleState()
    local frame = _G.WorldMapFrame
    local state = frame and gamepadDestinationPanelState[frame] or nil
    local onWorkspace = IsGamepadMapTargetOnWorkspace(frame, state)
    local pref = Offhand.db and Offhand.db.gamepadMapScale
    local autoFit = pref == "AUTO"
    local value = (not autoFit and Number(pref))
        or (frame and frame.GetScale and Number(frame:GetScale()))
        or 1
    return {
        value = value,
        autoFit = autoFit,
        workspace = onWorkspace,
        min = GAMEPAD_MAP_SCALE_MIN,
        max = GAMEPAD_MAP_SCALE_MAX,
        step = 0.01,
    }
end

function Mainhand:SetForeverGamepadWorldMapScale(value)
    if not self:CanScaleForeverGamepadWorldMap() or not Offhand.db then return false end
    local requested
    if value == "AUTO" then
        requested = "AUTO"
    else
        local numeric = Number(value)
        if not numeric then return false end
        numeric = math.max(GAMEPAD_MAP_SCALE_MIN, math.min(GAMEPAD_MAP_SCALE_MAX, numeric))
        requested = math.floor(numeric * 100 + 0.5) / 100
    end
    Offhand.db.gamepadMapScale = requested
    local frame = _G.WorldMapFrame
    if frame and frame.IsShown and frame:IsShown() and not (frame.IsMaximized and frame:IsMaximized()) then
        self:CenterForeverGamepadDestinationPanels()
    end
    return true
end

function Mainhand:StepForeverGamepadWorldMapScale(delta)
    if not self:CanScaleForeverGamepadWorldMap() then return false end
    local stepDelta = Number(delta)
    if not stepDelta or stepDelta == 0 then return false end
    local frame = _G.WorldMapFrame
    local current = (frame and frame.GetScale and Number(frame:GetScale())) or 1
    local newScale = current + (stepDelta > 0 and GAMEPAD_MAP_SCALE_STEP or -GAMEPAD_MAP_SCALE_STEP)
    newScale = math.max(GAMEPAD_MAP_SCALE_MIN, math.min(GAMEPAD_MAP_SCALE_MAX, newScale))
    newScale = math.floor(newScale * 100 + 0.5) / 100
    if not self:SetForeverGamepadWorldMapScale(newScale) then return false end
    if UIErrorsFrame and UIErrorsFrame.AddMessage then
        UIErrorsFrame:AddMessage(string.format("World Map Scale: %d%%", math.floor(newScale * 100 + 0.5)), 1.0, 0.82, 0.0, 1.0, 1.2)
    end
    return true
end

function Mainhand:GetForeverGamepadDestinationPanelDiagnostics()
    local entries = {}
    if catalogShopStatus then entries[#entries + 1] = "CatalogShopFrame:" .. catalogShopStatus end
    for _, name in ipairs(gamepadDestinationPanelNames) do
        if gamepadDestinationPanelStatus[name] then
            entries[#entries + 1] = name .. ":" .. gamepadDestinationPanelStatus[name]
        end
    end
    return #entries > 0 and table.concat(entries, ",") or "none"
end

local function ReticleResult(moved, status)
    gamepadReticleStatus = status or "inactive"
    return moved, status
end

function Mainhand:CenterForeverGamepadReticle()
    if not Offhand.isForever then return ReticleResult(false, "client") end
    local frame = _G.GamepadReticle
    if not frame then return ReticleResult(false, "unavailable") end
    if IsPlayerCombatRestricted() then return ReticleResult(false, "combat") end
    local active = not HasExternalController() and Offhand.db and Offhand.db.enabled
        and NativeGamepadInterface() and self:GetRect().isSpanned
    if not active then
        return ReticleResult(RestoreDestinationPanel(frame, gamepadDestinationPanelState[frame], "GamepadReticle"))
    end
    if not frame.IsShown or not frame:IsShown() then return ReticleResult(false, "hidden") end
    -- Translate the native cursor height into the Mainhand rectangle. Using
    -- the midpoint discards Blizzard's vertical aim offset on a spanned window.
    local fraction = 0.5
    if type(GetCursorCenterPosition) == "function" and UIParent and UIParent.GetHeight then
        local ok, _, cursorY = pcall(GetCursorCenterPosition)
        local height = Number(UIParent:GetHeight())
        local scale = UIParent.GetEffectiveScale and Number(UIParent:GetEffectiveScale())
        cursorY = ok and Number(cursorY)
        if cursorY and height and scale and height > 0 and scale > 0 then
            local nativeFraction = cursorY / (height * scale)
            if nativeFraction >= 0 and nativeFraction <= 1 then fraction = nativeFraction end
        end
    end
    return ReticleResult(CenterDestinationPanel(frame, "GamepadReticle", fraction))
end

local function LootNumber(frame, method)
    if not frame or type(frame[method]) ~= "function" then return nil end
    local ok, value = pcall(frame[method], frame)
    if not ok then return nil end
    if type(issecretvalue) == "function" then
        local checked, secret = pcall(issecretvalue, value)
        if not checked or secret then return nil end
    end
    value = Number(value)
    if not value or value ~= value or value == math.huge or value == -math.huge then return nil end
    return value
end

-- Translate only a single stock UIParent anchor or our own last write.
-- A replacement frame or custom anchor belongs to its new owner.
local legendAnchor, editorAnchor, pageAnchor = {}, {}, {}
local function TranslateGamepadAnchor(state, frame, parent, point, baseX, baseY, rect)
    if state.owner ~= frame then state.owner = nil end
    if not frame or frame:IsForbidden() or frame:GetParent() ~= parent
        or (frame.IsUserPlaced and frame:IsUserPlaced()) then return end
    local current, relative, edge, x, y = frame:GetPoint(1)
    if frame:GetNumPoints() ~= 1 or current ~= point or relative ~= UIParent or edge ~= point
        or not ((x == baseX and y == baseY) or (frame == state.owner
            and math.abs(x - state.x) < 0.01 and math.abs(y - state.y) < 0.01)) then
        state.owner = nil
        return
    end
    local targetX, targetY = baseX, baseY
    if rect then
        local scale = LootNumber(frame, "GetEffectiveScale")
        local parentScale = LootNumber(UIParent, "GetEffectiveScale")
        local height = LootNumber(UIParent, "GetHeight")
        if not scale or scale <= 0 or not parentScale or parentScale <= 0 or not height then return end
        local dx, dy = rect.left, rect.top - height
        if point ~= "TOPLEFT" then
            local width = LootNumber(UIParent, "GetWidth")
            if not width then return end
            dx = (rect.left + rect.right - width) / 2
            dy = point == "BOTTOM" and rect.bottom or (rect.bottom + rect.top - height) / 2
        end
        targetX = targetX + dx * parentScale / scale
        targetY = targetY + dy * parentScale / scale
    end
    -- Replacing the same point needs no ClearAllPoints, even on restore.
    if math.abs(x - targetX) >= 0.01 or math.abs(y - targetY) >= 0.01 then
        frame:SetPoint(point, UIParent, point, targetX, targetY)
    end
    state.owner, state.x, state.y = rect and frame or nil, targetX, targetY
end

local function ActiveGamepadRect()
    if not Offhand.db or not Offhand.db.enabled or not NativeGamepadInterface()
        or HasExternalController() then return nil end
    local rect = Mainhand:GetRect()
    return rect.isSpanned and rect or nil
end

-- Forever attaches independent search and inventory legends to BOTTOMLEFT.
-- Focus and paging hints also extend below that edge. Leave the focus
-- manager, binding groups, item buttons and the bag's saved point alone.
local bagLegendOffsets = setmetatable({}, {__mode = "k"})
local bagJumpHints = {"FocusJumpHint", "LeftJumpHint", "RightJumpHint"}
local function PlaceBagLegend(bag, legend, active, used, below, above)
    if not legend or legend:IsForbidden() or legend:IsProtected() or legend:GetParent() ~= bag
        or legend:GetNumPoints() ~= 1 then return used end
    local point, parent, edge, x, y = legend:GetPoint(1)
    if point ~= "TOPLEFT" or parent ~= bag or edge ~= "BOTTOMLEFT" or x ~= 0
        or (y ~= 0 and y ~= bagLegendOffsets[legend]) then
        bagLegendOffsets[legend] = nil
        return used
    end
    local offset = 0
    if active and legend:IsShown() then
        local height = LootNumber(legend, "GetHeight")
        local scale = LootNumber(legend, "GetEffectiveScale")
        local bagScale = LootNumber(bag, "GetEffectiveScale")
        if not height or height <= 0 or not scale or scale <= 0 or not bagScale or bagScale <= 0 then return used end
        local ratio = scale / bagScale
        local depth = used + height * ratio
        -- Near the workspace floor, leave room for the drag handle above.
        offset = (depth > below and (above + depth) or -used) / ratio
        used = depth + 4
    end
    if math.abs(y - offset) > 0.01 then legend:SetPoint("TOPLEFT", bag, "BOTTOMLEFT", 0, offset) end
    bagLegendOffsets[legend] = offset ~= 0 and offset or nil
    return used
end

local function PositionBagLegends()
    local bag = _G.ContainerFrameCombinedBags
    if not bag or bag:IsForbidden() or IsPlayerCombatRestricted()
        or (EditModeManagerFrame and EditModeManagerFrame:IsShown()) then return end
    local search = bag.ContainerFrameBagItemSearchBoxFooterinputLegend
    local normal = bag.gamepadFooter and bag.gamepadFooter.inputLegend
    if (not search or not search:IsShown()) and (not normal or not normal:IsShown())
        and not next(bagLegendOffsets) then return end
    local active = bag:IsShown() and not (Offhand.HasCustomBagAddon and Offhand.HasCustomBagAddon())
        and ActiveGamepadRect()
    local used, below, above = 0, math.huge, 0
    if active then
        local root = bag.FocusFrameParent and bag[bag.FocusFrameParent] or bag
        for _, name in ipairs(bagJumpHints) do
            local hint = root[name]
            if hint and not hint:IsForbidden() and hint:IsShown() then
                -- Stock 32-unit icon centered four units above the bottom.
                used = 16
                break
            end
        end
        local bottom, scale = LootNumber(bag, "GetBottom"), LootNumber(bag, "GetEffectiveScale")
        local height, parentScale = LootNumber(bag, "GetHeight"), LootNumber(UIParent, "GetEffectiveScale")
        if bottom and scale and scale > 0 and height and parentScale then
            local floorY = active.bottom
            if Offhand.Canvas and Offhand.Canvas.IsFrameOnWorkspace and Offhand.Canvas.IsFrameOnWorkspace(bag) then
                local m = Offhand.Viewport:GetMetrics()
                if Offhand.WorkspaceRegions then m = Offhand.WorkspaceRegions:ForFrame(m, bag) end
                floorY = m.workspaceBottom or 0
            end
            below, above = bottom - floorY * parentScale / scale, height + 30
        end
    end
    used = PlaceBagLegend(bag, search, active, used, below, above)
    PlaceBagLegend(bag, normal, active, used, below, above)
end

local function PositionInputLegend()
    local frame = _G.GamepadPersistentInputLegend
    if IsPlayerCombatRestricted() or (frame and (frame:IsForbidden() or frame:IsProtected()))
        or (EditModeManagerFrame and EditModeManagerFrame:IsShown()) then return end
    TranslateGamepadAnchor(legendAnchor, frame, UIParent, "TOPLEFT", 5, -5, ActiveGamepadRect())
end

-- ActionBarEditFrame.xml gives the preview its own UIParent anchor. Only
-- position these two editor frames out of combat, even if protected. Leave
-- the full-window dimmer, live action bar, buttons and input handling alone.
local function PositionActionBarEditor(editor, shown)
    if IsPlayerCombatRestricted() or (EditModeManagerFrame and EditModeManagerFrame:IsShown())
        or not editor or editor:IsForbidden() or editor:GetParent() ~= UIParent then return end
    local rect = shown and ActiveGamepadRect() or nil
    TranslateGamepadAnchor(editorAnchor, editor, UIParent, "CENTER", 0, 0, rect)
    TranslateGamepadAnchor(pageAnchor, editor.PageUnit, editor, "BOTTOM", 0, 25, rect)
end

-- Forever's catalog uses a screen-relative CENTER +20 and fits to the
-- entire window on show. Keep the native margin for the footer, scoped to
-- Mainhand. Never attach handlers, drag handles or bindings to the Store.
local shopOwner, shopX, shopY, shopScale
local function PositionCatalogShop(frame, shown)
    if IsPlayerCombatRestricted() then return "combat" end
    if frame ~= shopOwner then shopOwner = nil end
    if not frame or frame:IsForbidden() then return "unavailable" end
    if frame:GetParent() ~= UIParent or (frame.IsUserPlaced and frame:IsUserPlaced())
        or frame:GetNumPoints() ~= 1 then return "external-owner" end
    local point, relative, edge, x, y = frame:GetPoint(1)
    if point ~= "CENTER" or edge ~= "CENTER" or (relative and relative ~= UIParent)
        or not ((x == 0 and y == 20) or (shopOwner == frame
            and math.abs(x - shopX) < 0.01 and math.abs(y - shopY) < 0.01)) then
        shopOwner = nil
        return "external-owner"
    end
    local rect = shown and ActiveGamepadRect() or nil
    if not rect and not shopOwner then return "inactive" end
    local width, height = LootNumber(frame, "GetWidth"), LootNumber(frame, "GetHeight")
    local sw, sh = LootNumber(UIParent, "GetWidth"), LootNumber(UIParent, "GetHeight")
    local scale = LootNumber(frame, "GetScale")
    if not width or width <= 0 or not height or height <= 0 or not sw or sw <= 0
        or not sh or sh <= 0 or not scale or scale <= 0 then return "geometry" end
    -- Mirror FrameUtil.UpdateScaleForFitSpecific and CatalogShopConstants.ScreenPadding.
    local native = math.min(1, sw / (width + 100), sh / (height + 100))
    if math.abs(scale - native) > 0.0001 and
        (not shopOwner or math.abs(scale - shopScale) > 0.0001) then return "external-scale" end
    local target, tx, ty = native, 0, 20
    if rect then
        target = math.min(native, rect.width / (width + 100), rect.height / (height + 100))
        if target <= 0 then return "geometry" end
        tx = (rect.left + rect.right - sw) / (2 * target)
        ty = ty + (rect.bottom + rect.top - sh) / (2 * target)
    end
    if math.abs(scale - target) > 0.0001 then frame:SetScale(target) end
    if math.abs(x - tx) > 0.01 or math.abs(y - ty) > 0.01 then
        frame:SetPoint("CENTER", relative, "CENTER", tx, ty)
    end
    shopOwner, shopX, shopY, shopScale = rect and frame or nil, tx, ty, target
    return rect and "centered" or "restored"
end

function Mainhand:ConstrainForeverGamepadLoot()
    local function Result(moved, reason)
        gamepadLootStatus = reason
        return moved, reason
    end
    if not Offhand.isForever or HasExternalController() or not Offhand.db or not Offhand.db.enabled
        or not NativeGamepadInterface() then return Result(false, "inactive") end
    if IsPlayerCombatRestricted() then return Result(false, "combat") end
    local rect = self:GetRect()
    if not rect.isSpanned then return Result(false, "span") end
    local frame, native = _G.LootFrame, _G.LootFrameMixin
    if not frame or type(native) ~= "table" or type(native.Open) ~= "function"
        or type(native.FocusGamepad) ~= "function" then
        return Result(false, "unavailable")
    end
    local ok, eligible, reason = pcall(function()
        if type(frame.IsForbidden) ~= "function" or type(frame.IsProtected) ~= "function" then
            return false, "unreadable"
        end
        if frame.IsForbidden and frame:IsForbidden() then return false, "forbidden" end
        if frame.IsProtected and frame:IsProtected() then return false, "protected" end
        if frame.Open ~= native.Open or frame.FocusGamepad ~= native.FocusGamepad
            or (frame.IsUserPlaced and frame:IsUserPlaced())
            or not frame.GetParent or frame:GetParent() ~= UIParent then
            return false, "external-owner"
        end
        if not frame.IsShown or not frame:IsShown() or frame.isOpen ~= true then
            return false, "hidden"
        end
        -- editModeManuallyShown also stays true for a saved custom layout
        -- outside Edit Mode. Only the actual editing state is a preview.
        if frame.isInEditMode
            or (EditModeManagerFrame and EditModeManagerFrame.IsShown
                and EditModeManagerFrame:IsShown()) then return false, "edit-mode" end
        return true
    end)
    if not ok or not eligible then return Result(false, reason or "unreadable") end
    local scale = LootNumber(frame, "GetEffectiveScale")
    local parentScale = LootNumber(UIParent, "GetEffectiveScale")
    local left, top = LootNumber(frame, "GetLeft"), LootNumber(frame, "GetTop")
    local width, height = LootNumber(frame, "GetWidth"), LootNumber(frame, "GetHeight")
    if not scale or not parentScale or scale <= 0 or parentScale <= 0
        or not left or not top or not width or not height or width <= 0 or height <= 0 then
        return Result(false, "geometry")
    end
    local factor = scale / parentScale
    if factor <= 0 or factor == math.huge then return Result(false, "geometry") end
    left, top, width, height = left * factor, top * factor, width * factor, height * factor
    if width > rect.width or height > rect.height then return Result(false, "oversized") end
    local inset = math.min(8, (rect.width - width) / 2, (rect.height - height) / 2)
    local x = math.max(rect.left + inset, math.min(left, rect.right - width - inset))
    local y = math.max(rect.bottom + height + inset, math.min(top, rect.top - inset))
    -- Forever attaches the Loot / Loot All / Close hints below the root.
    -- Center the combined area once it is measurable. Keep the minimum
    -- bounds correction for builds without this footer and oversized lists.
    local footer = frame.gamepadFooter and frame.gamepadFooter.inputLegend
    local footerWidth = LootNumber(footer, "GetWidth")
    local footerHeight = LootNumber(footer, "GetHeight")
    local footerScale = LootNumber(footer, "GetEffectiveScale")
    local centered = false
    if footerHeight and footerHeight > 0 and footerWidth and footerWidth > 0
        and footerScale and footerScale > 0 then
        -- LootFrameMixin:SetupGamepad offsets the left-aligned footer by 3.
        local span = math.max(width, (footerWidth + 3) * footerScale / parentScale)
        local total = height + footerHeight * footerScale / parentScale
        if total + 2 * inset <= rect.height and span + 2 * inset <= rect.width then
            x = rect.left + (rect.width - span) / 2
            y = rect.bottom + (rect.height + total) / 2
            centered = true
        end
    end
    local tolerance = centered and 0.51 / parentScale or 0.01
    if math.abs(x - left) < tolerance and math.abs(y - top) < tolerance then
        return Result(false, "contained")
    end
    -- Forever's Open derives this root anchor from the cursor in Gamepad UI.
    -- Wait for that transaction to finish. Never hook or rewrite its
    -- loot rows, focus callbacks, visibility, scale or Edit Mode preview.
    local moved = pcall(function()
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / factor, y / factor)
    end)
    return Result(moved, moved and (centered and "centered" or "clamped") or "move-blocked")
end

function Mainhand:GetForeverGamepadLootDiagnostics()
    return gamepadLootStatus
end

function Mainhand:GetShownForeverGamepadWorkspacePanels()
    local panels, seen = {}, {}
    local canvas = Offhand.Canvas
    if not canvas or type(canvas.IsFrameOnWorkspace) ~= "function" then return panels end
    for _, name in ipairs(gamepadDestinationPanelNames) do
        local frame = ResolveGamepadDestinationPanel(name)
        if frame and not seen[frame] and frame.IsShown and frame:IsShown()
            and not (name == "WorldMapFrame" and frame.IsMaximized and frame:IsMaximized()) then
            seen[frame] = true
            local ok, onWorkspace = pcall(canvas.IsFrameOnWorkspace, frame)
            if ok and onWorkspace then panels[#panels + 1] = frame end
        end
    end
    return panels
end

function Mainhand:EnableForeverGamepadMainMenuAdapter()
    if not Offhand.isForever or not CreateFrame or not UIParent then return false end
    if gamepadMainMenuController then return true end
    gamepadMainMenuController = CreateFrame("Frame",
        "OffhandForeverGamepadMainMenuController", UIParent)
    if not gamepadMainMenuController or not gamepadMainMenuController.SetScript then return false end
    -- Discover a load-on-demand radial while it is still hidden. Positioning
    -- waits until the interface style has remained stable so Offhand never
    -- writes protected anchors inside Forever's Gamepad enable/disable stack.
    FindGamepadMainMenuFrame(true)
    local lootPending, lootElapsed = false, 0
    -- At login UIParent can change scale twice before the regular panel
    -- interval. Translate the cosmetic reticle when the new rect is ready,
    -- without moving the protected radial or any destination panel early.
    local function refreshReticle()
        if Offhand.db and Offhand.db.enabled and not Offhand._loggingOut
            and NativeGamepadInterface() and not HasExternalController() then
            Mainhand:CenterForeverGamepadReticle()
        end
    end
    if Offhand.API and Offhand.API.RegisterGeometryCallback then
        Offhand.API.RegisterGeometryCallback("gamepadReticle", refreshReticle)
    end
    if gamepadMainMenuController.RegisterEvent then
        gamepadMainMenuController:RegisterEvent("ADDON_LOADED")
        gamepadMainMenuController:RegisterEvent("PLAYER_ENTERING_WORLD")
        gamepadMainMenuController:RegisterEvent("LOADING_SCREEN_DISABLED")
        gamepadMainMenuController:RegisterEvent("LOOT_OPENED")
        gamepadMainMenuController:RegisterEvent("LOOT_CLOSED")
        gamepadMainMenuController:RegisterEvent("PLAYER_REGEN_DISABLED")
        gamepadMainMenuController:RegisterEvent("PLAYER_LOGOUT")
        gamepadMainMenuController:SetScript("OnEvent", function(_, event, addonName)
            if event == "PLAYER_ENTERING_WORLD" or event == "LOADING_SCREEN_DISABLED" then
                refreshReticle()
                return
            end
            if event == "PLAYER_LOGOUT" then
                local mapAdapter = Offhand.CanvasForeverMap
                if mapAdapter then mapAdapter.ReleaseMovementFade(true) end
                return
            elseif event == "LOOT_OPENED" then
                lootPending, lootElapsed = true, 0
                return
            elseif event == "LOOT_CLOSED" then
                lootPending = false
                return
            elseif event == "PLAYER_REGEN_DISABLED" then
                local behavior = Offhand.WorkspaceBehavior
                if behavior and behavior.CaptureGamepadCombatBindings and Offhand.db and Offhand.db.enabled
                    and NativeGamepadInterface() and not HasExternalController() then
                    behavior:CaptureGamepadCombatBindings()
                end
                return
            end
            if gamepadMainMenuFrame or type(addonName) ~= "string"
                or not addonName:find("Gamepad", 1, true) then return end
            FindGamepadMainMenuFrame(true)
        end)
    end
    local stableGamepadMode = NativeGamepadInterface()
    local interfaceSettleElapsed = 0
    local radialElapsed = 0
    local panelElapsed = 0
    local shownWorldMap
    local shownEditor
    local shownShop
    local worldMapMaximized
    local shownDestinations = {}
    gamepadMainMenuController:SetScript("OnUpdate", function(_, elapsed)
        local worldMap = _G.WorldMapFrame
        if not (worldMap and worldMap.IsShown and worldMap:IsShown()) then worldMap = nil end
        local currentGamepadMode = NativeGamepadInterface()
        if currentGamepadMode ~= stableGamepadMode then
            lootPending = false
            stableGamepadMode = currentGamepadMode
            interfaceSettleElapsed = 0
            radialElapsed = 0
            panelElapsed = 0
            shownWorldMap = nil
            worldMapMaximized = nil
            shownDestinations = {}
            HideDestinationPanelDragHandles()
            if not currentGamepadMode and Offhand.WorkspaceBehavior
                and Offhand.WorkspaceBehavior.RefreshGamepadWorkspaceBack then
                Offhand.WorkspaceBehavior:RefreshGamepadWorkspaceBack()
            end
            gamepadMainMenuStatus = "interface-settling"
            return
        end
        interfaceSettleElapsed = interfaceSettleElapsed + (elapsed or 0)
        if interfaceSettleElapsed < GAMEPAD_INTERFACE_SETTLE_SECONDS then
            HideDestinationPanelDragHandles()
            local mapAdapter = Offhand.CanvasForeverMap
            if mapAdapter and not worldMap then mapAdapter.ReleaseMovementFade() end
            return
        end
        radialElapsed = radialElapsed + (elapsed or 0)
        panelElapsed = panelElapsed + (elapsed or 0)
        local radialInterval = gamepadMainMenuFrame and 0.2 or 1
        if radialElapsed >= radialInterval then
            radialElapsed = 0
            Mainhand:CenterForeverGamepadMainMenu()
            if stableGamepadMode or legendAnchor.owner then pcall(PositionInputLegend) end
        end
        -- Native panel transactions reanchor surviving roots when another
        -- panel opens or closes. Correct the layout on the next update.
        -- Hidden roots still stay under Blizzard's visibility control.
        local destinationsChanged = false
        if stableGamepadMode and Offhand.db and Offhand.db.enabled and not HasExternalController() then
            for _, name in ipairs(gamepadDestinationPanelNames) do
                local frame, shown = ResolveGamepadDestinationPanel(name)
                local visible = shown and frame or nil
                if visible ~= shownDestinations[name] then destinationsChanged = true end
                shownDestinations[name] = visible
            end
        end
        local maximized = worldMap and worldMap.IsMaximized and worldMap:IsMaximized()
        local mapChanged = worldMap ~= shownWorldMap or maximized ~= worldMapMaximized
        shownWorldMap, worldMapMaximized = worldMap, maximized
        local panelInterval = stableGamepadMode and GAMEPAD_ACTIVE_PANEL_INTERVAL
            or GAMEPAD_INACTIVE_PANEL_INTERVAL
        local panelUpdateDue = panelElapsed >= panelInterval
        if panelUpdateDue and (stableGamepadMode or next(bagLegendOffsets)) then
            pcall(PositionBagLegends)
        end
        local shop = _G.CatalogShopFrame
        local visibleShop = stableGamepadMode and shop and not shop:IsForbidden()
            and shop:IsShown() and shop or nil
        if visibleShop ~= shownShop or (panelUpdateDue and (visibleShop or shopOwner)) then
            shownShop = visibleShop
            local ok, status = pcall(PositionCatalogShop, shop, visibleShop)
            catalogShopStatus = ok and status or "move-blocked"
        end
        local editor = _G.GamepadActionBarEditFrame
        local visibleEditor = stableGamepadMode and editor and not editor:IsForbidden()
            and editor:IsShown() and editor or nil
        if visibleEditor ~= shownEditor or (panelUpdateDue and
            (visibleEditor or editorAnchor.owner or pageAnchor.owner)) then
            shownEditor = visibleEditor
            pcall(PositionActionBarEditor, editor, visibleEditor)
        end
        if lootPending then
            -- Catch the first update after Blizzard's cursor placement, even
            -- between panel ticks. Allow the footer to finish laying out.
            local firstUpdate = lootElapsed == 0
            lootElapsed = lootElapsed + (elapsed or 0)
            if lootElapsed <= 0.5 and (firstUpdate or panelUpdateDue) then
                if stableGamepadMode then
                    Mainhand:ConstrainForeverGamepadLoot()
                elseif Mainhand.FitModernLoot then
                    pcall(Mainhand.FitModernLoot, Mainhand)
                end
            end
            if lootElapsed >= 0.5 or IsPlayerCombatRestricted() then lootPending = false end
        end
        if panelUpdateDue or (worldMap and mapChanged) or destinationsChanged then
            Mainhand:CenterForeverGamepadDestinationPanels()
        end
        local mapAdapter = Offhand.CanvasForeverMap
        if mapAdapter and (panelUpdateDue or mapChanged or destinationsChanged) then
            mapAdapter.UpdateMovementFade(worldMap,
                worldMap and Offhand.db and Offhand.db.enabled and Mainhand:GetRect().isSpanned)
        end
        if panelUpdateDue then
            panelElapsed = 0
            Mainhand:CenterForeverGamepadReticle()
            if Offhand.WorkspaceBehavior and Offhand.WorkspaceBehavior.RefreshGamepadWorkspaceBack then
                Offhand.WorkspaceBehavior:RefreshGamepadWorkspaceBack()
            end
        end
    end)
    return true
end

function Mainhand:GetForeverGamepadReticleDiagnostics()
    local reticle = _G.GamepadReticle
    if not Offhand.isForever or not NativeGamepadInterface() or HasExternalController() or not reticle then
        return gamepadReticleStatus
    end
    -- The engine's world hover and the visual reticle are separate. Compare
    -- their lower-left-origin coordinates only when a diagnostic is requested.
    local function OrdinaryNumber(value)
        return not (issecretvalue and issecretvalue(value)) and type(value) == "number"
            and value > -math.huge and value < math.huge
    end
    local function Position(fn, scale, ...)
        if type(fn) ~= "function" or not OrdinaryNumber(scale) or scale <= 0 then return "?" end
        local ok, x, y = pcall(fn, ...)
        if not ok or not OrdinaryNumber(x) or not OrdinaryNumber(y) then return "?" end
        return string.format("%.0f/%.0f", x * scale, y * scale)
    end
    local ok, scale = pcall(reticle.GetEffectiveScale, reticle)
    return string.format("%s,px.center=%s,cursor=%s,reticle=%s", gamepadReticleStatus,
        Position(GetCursorCenterPosition, 1), Position(GetCursorPosition, 1),
        Position(reticle.GetCenter, ok and scale, reticle))
end

