--[[
    Offhand: Multi-Monitor Setup Addon
    Bridges/EllesmereUI/Layout.lua: built-in HUD layout transfer for EllesmereUI

    This is the former Core/ForeverEllesmereLayout.lua moved behind the bridge
    contract; its behaviour is unchanged. It reads the layout transfer source,
    Offhand's enabled, input and viewport state and its locale text, and prints,
    through Offhand.API only.

    Like the core module it exists on the Forever client only, whether or not
    EllesmereUI is loaded (IsAvailable checks EllesmereUI when it is asked). It
    registers as Offhand's HUD transfer provider (Offhand.API.RegisterHUDTransfer)
    and adds the /offhand ellesmere command to the suite's bridge. Preview.lua
    beside this file adds the visual preview. See README.md.
--]]

-- One-time handoffs between Forever Edit Mode and EllesmereUI profiles.
local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or API.BRIDGE_CONTRACT ~= 1 or type(API.RegisterBridge) ~= "function"
    or type(API.RegisterHUDTransfer) ~= "function" or type(API.GetBridgeNamespace) ~= "function"
    or type(API.IsForeverClient) ~= "function" or type(API.GetHUDTransferSource) ~= "function" then return end
if not API.IsForeverClient() then return end
local Transfer = {}

-- Reviewed separately for each module. These paths depend on private
-- frame shapes and the order of the wizard, Unlock and chat callbacks.
local function ModuleVersion(folder)
    return C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(folder, "Version")
end

local function ReviewedModule(folder)
    local version = ModuleVersion(folder)
    return version == "10.2" or version == "10.2.2"
end

local actionBars = "EllesmereUIActionBars"
local minimap = "EllesmereUIMinimap"
local units = "EllesmereUIUnitFrames"
-- Private operations have different dependencies. An entry here covers
-- runtime layout only. Never use it for imports, profile writes or setup.
local reviews = {
    ["10.2.5"] = {hud=true, bars=true, chat=true, quality=true, essentials=true},
    ["10.2.6"] = {hud=true, bars=true, chat=true, quality=true, essentials=true},
    ["10.2.7"] = {buffSelection=true, hud=true, bars=true, chat=true, quality=true, essentials=true},
}
local function Reviewed(feature, folder)
    local version = ModuleVersion("EllesmereUI")
    local row = reviews[version]
    return row and row[feature] and (not folder or ModuleVersion(folder) == version)
end

-- The layout replay covers the core anchor resolver and these two
-- modules as a set. Keep unrelated provider features on their own reviews.
local function ReviewedHUD()
    local version = ModuleVersion(actionBars)
    if reviews[version] then
        return Reviewed("hud",actionBars) and ModuleVersion(units) == version
    end
    return version == "10.2" or version == "10.2.2"
end
local cooldowns = "EllesmereUICooldownManager"
local resources = "EllesmereUIResourceBars"
local raidFrames = "EllesmereUIRaidFrames"
local chat = "EllesmereUIChat"
local blizzardSkin = "EllesmereUIBlizzardSkin"
local mappings = {
    {system = "ActionBar", indices = "EditModeActionBarSystemIndices", index = "MainBar",
        label = "ELLESMERE_HUD_MAIN_BAR", folder = actionBars, key = "MainBar",
        positionTable = "barPositions", positionKey = "MainBar", nativeReference = "MicroMenuContainer"},
    {system = "Minimap", label = "ELLESMERE_HUD_MINIMAP", folder = minimap,
        key = "EBS_Minimap", positionTable = "minimap", positionKey = "position"},
    {system = "UnitFrame", indices = "EditModeUnitFrameSystemIndices", index = "Player",
        label = "ELLESMERE_HUD_PLAYER", folder = units, key = "player",
        positionTable = "positions", positionKey = "player"},
    {system = "UnitFrame", indices = "EditModeUnitFrameSystemIndices", index = "Target",
        label = "ELLESMERE_HUD_TARGET", folder = units, key = "target",
        positionTable = "positions", positionKey = "target"},
    {system = "UnitFrame", indices = "EditModeUnitFrameSystemIndices", index = "Focus",
        label = "ELLESMERE_HUD_FOCUS", folder = units, key = "focus",
        positionTable = "positions", positionKey = "focus"},
}
for number, index in ipairs({"Bar2", "Bar3", "RightBar1", "RightBar2", "ExtraBar1", "ExtraBar2", "ExtraBar3"}) do
    local key = "Bar" .. (number + 1)
    mappings[#mappings + 1] = {system = "ActionBar", indices = "EditModeActionBarSystemIndices", index = index,
        label = "ELLESMERE_HUD_NUMBERED_BAR", number = number + 1, folder = actionBars, key = key,
        positionTable = "barPositions", positionKey = key, optional = true}
end

-- Only providers whose profile position schema has been inspected are included.
-- Do not call vendor savePos callbacks: those edit the active profile immediately.
local cooldownViewerIndices = {
    CDM_cooldowns = "Essential",
    CDM_utility = "Utility",
    CDM_buffs = "BuffIcon",
}

local function Mappings(eui)
    local result, seen = {}, {}
    for _, map in ipairs(mappings) do result[#result + 1], seen[map.key] = map, true end
    local keys = {}
    for key in pairs(eui._unlockRegisteredElements or {}) do keys[#keys + 1] = key end
    table.sort(keys)
    for _, key in ipairs(keys) do
        local folder, positions, positionKey, localOffsets, profileRoot, centerXY, extraLeft
        local system, indices, index, nativeReference
        if key == "StanceBar" then
            folder, positions, positionKey = actionBars, "barPositions", key
            system, indices, index, nativeReference = "ActionBar", "EditModeActionBarSystemIndices", {"StanceBar", "Stance"}, "MicroMenuContainer"
        elseif key == "PetBar" then
            folder, positions, positionKey = actionBars, "barPositions", key
            system, indices, index, nativeReference = "ActionBar", "EditModeActionBarSystemIndices", {"PetActionBar", "PetBar"}, "MicroMenuContainer"
        elseif key == "boss" then
            folder, positions, positionKey = units, "positions", key
            system, indices, index = "UnitFrame", "EditModeUnitFrameSystemIndices", {"Boss", "BossFrame", "BossFrames"}
        elseif key == "pet" or key == "targettarget"
            or key == "playerCastbar" or key == "targetCastbar" or key == "focusCastbar" or key == "petCastbar" then
            folder, positions, positionKey = units, "positions", key
            localOffsets = key:find("Castbar", 1, true) ~= nil
        elseif key:match("^CDM_[%w_]+$") then
            folder, positions, positionKey = cooldowns, "cdmBarPositions", key:sub(5)
            local cdmIndex = cooldownViewerIndices[key]
            if cdmIndex then
                system, indices, index = "CooldownViewer", "EditModeCooldownViewerSystemIndices", cdmIndex
            end
        elseif key == "ERB_CastBar" then
            folder, positions, positionKey = resources, "castBar", "unlockPos"
            system, nativeReference = "CastBar", "MicroMenuContainer"
        elseif key == "RF_PartyFrames" then
            folder, positions, positionKey = raidFrames, nil, "partyUnlockPos"
            system, indices, index = "UnitFrame", "EditModeUnitFrameSystemIndices", {"Party", "PartyFrame", "PartyFrames"}
        elseif key == "RF_RaidFrames" then
            folder, positions, positionKey = raidFrames, nil, "unlockPos"
            system, indices, index = "UnitFrame", "EditModeUnitFrameSystemIndices", {"Raid", "RaidFrame", "RaidFrames"}
        elseif key == "ECHAT_BNToast" then
            folder, positions, positionKey = chat, "chat", "toastPosition"
        elseif key == "EBS_ShardTransfer" then
            folder, positionKey = blizzardSkin, "shardTransferPos"
            profileRoot, centerXY, extraLeft = true, true, 29
        end
        if folder and not seen[key] then
            result[#result + 1] = {key = key, folder = folder, positionTable = positions,
                positionKey = positionKey, optional = true, fitFallback = true, localOffsets = localOffsets,
                profileRoot = profileRoot, centerXY = centerXY, extraLeft = extraLeft,
                system = system, indices = indices, index = index, nativeReference = nativeReference,
                displayLabel = eui._unlockRegisteredElements[key].label}
        elseif key:match("^TBB_%d+$") then
            local ns = eui._ModuleNS and eui._ModuleNS[cooldowns]
            local spec = ns and ns.GetActiveSpecKey and ns.GetActiveSpecKey()
            if spec then
                result[#result + 1] = {key = key, folder = cooldowns, optional = true, fitFallback = true,
                    specKey = spec, positionTable = "tbbPositions", positionKey = key:sub(5),
                    system = "CooldownViewer", indices = "EditModeCooldownViewerSystemIndices", index = "BuffBar",
                    displayLabel = eui._unlockRegisteredElements[key].label}
            end
        end
    end
    return result
end

local function Copy(value)
    if type(value) ~= "table" then return value end
    local out = {}
    for key, child in pairs(value) do out[key] = Copy(child) end
    return out
end

local function UnavailableReason(folder)
    local api = C_AddOns
    if not (api and api.GetAddOnInfo and api.GetAddOnEnableState and api.IsAddOnLoaded) then
        return "ELLESMERE_HUD_MODULE_MISSING"
    end
    local function State(name)
        local installed, title, _, _, loadReason = api.GetAddOnInfo(name)
        if not installed then return "ELLESMERE_HUD_INSTALL_MODULE", name end
        -- Forever's incarnation name can differ from UnitName("player").
        -- The loader's current DISABLED reason is authoritative; passing the
        -- shortened character name can incorrectly report another scope enabled.
        if loadReason == "DISABLED" or api.GetAddOnEnableState(name) == 0 then
            return "ELLESMERE_HUD_ENABLE_MODULE", title or name
        end
    end
    local reason, name = State(folder)
    if reason then return reason, {name} end
    if api.GetAddOnDependencies then
        for _, dependency in ipairs({api.GetAddOnDependencies(folder)}) do
            reason, name = State(dependency)
            if reason then return reason, {name} end
        end
    end
    local _, title = api.GetAddOnInfo(folder)
    return api.IsAddOnLoaded(folder) and "ELLESMERE_HUD_CHECK_MODULE" or "ELLESMERE_HUD_RELOAD_MODULE",
        {title or folder}
end

local HUD = API.GetBridgeNamespace("HUD")
local PublicNumber, PointOrigin, FindSystem = HUD.PublicNumber, HUD.PointOrigin, HUD.FindSystem
local Scale, FrameBounds, Fits = HUD.Scale, HUD.FrameBounds, HUD.Fits

local function ProfileOffsetScale(map, targetScale, uiScale)
    -- Unit Frames and profile-root UIParent centers (e.g. World Refresh Timer)
    -- store UIParent-space offsets; Action Bars and Minimap store frame-local offsets.
    return (map.centerXY or (map.folder == units and not map.localOffsets)) and 1 or uiScale / targetScale
end

local function HasOverrideData(value, depth)
    if type(value) ~= "table" then return value ~= nil end
    if depth > 12 then return next(value) ~= nil end
    for _, child in pairs(value) do
        if HasOverrideData(child, depth + 1) then return true end
    end
    return false
end

local function HasOverrides(profile)
    if type(profile) ~= "table" then return false end
    -- The vendor lazily creates empty stores, including layouts = {}. Those
    -- do not override anything. Nonempty stores must still block the import:
    -- partial imports retain them and could overwrite the new positions later.
    -- Group names/spec assignments alone are metadata, not overridden values.
    for _, key in ipairs({"specOverrides", "condOverrides",
        "specUnlockOverrides", "condUnlockOverrides", "specBmOverrides", "condBmOverrides",
        "specDmOverrides", "condDmOverrides", "unlockOverrideAnchors"}) do
        if profile[key] and HasOverrideData(profile[key], 0) then return true end
    end
    return false
end

local function ElementFrame(eui, key)
    local element = eui._unlockRegisteredElements and eui._unlockRegisteredElements[key]
    if element and type(element.getFrame) == "function" then
        local ok, frame = pcall(element.getFrame, key)
        if ok then return frame end
    end
end

local function ElementHidden(eui, key)
    local element = eui._unlockRegisteredElements and eui._unlockRegisteredElements[key]
    if element and type(element.isHidden) == "function" then
        local ok, hidden = pcall(element.isHidden, key)
        return ok and hidden == true
    end
end

local function ElementName(eui, key)
    local element = key and eui._unlockRegisteredElements and eui._unlockRegisteredElements[key]
    return element and element.label or key
end

local function ElementOverhang(eui, key, frame, uiScale, map)
    local element = eui._unlockRegisteredElements and eui._unlockRegisteredElements[key]
    local padL, padR, padT, padB = map and map.extraLeft or 0, 0, 0, 0
    if element and type(element.getInsets) == "function" then
        local ok, l, r, t, b = pcall(element.getInsets, key)
        if ok and PublicNumber(l) then
            local scale = Scale(frame)
            local ratio = scale and uiScale and (scale / uiScale) or 1
            if l < 0 then padL = padL - l * ratio end
            if PublicNumber(r) and r < 0 then padR = padR - r * ratio end
            if PublicNumber(t) and t < 0 then padT = padT - t * ratio end
            if PublicNumber(b) and b < 0 then padB = padB - b * ratio end
        end
    end
    return padL, padR, padT, padB
end

local function GamepadMinimapObstacles(eui, uiScale)
    local obstacles = {}
    for _, map in ipairs(Mappings(eui)) do
        if map.folder == actionBars and not ElementHidden(eui, map.key) then
            local bounds = FrameBounds(ElementFrame(eui, map.key), uiScale)
            if bounds then
                bounds.key = map.key
                obstacles[#obstacles + 1] = bounds
            end
        end
    end
    for _, name in ipairs({"BuffFrame", "DebuffFrame"}) do
        local frame = _G[name]
        if frame and frame.IsVisible and not (frame.IsForbidden and frame:IsForbidden()) and frame:IsVisible() then
            local bounds = FrameBounds(frame, uiScale)
            if bounds then obstacles[#obstacles + 1] = bounds end
        end
    end
    return obstacles
end

local frameClearance = 8

local function Overlaps(left, bottom, group, obstacle)
    return left < obstacle.left + obstacle.width + frameClearance and left > obstacle.left - group.width - frameClearance
        and bottom < obstacle.bottom + obstacle.height + frameClearance
        and bottom > obstacle.bottom - group.height - frameClearance
end

local function ClearsObstacles(left, bottom, group, obstacles, members)
    for _, obstacle in ipairs(obstacles) do
        if not members[obstacle.key] and Overlaps(left, bottom, group, obstacle) then
            return false
        end
    end
    return true
end

local function ClearPosition(left, bottom, group, rect, obstacles, members, keepRow)
    if ClearsObstacles(left, bottom, group, obstacles, members) then return left, bottom end
    local xs, ys = {left}, {bottom}
    -- Any nearest clear position keeps a preferred axis or touches a padded
    -- obstacle edge. Check combinations to fit between several frames.
    for _, obstacle in ipairs(obstacles) do
        if not members[obstacle.key] then
            xs[#xs + 1] = obstacle.left - group.width - frameClearance
            xs[#xs + 1] = obstacle.left + obstacle.width + frameClearance
            if not keepRow then
                ys[#ys + 1] = obstacle.bottom - group.height - frameClearance
                ys[#ys + 1] = obstacle.bottom + obstacle.height + frameClearance
            end
        end
    end
    local bestX, bestY, bestDistance
    for _, x in ipairs(xs) do
        if x >= rect.left and x <= rect.right - group.width then
            for _, y in ipairs(ys) do
                local distance = (x - left) ^ 2 + (y - bottom) ^ 2
                if y >= rect.bottom and y <= rect.top - group.height and (not bestDistance or distance < bestDistance)
                    and ClearsObstacles(x, y, group, obstacles, members) then
                    bestX, bestY, bestDistance = x, y, distance
                end
            end
        end
    end
    return bestX or left, bestY or bottom
end

-- Forever 10.2 captures the Blizzard bar band with absolute UIParent offsets.
-- A different display size can clamp the two upper bars or both right bars
-- onto each other. Read their unclamped points and keep the original rows
-- clear of the menu and tooltip. Never save, reparent or clear a secure bar.
local recovered = {}
local yielded = setmetatable({}, {__mode = "k"})
local function SameOffset(a, b)
    return a and b and a[1] == b[1] and a[2] == b[2] and a[3] == b[3]
        and math.abs(a[4] - b[4]) < .01 and math.abs(a[5] - b[5]) < .01
end

local function CurrentPoint(frame, out)
    if not frame or not frame.GetNumPoints or not frame.GetPoint
        or (frame.IsForbidden and frame:IsForbidden()) or frame:GetNumPoints() ~= 1 then return end
    local p, parent, rel, x, y = frame:GetPoint(1)
    if not PublicNumber(x) or not PublicNumber(y) or (issecretvalue and
        (issecretvalue(p) or issecretvalue(parent) or issecretvalue(rel))) then return end
    if parent == UIParent and type(p) == "string" and type(rel) == "string" then
        out = out or {}
        out[1], out[2], out[3], out[4], out[5] = p, parent, rel, x, y
        return out
    end
end

-- EUI 10.2 replaces the action bars but leaves Blizzard's swing timers
-- and buff selection under BottomManagedFrameContainer. Let the existing
-- reversible clamp follow Modern or its already translated native menu.
-- An unprojected custom row can share Modern's original menu point.
local function UsesModernStack()
    local eui, menu = _G.EllesmereUI, _G.MicroMenuContainer
    if not eui or not ReviewedModule(actionBars)
        or not _G.EABBar_MainBar or ElementFrame(eui, "MainBar") ~= _G.EABBar_MainBar then return false end
    local rect = API.GetMainhandRect()
    local point = CurrentPoint(menu)
    local x, y = _G.MICRO_MENU_ANCHOR_OFFSET_X, _G.MICRO_MENU_ANCHOR_OFFSET_Y
    if not rect or not rect.isSpanned or not point or point[1] ~= "BOTTOM" or point[3] ~= "BOTTOM"
        or not PublicNumber(x) or not PublicNumber(y) or Scale(menu) ~= Scale(UIParent) then return false end
    local manager = _G.EditModeManagerFrame
    if manager and manager.IsActiveLayoutPreset and manager:IsActiveLayoutPreset() then
        local layout = manager:GetActiveLayoutInfo()
        if not layout or layout.layoutIndex ~= Enum.EditModePresetLayouts.Modern then return false end
    else
        x, y = x + (rect.left + rect.right - rect.screenWidth)/2, y + rect.bottom
    end
    return math.abs(point[4]-x) < .1 and math.abs(point[5]-y) < .1
end

if API.RegisterAddonData then
    API.RegisterAddonData("EllesmereUI", {ownership = {
        {role = "hud.modernRoots", name = actionBars, detect = {global = "EllesmereUI", active = UsesModernStack}},
    }})
end

-- On DISPLAY_SIZE_CHANGED the 10.2 bar layout can replace CENTER with
-- BOTTOM or RIGHT and round to a different pixel grid. Compare *unclamped*
-- origins. GetRect alone would mistake two distinct clamped bars for a match.
local function SameSource(current, original, bounds, ratio)
    if not current or current[2] ~= original[2] or current[3] ~= original[3] then return false end
    local cx, cy = PointOrigin(current[1], 0, 0, bounds.width, bounds.height)
    local ox, oy = PointOrigin(original[1], 0, 0, bounds.width, bounds.height)
    return math.abs((current[4] - original[4]) * ratio - cx + ox) < 1
        and math.abs((current[5] - original[5]) * ratio - cy + oy) < 1
end

-- The Classic LEFT anchor becomes an absolute TOPLEFT on each scale change.
-- Its Y depends on both the new root height and the newly snapped grid. Match
-- each placement against its own provider footprint, never a guessed delta.
local function SameRaidGrid(current, old, entry, saved, screenHeight)
    local w, eui = old.raid, _G.EllesmereUI
    if not w or w.sh == screenHeight or w.override or not eui or eui ~= w.eui
        or entry ~= w.entry or not eui._ModuleNS or eui._ModuleNS[raidFrames] ~= w.module
        or not eui.GetActiveProfileData or eui.GetActiveProfileData() ~= w.profile
        or saved.point ~= w.point or saved.relPoint ~= w.relPoint
        or saved.x ~= w.x or saved.y ~= w.y or w.frameScale ~= w.scale then return false end
    local snap, scale = eui.PP and eui.PP.SnapForES, Scale(UIParent)
    if not scale or Scale(_G.EllesmereUIRaidFrameContainer) ~= scale
        or type(snap) ~= "function" or type(w.module._RFBaseTopLeft) ~= "function" then return false end
    local function Matches(p, x, y, es)
        return p[1] == "TOPLEFT" and p[2] == UIParent and p[3] == "BOTTOMLEFT"
            and PublicNumber(x) and PublicNumber(y)
            and math.abs(p[4]-snap(x,es)) < .01 and math.abs(p[5]-snap(y,es)) < .01
    end
    local x,y = w.module._RFBaseTopLeft()
    return Matches(old.original, w.baseX, w.baseY, w.frameScale) and Matches(current, x, y, scale)
end

-- Preserve the existing TOPLEFT resize tolerance for older saved layouts.
local function SameRaidSource(current, old, screenHeight, entry)
    if not current or old.key ~= "RF_RaidFrames" or not entry
        or type(entry.loadPosition) ~= "function" then return false end
    local saved = entry.loadPosition(old.key)
    if type(saved) ~= "table" or not PublicNumber(saved.x) or not PublicNumber(saved.y) then return false end
    if saved.point ~= "TOPLEFT" or saved.relPoint ~= "TOPLEFT" then
        return SameRaidGrid(current, old, entry, saved, screenHeight)
    end
    if not old.screenHeight or old.screenHeight == screenHeight then return false end
    local function Matches(point, height)
        return point[1] == "TOPLEFT" and point[3] == "BOTTOMLEFT"
            and math.abs(point[4] - saved.x) < 1 and math.abs(point[5] - height - saved.y) < 1
    end
    return Matches(old.original, old.screenHeight) and Matches(current, screenHeight)
end

-- The wizard saves centres, but the raid and meter modules can reapply
-- TOPLEFT in absolute coordinates. Only accept a resize if the saved
-- centre still explains both absolute points, including their Y offset.
local function SameWizardCenter(current, old, bounds, ratio, height, entry)
    if not current or not old.wizardWidth or type(entry.loadPosition) ~= "function" then return false end
    local p = entry.loadPosition(old.key)
    if type(p) ~= "table" or p.point ~= "CENTER" or p.relPoint ~= "CENTER"
        or not PublicNumber(p.x) or not PublicNumber(p.y) then return false end
    local function Matches(point, width)
        return point[1] == "TOPLEFT" and point[3] == "BOTTOMLEFT"
            and math.abs(point[4]*ratio + bounds.width/2 - width/2 - p.x) < 1.1
            and math.abs(point[5]*ratio - bounds.height/2 - height/2 - p.y) < 1.1
    end
    return Matches(old.original, old.wizardWidth) and Matches(current, UIParent:GetWidth())
end

-- EUI_DamageMeters_State can rebuild the first unsaved meter after a
-- scale transition. Its default uses the new UIParent width even if
-- we already fitted the login point. A saved or dragged point wins.
local function ReappliedDefaultMeter(current, old, bounds, ratio, entry)
    if old.key ~= "EDM_Win1" or not current or ratio ~= 1 or not entry
        or type(entry.loadPosition) ~= "function" or old.wizardWidth then return false end
    local original = old.original
    return original[1] == "TOPLEFT" and original[3] == "BOTTOMLEFT"
        and current[1] == "TOPLEFT" and current[3] == "BOTTOMLEFT"
        and math.abs(original[5] - bounds.height - 20) < .01
        and math.abs(current[5] - bounds.height - 20) < .01
        and math.abs(current[4] + bounds.width + 20 - UIParent:GetWidth()) < .01
        and not entry.loadPosition(old.key)
end

local function OriginalPoint(frame, bounds, ratio, screenHeight, entry)
    local current, old = CurrentPoint(frame), recovered[frame]
    if old and SameOffset(current, old.applied) then return old.original, old.screenHeight end
    recovered[frame] = nil
    -- A vendor reapply of the same source is eligible. A different anchor
    -- belongs to the player or another mover until that point changes.
    if old and not SameSource(current, old.original, bounds, ratio)
        and not ReappliedDefaultMeter(current, old, bounds, ratio, entry)
        and not SameWizardCenter(current, old, bounds, ratio, screenHeight, entry)
        and not SameRaidSource(current, old, screenHeight, entry) then yielded[frame] = current end
    if SameOffset(current, yielded[frame]) then return end
    yielded[frame] = nil
    return current
end

-- Plan against the same base footprint whether we join a larger tier
-- or log in already in it. Fitting the tier itself loses its offset at
-- the first clamped edge. Accept only the provider's own snapped point.
local function RaidBase(eui, b, rect)
    local module = eui._ModuleNS and eui._ModuleNS[raidFrames]
    local p = b.original
    if not module or not ReviewedModule(raidFrames) or not module._RFResolveTierOverride
        or not module._GetEffectiveRaidSize or not module._RFBaseTopLeft or not module._RFTierTopLeft
        or not module._RFEffectiveGrowth or not module._RFGroupCentered
        or p[1] ~= "TOPLEFT" or p[3] ~= "BOTTOMLEFT" or b.ratio ~= 1
        or Fits(b, rect, 1) or b.width > rect.width or b.height > rect.height then return end
    local profile = eui.GetActiveProfileData and eui.GetActiveProfileData()
    local s = profile and profile.addons and profile.addons[raidFrames]
    if not s or not s.raidSizeOverrides or not next(s.raidSizeOverrides) then return end
    -- The provider may walk the entire roster when some groups are hidden.
    -- Reuse the last placement callback's tier on settled recovery ticks.
    local old = recovered[b.frame]
    local watch = old and old.raid
    local ov
    if watch and watch.module == module and watch.profile == profile and old.original == p then
        ov = watch.override
    else
        ov = select(2, module._RFResolveTierOverride(module._GetEffectiveRaidSize()))
    end
    if not ov then return end
    local ug, gg = module._RFEffectiveGrowth(ov.unitGrowth or s.unitGrowth or "DOWN",
        ov.groupGrowth or s.groupGrowth or "RIGHT", s.mergeGroups)
    local x, y = module._RFTierTopLeft(b.width, b.height, ug, gg, ov.offsetX or 0, ov.offsetY or 0,
        module._RFGroupCentered(ov, gg))
    local snap = eui.PP and eui.PP.SnapForES
    local scale = Scale(b.frame)
    if not x or not snap or not scale or math.abs(snap(x, scale)-p[4]) >= .01
        or math.abs(snap(y, scale)-p[5]) >= .01 then return end
    local left, top, width, height = module._RFBaseTopLeft()
    local base = {left=snap(left, scale), bottom=snap(top, scale)-height, width=width, height=height}
    if Fits(base, rect, 1) then return end
    b.raidTier = {rect=rect, width=b.width, height=b.height}
    b.left, b.bottom, b.width, b.height = base.left, base.bottom, width, height
end

local function RaidTarget(p, rect, b, ratio, dx, dy)
    local left = math.max(rect.left, math.min(p[4]*ratio + dx, rect.right - b.width))
    local top = math.max(rect.bottom + b.height, math.min(p[5]*ratio + dy, rect.top))
    return {"TOPLEFT", UIParent, "BOTTOMLEFT", left/ratio, top/ratio}
end

-- An explicit CENTER pick is indistinguishable from a wizard default
-- in GetPoint. 10.2.6 also restores this choice on Unlock discard.
local function ChatDefaults(eui)
    if ReviewedModule("EllesmereUI") then return ReviewedModule(chat) end
    if not Reviewed("chat",chat) or eui._applyingSavedPositions then return false end
    local module = eui._ModuleNS and eui._ModuleNS[chat]
    local panel = module and module.ECHAT
    if not panel or type(panel.DB) ~= "function" or module._chatSizingActive
        or module._chatCanonPending or module._chatUnlockReset then return false end
    -- In 10.2.7 EnsureChatClampInsets sets this on an inset change. It
    -- can remain set until the next provider placement after UI scaling.
    -- It does not change the saved anchor or imply an Unlock edit.
    if module._chatReanchor and ModuleVersion(chat) ~= "10.2.7" then return false end
    local cfg = panel.DB()
    return type(cfg) == "table" and cfg.chatScreenPoint == nil and not cfg.chatSize
end

local function ReadMover(eui, key, name, uiScale, rect, includeHidden, unit, existingOnly, entering)
    if key == "ECHAT_MainChat" and not ChatDefaults(eui) then return end
    local frame
    if existingOnly then
        -- QoL keeps these anchors even when their Unlock entry is absent
        -- or disabled. The loot roll getter would create a missing frame.
        frame = _G[name]
    else
        if ElementHidden(eui, key) then return end
        frame = ElementFrame(eui, key)
    end
    if not frame or not Scale(frame) or not frame.GetParent or not frame.IsVisible
        or (existingOnly and (frame:GetName() ~= name or frame:IsProtected()))
        or (not includeHidden and not frame:IsVisible())
        or eui.IsUnlockAnchored(key) then return end
    if name then
        if frame ~= _G[name] then return end
    elseif not frame.GetName or frame:GetName() then
        -- The party, flight timer and several alert roots are anonymous.
        return
    end
    local parent = frame:GetParent()
    -- 10.2.7 queues the crop reparent one update after applying the
    -- UIParent point. Accept only Blizzard's original container in that
    -- interval. OriginalPoint still requires a sole UIParent anchor.
    if entering and key=="EBS_Minimap" and parent and _G.MinimapCluster
        and parent==MinimapCluster.MinimapContainer and Scale(parent)
        and parent:GetParent()==MinimapCluster then parent=UIParent end
    -- EUI_Minimap_Apply wraps the square Forever map in an anonymous crop
    -- frame. Its only anchor follows the map itself. The map's own saved
    -- point still belongs to UIParent, so leave the crop and its pins intact.
    if key == "EBS_Minimap" and parent and parent ~= UIParent and Scale(parent)
        and parent.GetName and not parent:GetName() and parent:GetParent() == UIParent
        and parent:GetNumPoints() == 1 then
        local p, target, rel, x, y = parent:GetPoint(1)
        if issecretvalue and (issecretvalue(p) or issecretvalue(target) or issecretvalue(rel)
            or issecretvalue(x) or issecretvalue(y)) then return end
        if p == "CENTER" and target == frame and rel == "CENTER" and x == 0 and y == 0 then parent = UIParent end
    end
    -- EUI_UnitFrames_Init inserts a visibility wrapper for the player alone
    -- after spawning it. Validate its identity and the original hider chain.
    if unit and key == "player" and parent and parent == frame._visWrap then
        if not Scale(parent) or not parent.GetParent or parent:GetParent() ~= _G.EllesmereUIUnitFrames_Hider then return end
        parent = parent:GetParent()
    end
    if parent ~= UIParent and not (unit and parent and parent == _G.EllesmereUIUnitFrames_Hider
        and Scale(parent) and parent:GetParent() == UIParent) then return end
    for child, link in pairs(EllesmereUIDB and EllesmereUIDB.unlockAnchors or {}) do
        if type(link) == "table" and link.target == key then
            -- The stock-style unit cast strip follows its own unit, including
            -- when its geometry is restricted. Never detach or move the strip.
            if not unit or child ~= key .. "Castbar" or link.side ~= "BOTTOM"
                or link.mode or (link.offsetX or 0) ~= 0 or (link.offsetY or 0) ~= 0 then return end
        end
    end
    local b = FrameBounds(frame, uiScale)
    if not b then return end
    local ratio = Scale(frame) / uiScale
    local original, sourceHeight = OriginalPoint(frame, b, ratio, rect.screenHeight, eui._unlockRegisteredElements[key])
    if not original then return end
    local x, y = PointOrigin(original[3], 0, 0, rect.screenWidth, rect.screenHeight)
    local dx, dy = PointOrigin(original[1], 0, 0, b.width, b.height)
    b.left, b.bottom = x + original[4] * ratio - dx, y + original[5] * ratio - dy
    b.frame, b.original, b.ratio, b.key = frame, original, ratio, key
    b.sourceHeight = sourceHeight or rect.screenHeight
    if key == "RF_RaidFrames" and rect.isSpanned then
        API.CallBridgeFeature("EllesmereUI", "raidBase", RaidBase, eui, b, rect)
    end
    return b
end

local function PlanOffset(plan, row, dx, dy)
    if math.abs(dx) < .01 and math.abs(dy) < .01 then return end
    local p = row.original
    plan[row.frame] = {original = p, key = row.key,
        applied = {p[1], p[2], p[3], p[4] + dx / row.ratio, p[5] + dy / row.ratio}}
    if row.raidTier then
        local fit = plan[row.frame]
        fit.applied = RaidTarget(p, row.raidTier.rect, row.raidTier, row.ratio, dx, dy)
        fit.baseDX, fit.baseDY = dx, dy
    end
    row.left, row.bottom = row.left + dx, row.bottom + dy
    if row.key == "EQT_Tracker" then
        -- AlignedSidePlan runs before these points are committed. Keep
        -- this refresh's destination so the columns only move once.
        plan[row.frame].trackerBounds = {left=row.left, bottom=row.bottom, width=row.width, height=row.height}
    end
end

-- EUI 10.2 registers the same optional alerts independently of LayoutSets.
-- They can be hidden until the event, so project the stock anchor ahead of
-- the first display. Never write to the profile or reposition a linked child.
local centerIndicators = {
    {key="EUI_CombatAlert", y=169},
    {key="EUI_GroupDeathAlert", y=180},
    {key="EUI_TargetDistance", y=120},
    {key="EUI_SelfCombatText", y=-140, point="BOTTOM"},
    {key="EUI_LootRolls", name="EllesmereUILootRolls", y=250, existingOnly=true},
    {key="EUI_MovementAlert", name="EUI_MovementAlertFrame", y=50, existingOnly=true},
    {key="EUI_TimeSpiralAlert", name="EUI_TimeSpiralFrame", y=100, existingOnly=true},
    {key="EUI_GatewayShardAlert", name="EUI_GatewayShardFrame", y=150, existingOnly=true},
    {key="ECHAT_WhisperAlert", y=-180, point="TOP", relative="TOP"},
    {key="ERB_SwingTimer", name="ERB_SwingTimerFrame", y=-130},
    {key="ERB_GCDBar", name="ERB_GCDBarFrame", y=-78},
    {key="ERB_TotemBar", name="ERB_TotemBarFrame", y=-120},
    {key="ERB_MirrorBars", name="ERB_MirrorBars", y=300},
}

local function PlanIndicators(plan, eui, rect, scale)
    local dx = (rect.left + rect.right - rect.screenWidth) / 2
    local dy = (rect.bottom + rect.top - rect.screenHeight) / 2
    for _, spec in ipairs(centerIndicators) do
        local row = (spec.existingOnly or eui._unlockRegisteredElements[spec.key])
            and ReadMover(eui, spec.key, spec.name, scale, rect, true, nil, spec.existingOnly)
        local p = row and row.original
        if p and p[1] == (spec.point or "CENTER") and p[3] == (spec.relative or "CENTER")
            and math.abs(p[4]) < .6 and math.abs(p[5] - spec.y) < .6 then
            PlanOffset(plan, row, dx, p[3] == "TOP" and rect.top - rect.screenHeight or dy)
            if plan[row.frame] then plan[row.frame].independent = true end
        end
    end
    -- These one-unit roots have no Unlock entry. The crosshair arms and
    -- any resources still on their default parent move with their root.
    local function Origin(name, y)
        local frame = _G[name]
        local factor = Scale(frame)
        if not factor or frame:GetParent() ~= UIParent or frame:IsProtected() then return end
        local bounds = FrameBounds(frame, factor)
        -- GetRect rounds opposite edges independently. At 5120 px the
        -- one-unit resource origin measured 1.000186 by 0.999987.
        if not bounds or math.abs(bounds.width - 1) >= .01 or math.abs(bounds.height - 1) >= .01 then return end
        local ratio = factor / scale
        local p = OriginalPoint(frame, bounds, ratio, rect.screenHeight)
        if p and p[1] == "CENTER" and p[3] == "CENTER" and math.abs(p[4]) < .01 and math.abs(p[5] - y) < .01 then
            plan[frame] = {key=name, original=p, independent=true,
                applied={"CENTER",UIParent,"CENTER",p[4]+dx/ratio,p[5]+dy/ratio}}
        end
    end
    Origin("EUI_CharacterCrosshair", 0)
    Origin("EllesmereUIResourceBarsFrame", -100)
end

local function FitClear(plan, row, rect, obstacles, left, bottom, keepRow)
    left = math.max(rect.left, math.min(left, rect.right - row.width))
    bottom = math.max(rect.bottom, math.min(bottom, rect.top - row.height))
    local x, y = ClearPosition(left, bottom, row, rect, obstacles, {}, keepRow)
    if x + row.width > rect.right or y + row.height > rect.top
        or not ClearsObstacles(x, y, row, obstacles, {}) then return end
    PlanOffset(plan, row, x - row.left, y - row.bottom)
    obstacles[#obstacles + 1] = row
    return true
end

local function ReserveCastStrip(eui, row)
    local key = row.key .. "Castbar"
    local strip = eui._unlockRegisteredElements[key]
    if strip and type(strip.getSize) == "function" and eui.IsUnlockAnchored(key) then
        -- Only the configured size is public when the strip follows an aura.
        local _, height = strip.getSize(key)
        if PublicNumber(height) and height > 0 then
            row.bottom = row.bottom - height * row.ratio
            row.height = row.height + height * row.ratio
        end
    end
end

-- EUI 10.2's old two-row layout can mix a bottom-centred player with
-- a right-relative target and the stock centre-relative target of target.
-- Require the live points to still match the saved profile. A drag, a
-- different mini or nonstandard links leave the unit arrangement alone.
local function SavedUnit(eui, key, name, point, rect, uiScale)
    local row = ReadMover(eui, key, name, uiScale, rect, true, true)
    if not row or row.original[1] ~= point or row.original[3] ~= point or not Fits(row, rect, 1) then return end
    local entry = eui._unlockRegisteredElements[key]
    local pos = type(entry.loadPosition) == "function" and entry.loadPosition(key)
    if type(pos) ~= "table" or (pos.point or "CENTER") ~= point or (pos.relPoint or pos.point or "CENTER") ~= point
        or not PublicNumber(pos.x) or not PublicNumber(pos.y)
        or math.abs(row.original[4] * row.ratio - pos.x) >= 1
        or math.abs(row.original[5] * row.ratio - pos.y) >= 1 then return end
    if key == "targettarget" and (math.abs(pos.x - 383) >= 1 or math.abs(pos.y + 152.5) >= 1) then return end
    ReserveCastStrip(eui, row)
    return row
end

local function MixedUnits(eui, rect, uiScale)
    local player = SavedUnit(eui, "player", "EllesmereUIUnitFrames_Player", "BOTTOM", rect, uiScale)
    local target = SavedUnit(eui, "target", "EllesmereUIUnitFrames_Target", "BOTTOMRIGHT", rect, uiScale)
    local mini = SavedUnit(eui, "targettarget", "EllesmereUIUnitFrames_TargetTarget", "CENTER", rect, uiScale)
    if player and target and mini and player.original[4] > 0 and target.original[4] < 0
        and math.abs(player.bottom + player.height - target.bottom - target.height) < 8
        and Overlaps(mini.left, mini.bottom, mini, player) then
        return {player = player, target = target, targettarget = mini}
    end
end

local function AtSavedSideBar(eui, row)
    local entry = eui._unlockRegisteredElements[row.key]
    local pos = type(entry.loadPosition) == "function" and entry.loadPosition(row.key)
    return type(pos) == "table" and (pos.point == "CENTER" or pos.point == "RIGHT")
        and pos.relPoint == "BOTTOMLEFT" and PublicNumber(pos.x) and PublicNumber(pos.y)
        and SameSource(row.original, {pos.point, UIParent, pos.relPoint, pos.x, pos.y}, row, row.ratio)
end

local function PlanBars(eui, rect, uiScale)
    local function Bar(key)
        local b = ReadMover(eui, key, "EABBar_" .. key, uiScale, rect, key == "PetBar")
        if b and b.original[3] == "BOTTOMLEFT" then return b end
    end
    local main, second, third = Bar("MainBar"), Bar("Bar2"), Bar("Bar3")
    -- Only the two-row Forever arrangement, with a displaced lower bar on
    -- the span or a right-hand upper bar clamped over its neighbour.
    if not main or not second or not third or main.width < 4 * main.height
        or second.width < 4 * second.height or third.width < 4 * third.height
        or main.bottom < rect.bottom or main.bottom > rect.bottom + main.height
        or math.abs(second.left - main.left) > main.height
        or math.abs(second.bottom - third.bottom) > 2
        or second.bottom < main.bottom + main.height or second.bottom > main.bottom + 3 * main.height
        or third.left < second.left + second.width - 1
        or third.left > second.left + second.width + main.height
        or (Fits(main, rect, 1) and Fits(second, rect, 1) and Fits(third, rect, 1)) then return end
    local plan, obstacles = {}, {}
    local function Obstacle(frame)
        if frame and Scale(frame) and frame.IsVisible and frame:IsVisible() then
            local bounds = FrameBounds(frame, uiScale)
            if bounds then obstacles[#obstacles + 1] = bounds end
        end
    end
    Obstacle(_G.MicroMenuContainer)
    Obstacle(_G.BagsBar)
    for _, key in ipairs({"EBS_Minimap", "EQT_Tracker", "ECHAT_MainChat", "QueueStatus",
        "CDM_cooldowns", "CDM_utility", "CDM_buffs"}) do
        Obstacle(ElementFrame(eui, key))
    end
    local mixed = MixedUnits(eui, rect, uiScale)
    if mixed then
        local player, target = mixed.player, mixed.target
        obstacles[#obstacles + 1] = target
        if Overlaps(player.left, player.bottom, player, target) then
            -- On a single window the right-relative target can land to the
            -- player's left. Leave the target and its cast link in place.
            if not FitClear(plan, player, rect, obstacles, target.left - player.width - frameClearance,
                player.bottom, true) then return end
        else
            obstacles[#obstacles + 1] = player
        end
    else
        Obstacle(ElementFrame(eui, "player"))
    end
    local tooltip
    if EllesmereUIDB and EllesmereUIDB.customTooltips ~= false and not EllesmereUIDB.tooltipAnchorCursor then
        tooltip = ReadMover(eui, "EUI_TooltipAnchor", "EllesmereUI_TooltipFixedAnchor", uiScale, rect)
    end
    if not tooltip then
        Obstacle(ElementFrame(eui, "EUI_TooltipAnchor"))
    elseif Fits(tooltip, rect, 1) and ClearsObstacles(tooltip.left, tooltip.bottom, tooltip, obstacles, {}) then
        obstacles[#obstacles + 1] = tooltip
        tooltip = nil
    end
    local band = {main, second, third}
    for _, key in ipairs({"StanceBar", "PetBar"}) do
        local b = Bar(key)
        if b and math.abs(b.left - main.left) <= main.height and b.bottom >= second.bottom + second.height then
            band[#band + 1] = b
        end
    end
    local dx = (rect.left + rect.right - main.left - third.left - third.width) / 2
    for _, b in ipairs(band) do
        if not FitClear(plan, b, rect, obstacles, b.left + dx, b.bottom, true) then return end
    end
    local right, left = Bar("Bar4"), Bar("Bar5")
    if left and right and right.height > right.width * 4 and left.height > left.width * 4
        and math.abs(left.bottom - right.bottom) < 2 and right.left >= left.left + left.width - 1
        and right.left < left.left + 2 * left.width then
        local pair = {left = left.left, bottom = left.bottom, width = right.left + right.width - left.left,
            height = math.max(left.height, right.height)}
        local inside = Fits(pair, rect, 1)
        if not inside or (mixed and Overlaps(pair.left, pair.bottom, pair, mixed.target)
            and AtSavedSideBar(eui, left) and AtSavedSideBar(eui, right)) then
            local x, y = ClearPosition(inside and pair.left or rect.right - pair.width,
                pair.bottom, pair, rect, obstacles, {}, inside)
            if x >= rect.left and x + pair.width <= rect.right and y >= rect.bottom and y + pair.height <= rect.top
                and ClearsObstacles(x, y, pair, obstacles, {}) then
                PlanOffset(plan, left, x - pair.left, y - pair.bottom)
                PlanOffset(plan, right, x - pair.left, y - pair.bottom)
            end
        end
    end
    if left then obstacles[#obstacles + 1] = left end
    if right then obstacles[#obstacles + 1] = right end
    if mixed then
        local mini, target = mixed.targettarget, mixed.target
        -- The toast can be hidden in play while its Unlock handle still
        -- occupies the space immediately to the right of the target.
        local toast = ReadMover(eui, "ECHAT_BNToast", "BNToastFrame", uiScale, rect, true)
        if toast and Fits(toast, rect, 1) then obstacles[#obstacles + 1] = toast end
        if not FitClear(plan, mini, rect, obstacles, target.left + target.width + frameClearance,
            target.bottom + target.height - mini.height) then return end
    end
    local shard = ReadMover(eui, "EBS_ShardTransfer", "EllesmereUI_ShardTransferAnchor", uiScale, rect)
    if shard and rect.isSpanned and not Fits(shard, rect, 1) then
        FitClear(plan, shard, rect, obstacles, rect.left + 32, shard.bottom)
    elseif shard then obstacles[#obstacles + 1] = shard end
    -- Only the EUI slot is adjusted. EUI still owns GameTooltip, its growth
    -- direction and the saved fixed position that it reapplies on hover.
    local low = {left = rect.left, right = rect.right, bottom = rect.bottom,
        top = rect.bottom + (rect.top - rect.bottom) / 3}
    if tooltip and not FitClear(plan, tooltip, tooltip.bottom + tooltip.height <= low.top and low or rect,
        obstacles, tooltip.left, tooltip.bottom) then
        obstacles[#obstacles + 1] = tooltip
    end
    -- EDM defaults to a 20-unit bottom-right inset calculated on load.
    -- A header drag or a resize saves a position and ends temporary fitting.
    local meter = ReadMover(eui, "EDM_Win1", "EllesmereUIDMFrame1", uiScale, rect)
    local entry = eui._unlockRegisteredElements.EDM_Win1
    if meter and meter.original[1] == "TOPLEFT" and meter.original[3] == "BOTTOMLEFT"
        and math.abs(meter.bottom - 20) < 1 and type(entry.loadPosition) == "function"
        and not entry.loadPosition("EDM_Win1") then
        -- Unlock reveals the pet even when it is absent. Reserve its saved
        -- footprint so the recovered meter leaves that handle accessible.
        local pet = ReadMover(eui, "pet", "EllesmereUIUnitFrames_Pet", uiScale, rect, true, true)
        if pet and Fits(pet, rect, 1) then obstacles[#obstacles + 1] = pet end
        local x, y = rect.right - meter.width - 20, rect.bottom + 20
        if not FitClear(plan, meter, low, obstacles, x, y) then
            FitClear(plan, meter, rect, obstacles, x, y)
        end
    end
    return plan, obstacles, mixed
end

-- Forever 1.60.1.71542 / EUI 10.2. Unlock creates live, draggable movers
-- even for dormant units and raid containers. Fit their real roots before
-- EUI takes its snapshot. The saved profile, visibility and links stay EUI's.
local hudRoots = {
    {key = "player", name = "EllesmereUIUnitFrames_Player", unit = true},
    {key = "target", name = "EllesmereUIUnitFrames_Target", unit = true},
    {key = "focus", name = "EllesmereUIUnitFrames_Focus", unit = true},
    {key = "pet", name = "EllesmereUIUnitFrames_Pet", unit = true},
    {key = "targettarget", name = "EllesmereUIUnitFrames_TargetTarget", unit = true},
    {key = "boss", name = "EllesmereUIUnitFrames_Boss1", unit = true},
    {key = "ERB_CastBar", name = "ERB_CastBarFrame"},
    {key = "EABR_Reminders", name = "EABR_Anchor"},
    {key = "EUI_FlightTimer"},
    {key = "RF_RaidFrames", name = "EllesmereUIRaidFrameContainer"},
    {key = "RF_PartyFrames"},
    {key = "ECHAT_BNToast", name = "BNToastFrame"},
}

-- EUI 10.2, EllesmereUI_LayoutSets.lua, SETS.foreverclassic. The three
-- bottom formations follow a common (invisible) screen edge. Their native
-- offsets also describe deliberate overlaps, including target-of-target.
-- Do not split those formations into individually clamped rectangles.
local function ForeverClassic(eui, rect)
    local links = EllesmereUIDB and EllesmereUIDB.unlockAnchors
    if type(links) ~= "table" or type(eui.PropagateAnchorChain) ~= "function"
        or type(eui.IsScreenEdgeKey) ~= "function" or not eui.IsScreenEdgeKey("SCREEN_BOTTOM")
        or not ElementFrame(eui, "SCREEN_BOTTOM") then return false end
    -- EUI snaps every imported link to the nearest physical pixel. A 1440p
    -- reload at 64% scale reports -39.16667, 1.66667 for the -39, 2 link.
    local function MatchesOffset(actual, expected)
        return PublicNumber(actual) and math.abs(actual - expected) < .51
    end
    local function Point(key, target, sourcePoint, targetPoint, x, y)
        local a = links[key]
        return type(a) == "table" and a.mode == "POINT" and a.target == target
            and a.sourcePoint == sourcePoint and a.targetPoint == targetPoint
            and MatchesOffset(a.offsetX, x) and MatchesOffset(a.offsetY or 0, y) and not a.edge
    end
    local player, utility = links.player, links.CDM_utility
    -- The compact look uses the height of the display at setup time.
    -- On a stacked or mixed-height span UIParent can be twice as tall.
    local compact = math.max(.8, math.min(1, (rect and rect.height or UIParent:GetHeight())/1000))
    local unitOffset = -math.floor(220 * compact + .5)
    if not (Point("MainBar", "SCREEN_BOTTOM", "BOTTOMRIGHT", "TOP", -39, 2)
        and Point("Bar2", "MainBar", "BOTTOMLEFT", "TOPLEFT", 35, 25)
        and Point("Bar3", "Bar2", "BOTTOMLEFT", "BOTTOMRIGHT", 10, 0)
        and type(player) == "table" and PublicNumber(player.offsetY)
        and (Point("player", "SCREEN_BOTTOM", "BOTTOMRIGHT", "TOP", -220, player.offsetY)
            or Point("player", "SCREEN_BOTTOM", "BOTTOMRIGHT", "TOP", unitOffset, player.offsetY))
        and Point("target", "player", "BOTTOMLEFT", "BOTTOMRIGHT", 441, -6)) then return false end
    if utility and (utility.target ~= "SCREEN_BOTTOM" or utility.side ~= "TOP"
        or not MatchesOffset(utility.offsetX or 0, 0) or utility.edge) then return false end
    for key, link in pairs(links) do
        if type(link) == "table" and link.target == "SCREEN_BOTTOM" and key ~= "MainBar"
            and key ~= "player" and key ~= "CDM_utility" then return false end
    end
    return true
end

-- When Offhand is re-enabled on the stock Modern preset, the linked HUD
-- supplies its own units and bars. Leave translation of the remaining
-- Blizzard defaults (including the menu and right column) to Mainhand.
local function NativePreset()
    local eui = _G.EllesmereUI
    return eui and Reviewed("hud",actionBars) and ReviewedHUD()
        and _G.EABBar_MainBar and ElementFrame(eui, "MainBar") == _G.EABBar_MainBar
        and not (eui.GetActiveProfileData and HasOverrides(eui.GetActiveProfileData()))
        and ForeverClassic(eui, API.GetMainhandRect())
end
if API.RegisterAddonData then
    API.RegisterAddonData("EllesmereUI", {ownership = {
        {role="hud.modernPreset", name=actionBars, detect={global="EllesmereUI", active=NativePreset}},
    }})
end

-- Forever Classic links the player to the same area as the independent
-- Modern personal display. Advertise only the reviewed stock link, leaving
-- the secure unit and all custom placements under provider control.
local function ClassicPlayerOverlap()
    local eui = _G.EllesmereUI
    if not eui or not ReviewedModule(units) or not ReviewedModule(actionBars)
        or not _G.EllesmereUIUnitFrames_Player or eui._unlockActive
        or ElementFrame(eui,"player") ~= _G.EllesmereUIUnitFrames_Player
        or not ForeverClassic(eui, API.GetMainhandRect()) then return false end
    return math.abs(EllesmereUIDB.unlockAnchors.player.offsetY - 372) < .51
        and not (eui.GetActiveProfileData and HasOverrides(eui.GetActiveProfileData()))
end
if API.RegisterAddonData then
    API.RegisterAddonData("EllesmereUI", {ownership = {
        {role="hud.classicPlayerOverlap", name=units, detect={global="EllesmereUI", active=ClassicPlayerOverlap}},
    }})
end

-- PropagateAnchorChain batches these links until the next update. Reuse
-- 10.2's drag-aware synchronous resize helper for the stock cooldown chain
-- while the new bottom edge is in place, without writing any saved points.
local function SyncClassicCooldowns(eui)
    if type(eui.ReapplyOwnAnchor) ~= "function" or eui._unlockActive
        or (eui.IsUnlockModeActive and eui:IsUnlockModeActive())
        or not ReviewedModule(cooldowns) then return end
    local links = EllesmereUIDB.unlockAnchors
    if not links.CDM_utility then return end
    eui.ReapplyOwnAnchor("CDM_utility")
    local function Follows(key, parent, gap)
        local link = links[key]
        return type(link) == "table" and link.target == parent and link.mode == "POINT" and not link.edge
            and link.sourcePoint == "BOTTOM" and link.targetPoint == "TOP"
            and PublicNumber(link.offsetX or 0) and math.abs(link.offsetX or 0) < .51
            and PublicNumber(link.offsetY) and math.abs(link.offsetY - gap) < .51
    end
    if not Follows("CDM_cooldowns", "CDM_utility", 4) then return end
    eui.ReapplyOwnAnchor("CDM_cooldowns")
    if Follows("CDM_buffs", "CDM_cooldowns", 5) then eui.ReapplyOwnAnchor("CDM_buffs") end
end

-- EUI_UnlockMode.lua registers this one-unit strip with two points. EUI
-- computes the actual, pixel-snapped child positions in both play and
-- Unlock Mode from its bounds. Never edit the saved links or secure bars.
local projectedEdges = {}
local function ProjectEdge(eui, rect, key)
    local side = key == "SCREEN_RIGHT"
    local strip = rect and ElementFrame(eui, key)
    local function Points(area)
        if side then
            local x = area and area.right - area.screenWidth or 0
            return {"TOPLEFT", UIParent, "TOPRIGHT", x, area and area.top - area.screenHeight or 0},
                {"BOTTOMLEFT", UIParent, "BOTTOMRIGHT", x, area and area.bottom or 0}
        end
        local y = area and area.bottom or 0
        return {"TOPLEFT", UIParent, "BOTTOMLEFT", area and area.left or 0, y},
            {"TOPRIGHT", UIParent, "BOTTOMRIGHT", area and area.right - area.screenWidth or 0, y}
    end
    local function Matches(frame, first, second)
        if not frame or not Scale(frame) or frame:GetParent() ~= UIParent
            or frame:GetNumPoints() ~= 2 or (frame.IsProtected and frame:IsProtected()) then return false end
        local a, b = {frame:GetPoint(1)}, {frame:GetPoint(2)}
        if issecretvalue then
            for i=1,5 do if issecretvalue(a[i]) or issecretvalue(b[i]) then return false end end
        end
        if a[1] ~= first[1] then a, b = b, a end
        return SameOffset(a, first) and SameOffset(b, second)
    end
    local function Place(frame, first, second, provider)
        if not API.PlaceBridgeWindow("EllesmereUI", "classicEdge", frame, first, second) then return false end
        API.CallBridgeFeature("EllesmereUI", "classicLinks", provider.PropagateAnchorChain, key)
        return true
    end
    local origA, origB = Points()
    local a, b = Points(rect)
    local old = projectedEdges[key]
    if old then
        if Matches(old.frame, old.a, old.b) then
            if strip == old.frame and SameOffset(a, old.a) and SameOffset(b, old.b) then return true end
            if not Place(old.frame, origA, origB, old.provider) then return end
        end
        projectedEdges[key] = nil
    end
    if strip and Matches(strip, origA, origB) and Place(strip, a, b, eui) then
        projectedEdges[key] = {frame = strip, a = a, b = b, provider = eui}
        if not side then API.CallBridgeFeature("EllesmereUI", "classicCooldowns", SyncClassicCooldowns, eui) end
        return true
    end
end

-- Only move the right edge if the vertical Forever Classic bar is its
-- sole child. A user link on this shared edge must keep its own position.
local function ClassicRight(eui, rect, checkInPlace)
    if not checkInPlace and math.abs(rect.right-rect.screenWidth) < .01
        and math.abs(rect.top-rect.screenHeight) < .01 and math.abs(rect.bottom) < .01 then return end
    local links = EllesmereUIDB.unlockAnchors
    local bar = links.Bar4
    if type(bar) ~= "table" or bar.target ~= "SCREEN_RIGHT" or bar.side ~= "LEFT" or bar.edge
        or not PublicNumber(bar.offsetY) or math.abs(bar.offsetY + 23) > .51 or (bar.offsetX or 0) ~= 0
        or not eui.IsScreenEdgeKey("SCREEN_RIGHT") then return end
    for k, v in pairs(links) do
        if k ~= "Bar4" and type(v) == "table" and v.target == "SCREEN_RIGHT" then return end
    end
    return rect
end

local function Unlinked(eui, key)
    if type(eui.IsUnlockAnchored) ~= "function" or eui.IsUnlockAnchored(key) then return false end
    local links = EllesmereUIDB and EllesmereUIDB.unlockAnchors or {}
    if links[key] then return false end
    for _, link in pairs(links) do
        if type(link) == "table" and (link.target == key
            or (type(link.fallback) == "table" and link.fallback.target == key)) then return false end
    end
    return true
end

local function PairedCorners(slot, timer)
    return slot and PublicNumber(slot.centerX) and PublicNumber(slot.centerY)
        and timer and PublicNumber(timer.centerX) and PublicNumber(timer.centerY)
        and math.abs(timer.centerX + slot.centerX - 4) < 1
        and math.abs(timer.centerY - slot.centerY - 178.5) < 1
end

-- Independent roots from the Forever Classic wizard. Its corner anchors
-- are stored as CENTER offsets for the display on which Finish was clicked.
-- Infer that size from Layout.WriteTooltip (20 inset, 375 x 150 meter,
-- 8 gap, 280 x 165 tooltip). Validate each root against its own stock
-- offset before translating it. A drag or an imported custom point wins.
local function ClassicPlan(eui, rect, scale, cornersOnly)
    local plan = {}
    local profile = eui.GetActiveProfileData and eui.GetActiveProfileData()
    local slot = profile and profile.tooltipFixedPos
    local map = eui._unlockRegisteredElements.EBS_Minimap
    local pos = map and map.loadPosition and map.loadPosition("EBS_Minimap")
    local hw, hh
    if pos and pos.point == "CENTER" and pos.relPoint == "CENTER" and PublicNumber(pos.x)
        and PublicNumber(pos.y) and (cornersOnly or
            math.abs((pos.y + 124) * .6208 - EllesmereUIDB.unlockAnchors.player.offsetY) < 1) then
        hw, hh = pos.x + 118.33, pos.y + 124
    end
    local function Move(key, name, x, y, tx, ty, unit)
        local row = ReadMover(eui, key, name, scale, rect, true, unit)
        if not row then return end
        local dx, dy = tx - x, ty - y
        if math.abs(row.left - x) > 1.5 or math.abs(row.bottom - y) > 1.5 then return end
        if math.abs(dx) < 1 and math.abs(dy) < 1 then
            -- A corner already on its intended edge needs no second shift
            -- when WizardPlan processes the independent centre anchors.
            if cornersOnly then
                plan[row.frame] = {key=key, original=row.original, applied=row.original, independent=true}
            end
            return
        end
        PlanOffset(plan, row, dx, dy)
        if plan[row.frame] then plan[row.frame].independent = true end
    end
    local cx, cy = rect.screenWidth / 2, rect.screenHeight / 2
    local mx, my = (rect.left + rect.right) / 2, (rect.bottom + rect.top) / 2
    local function Center(key, name, x, y, tx, ty, unit)
        local b = FrameBounds(ElementFrame(eui, key), scale)
        if b then Move(key, name, cx+x-b.width/2, cy+y-b.height/2,
            tx-b.width/2, ty-b.height/2, unit) end
    end
    -- A wizard run on the span writes a new chat centre but can retain
    -- the original minimap and tooltip. Later layout choices write toast
    -- offsets from that chat in absolute UIParent coordinates.
    local module = profile and profile.addons and profile.addons[chat]
    local panel = module and module.chat
    local saved = panel and panel.chatPosition
    if rect.isSpanned and saved and saved.point == "CENTER" and saved.relPoint == "CENTER"
        and PublicNumber(saved.x) and PublicNumber(saved.y)
        and math.abs(cx + saved.x - 275) < 1 and math.abs(cy + saved.y - 222) < 1 then
        Center("ECHAT_MainChat", "ChatFrame1", saved.x, saved.y, rect.left+275, rect.bottom+222)
        local toast = panel.toastPosition
        if toast and toast.point == "BOTTOMLEFT" and toast.relPoint == "BOTTOMLEFT"
            and PublicNumber(toast.x) and PublicNumber(toast.y) and math.abs(toast.y - 345.5) <= 1
            and (math.abs(toast.x-2) < 1 or math.abs(toast.x+58-rect.left) < 1) then
            Move("ECHAT_BNToast", "BNToastFrame", toast.x, toast.y, rect.left+2, rect.bottom+toast.y)
        end
    end
    if rect.isSpanned and not cornersOnly then
        Center("ERB_CastBar", "ERB_CastBarFrame", 0, -54, mx, my-54)
        Center("EABR_Reminders", "EABR_Anchor", 0, 200, mx, my+200)
        Center("EUI_FlightTimer", nil, 0, 250, mx, my+250)
        Center("boss", "EllesmereUIUnitFrames_Boss1", 661, 251, mx+661, my+251, true)
        for key, x in pairs({RF_RaidFrames = 200, RF_PartyFrames = 400}) do
            local b = FrameBounds(ElementFrame(eui, key), scale)
            if b then Move(key, key == "RF_RaidFrames" and "EllesmereUIRaidFrameContainer" or nil,
                x, cy-b.height/2, rect.left+x, my-b.height/2) end
        end
    end
    if rect.isSpanned then
        -- Wizard alternatives can retain Forever Classic's original toast
        -- corner even after replacing the screen-edge links on the bars.
        Move("ECHAT_BNToast", "BNToastFrame", 10, 344, rect.left+10, rect.bottom+344)
    end
    -- A new wizard pass can rewrite only the minimap and tracker. Verify
    -- those two corners separately from a retained timer and tooltip so
    -- chat keeps its sidebar inset from the original window.
    local timer = profile and profile.shardTransferPos
    local fixed = slot and PublicNumber(slot.centerX) and PublicNumber(slot.centerY)
    local sameWindow = fixed and hw and math.abs(slot.centerX + 160 - hw) < 1
        and math.abs(slot.centerY + hh - 260.5) < 1
    local paired = PairedCorners(slot, timer)
    if sameWindow then hw, hh = slot.centerX + 160, 260.5 - slot.centerY end
    local tracker = hw and ReadMover(eui, "EQT_Tracker", "EUI_CustomQuestTracker", scale, rect, true)
    local stockTracker = tracker and math.abs(tracker.left - (2*hw-341.67)) < 1.5
        and math.abs(tracker.bottom + tracker.height - (2*hh-344.17)) < 1.5
    if sameWindow or stockTracker then
        -- Chat may instead have been saved with the new map on the span.
        if not sameWindow then
            Center("ECHAT_MainChat", "ChatFrame1", 275-hw, 221.5-hh, rect.left+275, rect.bottom+221.5)
        end
        Center("EBS_Minimap", "Minimap", hw-118.33, hh-124, rect.right-118.33, rect.top-124)
        if tracker then Move("EQT_Tracker", "EUI_CustomQuestTracker", 2*hw-341.67, 2*hh-344.17-tracker.height,
            rect.right-341.67, rect.top-344.17-tracker.height) end
    end
    if sameWindow or paired then
        hw, hh = slot.centerX + 160, 260.5 - slot.centerY
        Center("ECHAT_MainChat", "ChatFrame1", 275-hw, 221.5-hh, rect.left+275, rect.bottom+221.5)
        Center("EBS_ShardTransfer", "EllesmereUI_ShardTransferAnchor", 164-hw, 439-hh,
            rect.left+164, rect.bottom+439)
        local meter = eui._unlockRegisteredElements.EDM_Win1
        if meter and meter.loadPosition and not meter.loadPosition("EDM_Win1") then
            -- The unsaved default is initially absolute. Its source can be
            -- either the launch width or the width before a live resize.
            local m = ReadMover(eui, "EDM_Win1", "EllesmereUIDMFrame1", scale, rect, true)
            if m and m.original[1] == "TOPLEFT" and m.original[3] == "BOTTOMLEFT"
                and math.abs(m.bottom - 20) < 1 then
                local x, y = rect.right - m.width - 20, rect.bottom + 20
                -- Leave the scrollable list at its provider-computed height.
                -- When it fills the right column, float the unsaved meter
                -- beside it, above row 3 and clear of the swing timer.
                if stockTracker and not cornersOnly and _G.BagsBar and _G.BagsBar:IsVisible()
                    and tracker.frame:IsVisible() and m.frame:IsVisible()
                    and math.abs(m.width-375) < 1 and math.abs(m.height-150) < 1
                    and rect.top-344.17-tracker.height < y+m.height
                    and rect.right-341.67-frameClearance-m.width > mx+222 then
                    x, y = rect.right-341.67-frameClearance-m.width, rect.bottom+126
                end
                PlanOffset(plan, m, x - m.left, y - m.bottom)
                if plan[m.frame] then plan[m.frame].independent = true end
            end
        end
        if EllesmereUIDB.customTooltips ~= false and not EllesmereUIDB.tooltipAnchorCursor then
            Center("EUI_TooltipAnchor", "EllesmereUI_TooltipFixedAnchor", hw-160, 260.5-hh,
                rect.right-160, rect.bottom+260.5)
        end
    end
    return plan
end

-- EUI 10.2 saves the other four wizard arrangements as separate
-- UIParent offsets. Identify the wizard bar shape before translating
-- independent roots together. Do not turn a hand-built bar layout into
-- a preset, or replace the vendor's links and saved positions.
local function WizardBars(profile)
    local ab = profile and profile.addons and profile.addons[actionBars]
    local bars, positions = ab and ab.bars, ab and ab.barPositions
    local main = positions and positions.MainBar
    if not (bars and main and main.point == "CENTER" and main.relPoint == "CENTER"
        and main.x == 0 and PublicNumber(main.y) and main.y < 0 and ab.foreverHideEndCaps) then return end
    local count = 0
    for index = 1, 5 do
        local k = index == 1 and "MainBar" or "Bar" .. index
        local bar, pos = bars[k], positions[k]
        if not bar then return end
        if bar.barVisibility == "always" and index == count + 1 and bar.orientation == "horizontal"
            and bar.overrideNumIcons == 12 and bar.overrideNumRows == (index > 3 and 4 or 1)
            and pos and pos.point == "CENTER" and pos.relPoint == "CENTER"
            and PublicNumber(pos.x) and PublicNumber(pos.y) and (index > 3 or pos.x == 0) then
            count = index
        elseif bar.barVisibility ~= "never" then return end
    end
    if count == 1 or count == 2 or count == 3 or count == 5 then return count end
end

-- Outside the wizard EUI 10.2 discards _LayoutSets at ADDON_LOADED.
-- A layout finished on a wide span still stores every point relative to
-- its centre, including the two corners. Match the wizard's unmodified
-- meter and boss column at the same original width before reflowing. This
-- also recovers the layout on a subsequent single-screen login.
local function WizardWidth(profile, rect, count)
    local w, h = rect.width, rect.height
    if h < 1199.99 or w < 2100 or h ~= rect.screenHeight then return end
    local addons = profile.addons
    local uf = addons[units] and addons[units].positions
    local raid = addons[raidFrames]
    local dm = addons.EllesmereUIDamageMeters and addons.EllesmereUIDamageMeters.dm
    local meter = dm and dm.windows and dm.windows[1] and dm.windows[1].position
    local function Center(p)
        return type(p) == "table" and (p.point or "CENTER") == "CENTER" and (p.relPoint or "CENTER") == "CENTER"
            and PublicNumber(p.x) and PublicNumber(p.y)
    end
    if not Center(meter) or not uf or not Center(uf.boss) then return end
    local hw, hh = w/2, h/2
    local function Round(x) return math.floor(x + .5) end
    local function Same(x, v) return math.abs(x - Round(v)) < .6 end
    -- LayoutSets.Boss uses the first unit's centre, 24 left of the
    -- tracker. The live reset uses the retained Forever Classic tracker
    -- in place of the preview's 370,275 default.
    local retained = Same(uf.boss.y, hh-344.17-32.5)
    local inset, topY = retained and 365.67 or 394, retained and 344.17 or 275
    local styled = Same(uf.boss.y, hh - topY - 20)
    local bw, bh = styled and 160 or 191, styled and 40 or 65
    local mw = styled and ({300,300,330,nil,360})[count] or 375
    local mh = styled and (count == 5 and 160 or count == 2 and 130) or 150
    local flush = not styled and raid and raid.cellSpacing == 0 and raid.groupSpacing == 0
    -- Healer Hub can use its TOPLEFT fallback. A wizard update can
    -- also leave the previous meter untouched. In that case require the
    -- opposite raid corner to corroborate the boss column instead.
    local hub = count == 1 and retained and meter.x < 0 and Same(meter.y, hh-20-mh/2)
    local corner = hub or Same(meter.y, -hh+12+mh/2)
    local source = hub and 20+mw/2-meter.x or meter.x+mw/2+12
    if retained and flush and count ~= 1 and Center(raid.unlockPos)
        and Same(raid.unlockPos.y, hh-20-(count == 2 and 120 or 150))
        and (not corner or math.abs(uf.boss.x - (source-inset-bw/2)) > 1.1) then
        source = 20+(count == 2 and 312.5 or 250)-raid.unlockPos.x
        corner = false
    elseif not corner then return end
    if source <= hw + 2 or source < h * 1.25
        or not Same(uf.boss.y, hh - topY - bh/2)
        or math.abs(uf.boss.x - (source - inset - bw/2)) > 1.1 then return end
    local slots = {}
    local function Slot(key, p, x, y, tx, ty)
        if Center(p) and math.abs(p.x - x) <= 1.1 and Same(p.y, y) then
            slots[key] = {x=Round(tx), y=Round(ty or y), source=p}
        end
    end
    if corner then Slot("EDM_Win1", meter, meter.x, meter.y, hub and -hw+20+mw/2 or hw-mw/2-12) end
    if count ~= 1 and raid then
        -- Four columns in Classic Center and Wide Angle. Low Profile
        -- turns the raid block on its side. Healer Hub stays centred.
        local rw = styled and ({nil,496,437,nil,461})[count] or (count == 2 and 621 or 497)
        local rh = styled and ({nil,173,256,nil,266})[count] or (count == 2 and 237 or 296)
        if flush then
            rw, rh = count == 2 and 625 or 500, count == 2 and 240 or 300
        end
        local top = styled and count ~= 2 and 112 or 20
        Slot("RF_RaidFrames", raid.unlockPos, -source+20+rw/2, hh-top-rh/2, -hw+20+rw/2)
    end
    local bx, by = hw-inset-bw/2, hh-topY-bh/2
    if hub and flush and Center(uf.target) and Same(uf.target.x,421) and Same(uf.target.y,-211)
        and uf.target.x+95.5 > bx-bw/2 and uf.target.y+81.5 > by-bh/2-334 then
        -- Hub's small unit normally sits above the target. Below the
        -- boss column the wizard places it beside the target instead.
        local x,y = uf.target.x,uf.target.y
        Slot("targettarget",uf.targettarget,x+49,y+59,x+148,y+10)
        Slot("focus",uf.focus,x+203,y,x+302)
    elseif count == 5 then
        -- WideFor caps the spread at 40% of height. The destination
        -- uses the narrower 22% width if applicable. Keep each hand
        -- edited point out of this conversion, even within a group.
        local old = math.floor(.4*h)
        local d = math.min(old, math.floor(.22*w))
        local y = Round(.35*h)-hh
        local pw, ph = styled and 233 or 194, styled and 52 or 68
        local tw, th = styled and 233 or 191, styled and 52 or 65
        local fw, fh = styled and 200 or 191, styled and 40 or 65
        local smallW, smallH = styled and 101 or 93, styled and 25 or 45
        local miniTop = y + th + 6 + smallH
        -- A collision with target-of-target moves the boss stack to
        -- the right edge. The focus can then fit above the small unit.
        if d+tw > bx-bw/2 and d+tw-smallW < bx+bw/2 and miniTop > hh-topY-334-bh then
            bx, by = hw-10-bw/2, 167
        end
        local fx, fy = d+tw+30+fw/2, y+th-fh/2
        local meetsTracker = retained and fx+fw/2 > hw-341.67 and fx-fw/2 < hw-64.67
        if meetsTracker or (fx+fw/2 > bx-bw/2 and fx-fw/2 < bx+bw/2 and y+th > by-bh/2-334) then
            fx, fy = d+tw-fw/2, miniTop+24+fh/2
        end
        Slot("player", uf.player, -old-pw/2, y+ph/2, -d-pw/2)
        Slot("target", uf.target, old+tw/2, y+th/2, d+tw/2)
        Slot("targettarget", uf.targettarget, old+tw-smallW/2, miniTop-smallH/2, d+tw-smallW/2)
        Slot("focus", uf.focus, old+tw+30+fw/2, y+th-fh/2, fx, fy)
        local pet = pw - (styled and 101 or 128)/2
        Slot("pet", uf.pet, -old-pet, y-8-(styled and 31 or 53)/2, -d-pet)
        local gap = pw+16+(styled and 116 or 125)/2
        Slot("RF_PartyFrames", raid and raid.partyUnlockPos, -old-gap, y+(styled and 266 or flush and 300 or 296)/2, -d-gap)
    end
    Slot("boss", uf.boss, source-inset-bw/2, hh-topY-bh/2, bx, by)
    return slots
end

local function WizardPlan(eui, rect, scale, count, classic)
    local slots = not classic and WizardWidth(eui.GetActiveProfileData(), rect, count)
    -- The four alternatives keep chat, map, tooltip and tracker from
    -- the previous profile. Recognize Forever Classic's corner positions
    -- even when the new main bar no longer uses its screen-edge links.
    local plan = classic or ClassicPlan(eui, rect, scale, true)
    if not rect.isSpanned and not slots then return plan end
    local dx = (rect.left + rect.right - rect.screenWidth) / 2
    local dy = (rect.bottom + rect.top - rect.screenHeight) / 2
    local function Move(key, name, unit, corner)
        local slot = slots and slots[key]
        if not rect.isSpanned and not slot then return end
        local b = ReadMover(eui, key, name, scale, rect, true, unit)
        if not b or plan[b.frame] then return end
        if classic and Fits(b, rect, 1) then return end
        local x, y = b.left + dx, b.bottom + dy
        if slot or b.original[3] ~= "CENTER" or corner then
            local entry = eui._unlockRegisteredElements[key]
            local pos = unit and slot and slot.source or (entry.loadPosition and entry.loadPosition(key))
            -- Raid and meter roots may translate their saved centres into
            -- absolute top-left coordinates on the first layout pass.
            if type(pos) ~= "table" or (pos.point or "CENTER") ~= "CENTER" or (pos.relPoint or "CENTER") ~= "CENTER"
                or not PublicNumber(pos.x) or not PublicNumber(pos.y) then return end
            if slot and math.abs(pos.x-slot.source.x) < 1 and math.abs(pos.y-slot.source.y) < 1 then
                if b.original[3] == "CENTER"
                    and (math.abs(b.left+b.width/2-rect.screenWidth/2-pos.x) > 1.1
                        or math.abs(b.bottom+b.height/2-rect.screenHeight/2-pos.y) > 1.1) then return end
                x = rect.left + rect.width/2 + slot.x - b.width/2
                y = rect.bottom + rect.height/2 + slot.y - b.height/2
            elseif b.original[3] ~= "CENTER" then
                x = rect.left + rect.width/2 + pos.x - b.width/2
                y = rect.bottom + rect.height/2 + pos.y - b.height/2
            end
            -- LayoutSets.Meter uses a twelve-unit inset, lifting for
            -- obstructions. Preserve a raised floor and a dragged meter.
            if corner == "meter" and pos.x > 0 and pos.y < 0 then
                x = math.min(x, rect.right - b.width - 12)
                y = math.max(y, rect.bottom + 12)
            elseif corner == "meter" and math.abs(pos.x + (rect.screenWidth-b.width)/2 - 20) < 1
                and math.abs(pos.y - (rect.screenHeight-b.height)/2 + 20) < 1 then
                -- Healer Hub leaves a top-left meter when returning to Classic.
                x, y = rect.left + 20, rect.top - b.height - 20
            end
        end
        if b.width > rect.width or b.height > rect.height then return end
        x = math.max(rect.left, math.min(x, rect.right - b.width))
        y = math.max(rect.bottom, math.min(y, rect.top - b.height))
        PlanOffset(plan, b, x - b.left, y - b.bottom)
        if plan[b.frame] then
            plan[b.frame].independent = true
            if slot and (key == "RF_RaidFrames" or key == "EDM_Win1") then
                plan[b.frame].wizardWidth = rect.screenWidth
            end
        end
    end
    if classic then
        -- Returning from another wizard layout keeps its independent roots.
        -- Never overwrite the screen-edge links or a root already on Mainhand.
        Move("RF_RaidFrames", "EllesmereUIRaidFrameContainer")
        Move("RF_PartyFrames")
        Move("ERB_CastBar", "ERB_CastBarFrame")
        Move("EDM_Win1", "EllesmereUIDMFrame1", false, "meter")
        Move("EBS_ShardTransfer", "EllesmereUI_ShardTransferAnchor")
        return plan
    end
    for i=1,count do
        local key = i == 1 and "MainBar" or "Bar" .. i
        Move(key, "EABBar_" .. key)
    end
    Move("StanceBar", "EABBar_StanceBar")
    Move("PetBar", "EABBar_PetBar")
    for _, root in ipairs(hudRoots) do Move(root.key, root.name, root.unit) end
    for _, bar in ipairs({"cooldowns", "utility", "buffs"}) do
        Move("CDM_" .. bar, "ECME_CDMBar_" .. bar)
    end
    Move("EDM_Win1", "EllesmereUIDMFrame1", false, "meter")
    Move("EBS_Minimap", "Minimap")
    Move("EQT_Tracker", "EUI_CustomQuestTracker")
    Move("ECHAT_MainChat", "ChatFrame1")
    Move("EBS_ShardTransfer", "EllesmereUI_ShardTransferAnchor")
    if EllesmereUIDB and EllesmereUIDB.customTooltips ~= false and not EllesmereUIDB.tooltipAnchorCursor then
        Move("EUI_TooltipAnchor", "EllesmereUI_TooltipFixedAnchor")
    end
    return plan
end

local function PlanRecovery(eui, rect, uiScale)
    local profile = eui.GetActiveProfileData and eui.GetActiveProfileData()
    if HasOverrides(profile) then return end
    local count = WizardBars(profile)
    if count then return WizardPlan(eui, rect, uiScale, count) end
    local plan, obstacles, mixed = PlanBars(eui, rect, uiScale)
    if not plan then
        plan, obstacles = {}, {}
        for _, key in ipairs({"MainBar", "Bar2", "Bar3", "Bar4", "Bar5", "StanceBar", "PetBar",
            "EUI_TooltipAnchor", "EBS_Minimap", "EQT_Tracker", "ECHAT_MainChat", "EBS_ShardTransfer",
            "CDM_cooldowns", "CDM_utility", "CDM_buffs", "EDM_Win1"}) do
            local b = FrameBounds(ElementFrame(eui, key), uiScale)
            if b then obstacles[#obstacles + 1] = b end
        end
        for _, name in ipairs({"BagsBar", "MicroMenuContainer"}) do
            local b = FrameBounds(_G[name], uiScale)
            if b then obstacles[#obstacles + 1] = b end
        end
    end
    local misplaced = {}
    for _, root in ipairs(hudRoots) do
        local key = root.key
        local row = not (mixed and mixed[key]) and ReadMover(eui, key, root.name, uiScale, rect, true, root.unit)
        if row then
            local entry = eui._unlockRegisteredElements[key]
            -- Empty reminders use a tiny center anchor. EUI outlines its
            -- fallback size. The resource cast bar also includes a label.
            if key == "EABR_Reminders" and row.width < 10 and type(entry.getSize) == "function" then
                local w, h = entry.getSize(key)
                if PublicNumber(w) and PublicNumber(h) and w > 0 and h > 0 then
                    row.left, row.bottom = row.left + (row.width - w)/2, row.bottom + (row.height - h)/2
                    row.width, row.height = w, h
                end
            end
            local extra = type(entry.getBottomExtra) == "function" and entry.getBottomExtra(key)
            if root.unit then ReserveCastStrip(eui, row) end
            if PublicNumber(extra) and extra > 0 then
                row.bottom, row.height = row.bottom - extra * row.ratio, row.height + extra * row.ratio
            end
            if Fits(row, rect, 1) then
                obstacles[#obstacles + 1] = row
            else
                misplaced[#misplaced + 1] = row
            end
        end
    end
    for _, row in ipairs(misplaced) do
        local x, y = row.left, row.bottom
        -- Keep screen-centred reminder and flight timer offsets.
        if rect.isSpanned and row.original[3] == "CENTER" then
            x = x + (rect.left + rect.right - rect.screenWidth) / 2
            y = y + (rect.bottom + rect.top - rect.screenHeight) / 2
        end
        FitClear(plan, row, rect, obstacles, x, y)
        if plan[row.frame] then
            plan[row.frame].independent = true
            plan[row.frame].screenHeight = row.sourceHeight
        end
    end
    return plan
end

-- Movers in 10.2 can be detached (UIParent coordinates). Sync recomputes
-- both the outline and its drag origin without creating a pending edit.
-- Yield during the open animation, dragging, and override editing.
local editing
local function UnlockMovers()
    local overlay = _G.EllesmereUnlockMode
    if editing or not overlay or not overlay.GetChildren or not overlay:IsVisible() then return end
    local movers = {}
    for _, child in ipairs({overlay:GetChildren()}) do
        if not (child.IsForbidden and child:IsForbidden()) and type(child._barKey) == "string" then
            if child._dragging or child._selected then
                -- Keep the rest of the projection frozen from the first
                -- interaction through Save/Discard, including keyboard nudges.
                editing = true
                return
            end
            if type(child.Sync) == "function" and child:IsVisible() then movers[child._barKey] = child end
        end
    end
    if next(movers) then return movers end
end

-- EUI_CDM_Blizzard.ParkSecondaryBuffViewer leaves the native viewer at
-- alpha zero. In Forever's editor its Selection ignores that parent alpha
-- and remains clickable at the clamped top-left corner. Use EUI's helper
-- for the box only, with the same reversible state as its quest tracker.
local parkedSelection
local function RefreshBuffSelection(eui, enabled)
    local manager, viewer = _G.EditModeManagerFrame, _G.BuffBarCooldownViewer
    local candidate
    if enabled and manager and (manager.editModeActive or (manager.IsShown and manager:IsShown()))
        and type(eui.SetEditModeChildInert) == "function"
        and (ReviewedModule(cooldowns) or Reviewed("buffSelection", cooldowns))
        and viewer and viewer.Selection and viewer.GetAlpha and Scale(viewer) then
        local p, alpha = CurrentPoint(viewer), viewer:GetAlpha()
        if p and p[1] == "TOPLEFT" and p[3] == "TOPLEFT" and math.abs(p[4]+10000) < 1
            and math.abs(p[5]-10000) < 1 and PublicNumber(alpha) and alpha == 0 then
            candidate = viewer.Selection
        end
    end
    local function Matches(box, inert)
        if not box or not Scale(box) or not box.GetAlpha then return false end
        local a = box:GetAlpha()
        if not PublicNumber(a) or a ~= (inert and 0 or 1) then return false end
        if not box.SetMouseClickEnabled then return true end
        local click, motion = box:IsMouseClickEnabled(), box:IsMouseMotionEnabled()
        if issecretvalue and (issecretvalue(click) or issecretvalue(motion)) then return false end
        return click == (not inert) and motion == (not inert)
    end
    if parkedSelection and parkedSelection.box ~= candidate then
        if Matches(parkedSelection.box, true) then
            parkedSelection.setInert(parkedSelection.box, false)
        end
        parkedSelection = nil
    end
    if candidate and Matches(candidate, false) and candidate:GetParent() == viewer and candidate:IsVisible() then
        eui.SetEditModeChildInert(candidate, true)
        parkedSelection = {box = candidate, setInert = eui.SetEditModeChildInert}
    end
end

-- 10.2 announces Unlock after SnapshotPositions, while the overlay is
-- still hidden. Chat reapplies its saved point in that notification.
-- The overlay's first OnUpdate creates and syncs the movers. Yield from
-- Show onward, including combat suspension (session active, flag off).
local function UnlockOwnsChat(eui)
    local session = eui.IsUnlockModeActive and eui:IsUnlockModeActive()
    if not session and not eui._unlockActive then return false end
    local overlay = _G.EllesmereUnlockMode
    return not (session and eui._unlockActive and not editing and not eui._specialUnlockGroup
        and overlay and overlay.IsShown and not (overlay.IsForbidden and overlay:IsForbidden())
        and overlay:IsShown() == false and ReviewedModule("EllesmereUI"))
end

local ns = API.GetBridgeNamespace("EllesmereUI")
function ns.NativeChat()
    return API.IsNativeGamepadInterface() and Reviewed("chat",chat)
end

local function ReviewedSides()
    return Reviewed("bars",actionBars)
end

function ns.NativeSides()
    return API.IsNativeGamepadInterface() and ReviewedSides()
end

local function WizardChatPoint(eui)
    local profile = eui.GetActiveProfileData and eui.GetActiveProfileData()
    local slot = profile and profile.tooltipFixedPos
    local module = eui._ModuleNS and eui._ModuleNS[chat]
    local panel = module and module.ECHAT
    if not profile or not panel or not panel.DB or not panel.PositionChatPanel
        or not PairedCorners(slot, profile.shardTransferPos) or HasOverrides(profile)
        or not Unlinked(eui, "ECHAT_MainChat") or module._chatSizingActive or module._chatCanonPending
        or module._chatUnlockReset then return end
    local cfg = panel.DB()
    local saved = cfg and cfg.chatPosition
    -- Match SetupWizard_Layout.CenterPos rounding, including half units.
    if saved and cfg.chatScreenPoint == nil and not cfg.chatSize and saved.point == "CENTER" and saved.relPoint == "CENTER"
        and PublicNumber(saved.x) and PublicNumber(saved.y)
        and saved.x == math.floor(275 - (slot.centerX + 160) + .5)
        and saved.y == math.floor(221.5 - (260.5 - slot.centerY) + .5) then return saved end
end

-- Switching back to keyboard with aim padding still active keeps the
-- larger span scale. Check the complete Classic chat panel, including
-- the provider's input strip, against the linked stance buttons.
local function ClearClassicStance(eui, rect, scale, plan, pendingScale)
    local cf, stance = _G.ChatFrame1, _G.EABBar_StanceBar
    local fit = cf and plan[cf]
    local link = EllesmereUIDB.unlockAnchors.StanceBar
    if not fit or fit.key ~= "ECHAT_MainChat" or not Reviewed("chat",chat)
        or not stance or stance ~= ElementFrame(eui, "StanceBar") or not Scale(stance)
        or not stance:IsVisible() or ElementHidden(eui, "StanceBar")
        or type(link) ~= "table" or link.target ~= "Bar2" or link.mode ~= "POINT" or link.edge
        or link.sourcePoint ~= "BOTTOMLEFT" or link.targetPoint ~= "TOPLEFT"
        or not PublicNumber(link.offsetX) or math.abs(link.offsetX-8) > .51
        or not PublicNumber(link.offsetY) or math.abs(link.offsetY-3) > .51 then return end
    local saved = WizardChatPoint(eui)
    if not saved or cf:IsProtected() or fit.original[1] ~= "CENTER" or fit.original[3] ~= "CENTER"
        or math.abs(fit.original[4]-saved.x) >= 1 or math.abs(fit.original[5]-saved.y) >= 1 then return end
    local panel = eui._chatCFD and eui._chatCFD(cf)
    local bg = panel and FrameBounds(panel.bg, scale)
    local bar = FrameBounds(stance, scale)
    local box = FrameBounds(cf, scale)
    if not bg or not bar or not box or Scale(cf) ~= scale or fit.applied[1] ~= "CENTER"
        or fit.applied[3] ~= "CENTER" or math.abs(box.width-430) > 1 or math.abs(box.height-170) > 1
        or math.abs(bg.width-470) > 1 then return end
    local il, ib, barBottom = bg.left-box.left, bg.bottom-box.bottom, bar.bottom
    if pendingScale then
        -- PositionChatPanel queues the numeric backdrop one update behind
        -- ChatFrame1. Prefer its verified insets to that previous rectangle.
        local ins = panel._bgIns
        if type(ins) == "table" and PublicNumber(ins.l) and PublicNumber(ins.b)
            and math.abs(ins.l+20)<1 and math.abs(ins.b+48)<1 then il,ib = ins.l,ins.b end
        -- The bottom chain can still have its original CENTER offsets.
        -- Subtract only a displacement explained by the scale change.
        local main = _G.EABBar_MainBar
        local base = main and main == ElementFrame(eui,"MainBar") and FrameBounds(main,scale)
        local delta = rect.screenHeight/2 * (1 - 1/pendingScale)
        if base and math.abs(base.bottom - delta - EllesmereUIDB.unlockAnchors.MainBar.offsetY)<1 then
            barBottom = barBottom - delta
        end
    end
    if math.abs(ib+48) > 1 then return end
    local x = rect.screenWidth/2 + fit.applied[4] - box.width/2 + il
    local y = rect.screenHeight/2 + fit.applied[5] - box.height/2 + ib
    local dy = barBottom + bar.height + 6 - y
    -- The stance chain follows SCREEN_BOTTOM's midpoint. During login
    -- predict that midpoint at the queued scale relative to Mainhand left.
    local barLeft = bar.left
    if pendingScale then barLeft = barLeft + rect.width/2 * (1/pendingScale - 1) end
    if x+bg.width <= barLeft or x >= barLeft+bar.width or dy <= 0 or dy > 100
        or y+dy+bg.height+40 > rect.top then return end
    fit.applied[5] = fit.applied[5] + dy
    local toast = _G.BNToastFrame and plan[_G.BNToastFrame]
    if toast and toast.key == "ECHAT_BNToast" and toast.original[1] == "BOTTOMLEFT"
        and math.abs(toast.original[4]-10)<1 and math.abs(toast.original[5]-344)<1 then
        toast.applied[5] = toast.applied[5] + dy
    end
end

-- Only borrow geometry from an actual stock preset. Never infer it
-- from an Edit Mode layout name or change an imported layout.
local function StockPreset()
    local manager = _G.EditModeManagerFrame
    if not manager or not manager.IsActiveLayoutPreset or not manager:IsActiveLayoutPreset()
        or manager.editModeActive or not manager.GetActiveLayoutInfo then return end
    local layout = manager:GetActiveLayoutInfo()
    return layout and (API.IsNativeGamepadInterface()
        or (Enum.EditModePresetLayouts and layout.layoutIndex == Enum.EditModePresetLayouts.Modern))
end

local function ModernColumns(eui, rect, scale)
    if ModuleVersion(actionBars) ~= "10.2.7" or not ReviewedHUD() or API.IsNativeGamepadInterface()
        or not StockPreset() or not ForeverClassic(eui,rect) then return end
    -- The hidden Blizzard columns retain Modern's unmodified RIGHT anchors
    -- when EAB replaces them. Match the actual pair before using the grid.
    local a, b = CurrentPoint(_G.MultiBarRight), CurrentPoint(_G.MultiBarLeft)
    if not a or not b or a[1] ~= "RIGHT" or a[3] ~= "RIGHT" or b[1] ~= "RIGHT" or b[3] ~= "RIGHT"
        or math.abs(a[4]+5) > .01 or math.abs(b[4]+55) > .01 or math.abs(a[5]+77) > .01
        or math.abs(b[5]-a[5]) > .01 or Scale(MultiBarRight) ~= scale or Scale(MultiBarLeft) ~= scale then return end
    return {edge=-a[4], step=a[4]-b[4], y=a[5]}
end

-- The visible Classic columns follow the whole window on both standard
-- and padded spans. EllesmereUI owns visibility and the bottom links.
local function AlignedSidePlan(eui, rect, scale, plan, grid)
    local m = API.GetViewportMetrics and API.GetViewportMetrics()
    if not m or eui._applyingSavedPositions or not (rect.isSpanned or grid) then return end
    -- The viewport uses height to scale physical pixels. UIParent rounds
    -- its width independently, so the right edge can differ by a subpixel.
    local halves = ModuleVersion(actionBars) == "10.2.7" and not m.controllerAimActive and not m.paddedDualDisplay
        and math.abs(rect.width * 2 - rect.screenWidth) < 1
        and (math.abs(rect.left) < .01 or math.abs(rect.right-rect.screenWidth) < .01)
    if not halves and not (m.controllerAimActive and m.paddedDualDisplay) and (rect.isSpanned or not grid) then return end
    if rect.isSpanned and not API.IsNativeGamepadInterface() then ClearClassicStance(eui, rect, scale, plan) end
    if type(eui.IsScreenEdgeKey) ~= "function" or type(eui.PropagateAnchorChain) ~= "function"
        or not (EllesmereUIDB and type(EllesmereUIDB.unlockAnchors) == "table")
        or not ClassicRight(eui, rect, halves or grid) then return end
    local links = EllesmereUIDB.unlockAnchors
    if links.Bar4.mode or links.Bar4.fallback then return end
    for _, link in pairs(links) do
        if type(link) == "table" then
            local f = type(link.fallback) == "table" and link.fallback.target
            if f == "SCREEN_RIGHT" or f == "Bar4" or link.target == "Bar4" then return end
        end
    end
    local profile = eui.GetActiveProfileData and eui.GetActiveProfileData()
    local module = eui.Lite and eui.Lite.GetAddon and eui.Lite.GetAddon(actionBars, true)
    local ab = module and module.db and module.db.profile
    if not profile or HasOverrides(profile) or not ab or not ab.bars then return end
    local function Column(key)
        local entry, cfg = eui._unlockRegisteredElements[key], ab.bars[key]
        if not entry or entry.key ~= key or entry.folder ~= actionBars or not cfg
            or cfg.orientation ~= "vertical" or cfg.growDirection ~= "center"
            or cfg.overrideNumRows ~= 1 or cfg.overrideNumIcons ~= 12 or ElementHidden(eui, key) then return end
        local frame = ElementFrame(eui, key)
        if frame and frame == _G["EABBar_" .. key] and Scale(frame) == scale and frame:IsVisible()
            and frame:GetParent() == UIParent and not frame:IsUserPlaced() then
            return FrameBounds(frame, scale)
        end
    end
    local bar = Column("Bar4")
    if not bar or bar.height + 48 > rect.height then return end
    local old = projectedEdges.SCREEN_RIGHT
    local x = bar.left + bar.width
    -- At loading dismissal the parent can still be at the provider's
    -- scale, with the previous CENTER offset already on the final grid.
    local pending = grid and grid.pendingScale
    local previous = pending and math.abs((x-rect.screenWidth/2)*pending-rect.screenWidth/2)<1
    if not previous and math.abs(x - rect.screenWidth) > 1
        and not (old and math.abs(x - rect.screenWidth - old.a[4]) < 1) then return end
    local right = rect.right
    local slot, saved = profile.tooltipFixedPos, ab.barPositions
    local function Capture(p, inset)
        return p and p.point == "CENTER" and p.relPoint == "CENTER"
            and PublicNumber(p.x) and PublicNumber(p.y) and math.abs(p.y+inset) < .51
            and math.abs(p.x+inset-slot.centerX-160) < .51
    end
    local stock = PairedCorners(slot, profile.shardTransferPos) and saved and Capture(saved.Bar4,22.5)
    if grid and stock and math.abs(bar.width-45)<.1 then
        -- Project the provider's own edge, preserving its link and every
        -- button. The tracker reserves the columns, never the reverse.
        local dy = grid.y * (pending or 1) - links.Bar4.offsetY
        local area = {right=right-grid.edge, top=rect.top+dy, bottom=rect.bottom+dy,
            screenWidth=rect.screenWidth, screenHeight=rect.screenHeight}
        grid.columns = 1
        local inner = Column("Bar5")
        if not inner or not Capture(saved.Bar5,77) or not Unlinked(eui,"Bar5")
            or math.abs(inner.width-bar.width)>.1 or math.abs(inner.height-bar.height)>1 then return area end
        local row = ReadMover(eui,"Bar5","EABBar_Bar5",scale,rect)
        local p = row and row.original
        if p and p[1]=="CENTER" and p[3]=="CENTER" and math.abs(p[4]-saved.Bar5.x)<.51
            and math.abs(p[5]-saved.Bar5.y)<.51 then
            grid.columns = 2
            PlanOffset(plan,row,area.right-grid.step-row.width-row.left,
                rect.bottom+rect.height/2+grid.y*(pending or 1)-row.height/2-row.bottom)
            if plan[row.frame] then plan[row.frame].independent = true end
        end
        return area
    end
    if not rect.isSpanned then return end
    -- A generated controller layout or a return to keyboard mode can
    -- place the tracker inside Mainhand while the padding remains active.
    for _, name in ipairs({"ObjectiveTrackerFrame", "EUI_CustomQuestTracker", "MinimapCluster"}) do
        local frame = _G[name]
        local pending = plan[frame]
        local b = frame and Scale(frame) and frame:IsVisible()
            and ((pending and pending.trackerBounds) or FrameBounds(frame, scale))
        if b and b.left < rect.right and b.left > rect.right - rect.width / 4
            and b.left+b.width > right-2*bar.width-10 and b.bottom < bar.bottom+bar.height
            and b.bottom+b.height > bar.bottom-56 then right = math.min(right, b.left-6) end
    end
    local area = {right=right, top=rect.top, bottom=rect.bottom,
        screenWidth=rect.screenWidth, screenHeight=rect.screenHeight}
    -- Bar 5 has no wizard link. Match BOTH pre-span captures relative
    -- to the setup width, then verify the live pixel-snapped replay.
    if not stock
        or not Unlinked(eui, "Bar5") or not Column("Bar5") then return area end
    if not Capture(saved.Bar5, 77) then return area end
    local row = ReadMover(eui, "Bar5", "EABBar_Bar5", scale, rect)
    local p = row and row.original
    if p and p[1] == "CENTER" and p[3] == "CENTER" and math.abs(p[4]-saved.Bar5.x) < .51
        and math.abs(p[5]-saved.Bar5.y) < .51 and row.bottom >= rect.bottom
        and row.bottom+row.height <= rect.top and (halves or row.left+row.width > right-bar.width-8)
        and right-bar.width-8-row.width > rect.left+rect.width/2 then
        PlanOffset(plan, row, right-bar.width-8-row.left-row.width, 0)
        if plan[row.frame] then plan[row.frame].independent = true end
    end
    return area
end

-- Only ECHAT owns this chat. Never opt the rest of the Gamepad HUD into
-- keyboard recovery. Verify BOTH the wizard save and its live replay.
local function WizardChatPlan(eui, rect, scale, keyboard)
    local key = "ECHAT_MainChat"
    local saved = rect.isSpanned and WizardChatPoint(eui)
    if not saved then return end
    local row = ReadMover(eui, key, "ChatFrame1", scale, rect)
    if not row or row.frame:IsProtected() or row.ratio ~= 1 then return end
    local p = row.original
    if p[1] ~= "CENTER" or p[3] ~= "CENTER"
        or math.abs(p[4]-saved.x) >= 1 or math.abs(p[5]-saved.y) >= 1 then return end
    if keyboard then
        -- Same rounded source and unrounded destination as ClassicPlan.
        local slot = eui.GetActiveProfileData().tooltipFixedPos
        local plan = {}
        PlanOffset(plan, row, rect.left + slot.centerX + 160 - rect.screenWidth/2,
            rect.bottom + 260.5 - slot.centerY - rect.screenHeight/2)
        return plan
    end
    -- Keep the wizard sidebar inset. Leave the lower half free for
    -- controller actions and the upper edge for the input legend.
    local left, bottom = rect.left+275-row.width/2, rect.bottom+rect.height*2/3-row.height/2
    if left < rect.left+40 or left+row.width+40 > rect.right
        or bottom < rect.bottom+rect.height/2+60 or bottom+row.height+60 > rect.top then return end
    local plan = {}
    PlanOffset(plan, row, left-row.left, bottom-row.bottom)
    local fit = plan[row.frame]
    if fit then fit.nativeChat, fit.independent = true, true end
    return plan
end

-- 10.2's local ApplyChatPosition reapplies the saved centre on its own
-- one-shot Edit Mode update and on Unlock open/close. Both paths finish by
-- laying out the detached panels. Reuse only an existing projection of
-- that exact source, before the panel pass can paint the old position.
local function RestoreChatProjection(frame, row)
    local watch, eui = row.chat, _G.EllesmereUI
    -- The interaction follower also calls this while hovering chat. Stop
    -- before any profile or layout reads on an already placed frame.
    local point = CurrentPoint(frame, watch.point)
    if not point or point[1] ~= "CENTER" or point[3] ~= "CENTER"
        or math.abs(point[4] - row.original[4]) >= 1 or math.abs(point[5] - row.original[5]) >= 1
        or SameOffset(point, row.applied) or eui ~= watch.eui
        or not API.IsEnabled() or API.IsLoggingOut() or API.IsInputReserved()
        or API.IsNativeGamepadInterface() ~= (row.nativeChat == true) or API.IsControllerOwned()
        or not ChatDefaults(eui)
        or (row.nativeChat and not ns.NativeChat())
        or (not ReviewedModule(chat) and (frame:IsProtected() or not frame:IsVisible()
            or not Unlinked(eui, row.key) or (not row.nativeChat and not ReviewedHUD())
            or API.IsHUDEditing() or (IsMouseButtonDown and IsMouseButtonDown("LeftButton"))))
        or UnlockOwnsChat(eui)
        or (eui.SpecOverrides_EditSessionActive and eui.SpecOverrides_EditSessionActive())
        or eui.GetActiveProfileData() ~= watch.profile or HasOverrides(watch.profile)
        or eui.IsUnlockAnchored(row.key) or ElementFrame(eui, row.key) ~= frame or frame:GetParent() ~= UIParent then return end
    local module = eui._ModuleNS and eui._ModuleNS[chat]
    if not module or module.ECHAT ~= watch.panel or module._chatSizingActive
        or module._chatCanonPending or module._chatUnlockReset then return end
    local cfg = watch.panel.DB()
    local saved = cfg and cfg.chatPosition
    if not saved or cfg.chatScreenPoint ~= nil or cfg.chatSize or saved.point ~= "CENTER" or saved.relPoint ~= "CENTER"
        or saved.x ~= watch.x or saved.y ~= watch.y then return end
    if API.IsGeometryTransitionActive() then
        -- Only in the first two updates, while the display cache may
        -- precede the provider's scale change. Rebuild from live bounds.
        if ns.entryChat == eui and row.entry then ns.EntryChat(eui) end
        return
    end
    local rect = API.GetMainhandRect()
    if not rect or not rect.isSpanned or rect.left ~= watch.left or rect.right ~= watch.right
        or rect.top ~= watch.top or rect.bottom ~= watch.bottom or rect.screenWidth ~= watch.sw
        or rect.screenHeight ~= watch.sh or UIParent:GetWidth() ~= watch.sw or UIParent:GetHeight() ~= watch.sh
        or Scale(UIParent) ~= watch.scale or Scale(frame) ~= watch.frameScale then return end
    local bounds = FrameBounds(frame, watch.scale)
    if not bounds or math.abs(bounds.width - watch.width) >= .01 or math.abs(bounds.height - watch.height) >= .01 then return end
    -- A resize can leave the previous pixel grid's centre until EUI's
    -- next apply. Only accept the new point if its own snap explains it.
    if not SameOffset(point, row.original) then
        local snap = eui.PP and eui.PP.SnapCenterForDim
        if not snap or math.abs(point[4] - snap(saved.x, frame:GetWidth(), watch.frameScale)) >= .01
            or math.abs(point[5] - snap(saved.y, frame:GetHeight(), watch.frameScale)) >= .01 then return end
    end
    if API.UpdateBridgePoint("EllesmereUI", "fit." .. row.key, frame, row.applied) then
        watch.panel.PositionChatPanelsNow()
    end
end

local watchedPanel
local function WatchChatProjection(eui, panel, frame, rect)
    if not rect.isSpanned or not hooksecurefunc or not eui.GetActiveProfileData
        or type(panel.PositionChatPanelsNow) ~= "function" or type(panel.DB) ~= "function"
        or not (ReviewedModule(chat) or (Reviewed("chat",chat) and (ns.NativeChat() or ReviewedHUD()))) then return end
    local row, profile, cfg = recovered[frame], eui.GetActiveProfileData(), panel.DB()
    local saved = cfg and cfg.chatPosition
    -- A player-resized chat has its own drift correction. Never compete
    -- with that loop, a custom point, or a pending edit.
    if not row or not profile or not saved or cfg.chatSize or cfg.chatScreenPoint ~= nil or saved.point ~= "CENTER"
        or saved.relPoint ~= "CENTER" or not PublicNumber(saved.x) or not PublicNumber(saved.y)
        or row.original[1] ~= "CENTER" or row.original[3] ~= "CENTER"
        or math.abs(saved.x - row.original[4]) > 1 or math.abs(saved.y - row.original[5]) > 1 then return end
    local scale = Scale(UIParent)
    local bounds = scale and FrameBounds(frame, scale)
    if not bounds then return end
    row.chat = {eui=eui, panel=panel, profile=profile, point={}, x=saved.x, y=saved.y, scale=scale, frameScale=Scale(frame),
        left=rect.left, right=rect.right, top=rect.top, bottom=rect.bottom, sw=rect.screenWidth, sh=rect.screenHeight,
        width=bounds.width, height=bounds.height}
    if watchedPanel then return end
    local busy
    local function Reapply()
        local current = recovered[_G.ChatFrame1]
        if busy or not current or not current.chat or current.chat.panel ~= panel or InCombatLockdown() then return end
        busy = true
        API.CallBridgeFeature("EllesmereUI", "chatReapply", RestoreChatProjection, _G.ChatFrame1, current)
        busy = nil
    end
    hooksecurefunc(panel, "PositionChatPanelsNow", Reapply)
    watchedPanel = panel
    -- The deferred Unlock pass restores the centre without positioning
    -- panels. This is its final notification, after the apply flag clears.
    if Reviewed("chat",chat) and type(eui._EnsureFallbackWatchers) == "function" then
        hooksecurefunc(eui, "_EnsureFallbackWatchers", Reapply)
    end
end

local function SyncChatPanel(eui, key, frame, rect)
    if key ~= "ECHAT_MainChat" then return end
    local module = eui and eui._ModuleNS and eui._ModuleNS[chat]
    local panel = module and module.ECHAT
    if panel and type(panel.PositionChatPanel) == "function" then
        API.CallBridgeFeature("EllesmereUI", "chatPanel", panel.PositionChatPanel, frame)
        if rect then API.CallBridgeFeature("EllesmereUI", "chatWatch", WatchChatProjection, eui, panel, frame, rect) end
    end
end

-- Only the current, physically verified Companion rectangle is usable
-- while normal HUD recovery waits for the scale transition.
local function EntryRect(eui)
    if not GetPhysicalScreenSize or not API.GetViewportMetrics
        or InCombatLockdown() or not API.IsEnabled() or API.IsLoggingOut() or API.IsInputReserved()
        or API.IsControllerOwned() or API.IsHUDEditing() or eui ~= _G.EllesmereUI
        or type(eui._unlockRegisteredElements) ~= "table"
        or eui._unlockActive or (IsMouseButtonDown and IsMouseButtonDown("LeftButton"))
        or (eui.SpecOverrides_EditSessionActive and eui.SpecOverrides_EditSessionActive()) then return end
    local m, scale = API.GetViewportMetrics(), Scale(UIParent)
    local pw, ph = GetPhysicalScreenSize()
    if not scale or not m or not m.isSpanned or not m.companionTopology or m.topologyStatus ~= "READY"
        or m.physicalWidth ~= pw or m.physicalHeight ~= ph or m.screenWidth ~= UIParent:GetWidth()
        or m.screenHeight ~= UIParent:GetHeight() then return end
    local rect = {left=m.gameLeft, right=m.gameRight, top=m.gameTop, bottom=m.gameBottom,
        width=m.gameRight-m.gameLeft, height=m.gameTop-m.gameBottom,
        screenWidth=m.screenWidth, screenHeight=m.screenHeight, isSpanned=true}
    return rect, scale, m
end

-- Only the wizard's 430-wide chat has a known 20/48 backdrop inset.
-- If its right edge crosses Modern's portrait, reserve the portrait
-- and leave the panel's width, tabs and horizontal anchor intact.
local function ClearModernPlayer(eui, rect, plan, ratio)
    local row = plan[_G.ChatFrame1]
    if not row or not WizardChatPoint(eui) or row.key ~= "ECHAT_MainChat"
        or row.applied[1] ~= "CENTER" or row.applied[3] ~= "CENTER" then return end
    local x = rect.screenWidth/2+row.applied[4]-rect.left
    local y = rect.screenHeight/2+row.applied[5]-rect.bottom
    if math.abs(x-275)>1 or x+235+6 <= rect.width/(2*(ratio or 1))-532 then return end
    local dy = 350+8+48+85-y
    if dy <= 0 or dy > 300 or (y+dy+150)*(ratio or 1) > rect.height then return end
    row.applied[5] = row.applied[5]+dy
    local toast = _G.BNToastFrame and plan[_G.BNToastFrame]
    if toast and toast.key == "ECHAT_BNToast" and toast.original[1] == "BOTTOMLEFT"
        and math.abs(toast.original[4]-10)<1 and math.abs(toast.original[5]-344)<1 then
        toast.applied[5] = toast.applied[5]+dy
    end
end

function ns.EntryChat(eui, onUpdate)
    if not Reviewed("chat",chat) then return end
    local rect, scale, m = EntryRect(eui)
    if not rect or not ChatDefaults(eui) or UnlockOwnsChat(eui) then return end
    local keyboard = not API.IsNativeGamepadInterface()
    if keyboard and (not ReviewedHUD() or not ForeverClassic(eui,rect)) then return end
    local plan = WizardChatPlan(eui, rect, scale, keyboard)
    local frame = _G.ChatFrame1
    local row = plan and plan[frame]
    if not row then return end
    local modern = keyboard and ModernColumns(eui,rect,scale) and type(eui._ExtraAnchorOffset)=="function"
        and type(eui.ReapplyUnlockAnchor)=="function"
        and math.abs(EllesmereUIDB.unlockAnchors.player.offsetY-372)<.51
    if (m.controllerAimActive and m.paddedDualDisplay) or modern then
        local target = API.GetTargetHUDScale and API.GetTargetHUDScale(m)
        local ratio = target and target / scale
        -- Keep the message frame's lower left fixed in physical pixels
        -- across the provider-to-HUD scale handoff. Never change UIParent.
        if not ratio or math.abs(ratio - 1) < .0001 or rect.bottom ~= 0
            or (not modern and math.abs(rect.left + rect.right - rect.screenWidth) > .01) then ratio = nil end
        if keyboard then ClearClassicStance(eui,rect,scale,plan,ratio) end
        if modern then ClearModernPlayer(eui,rect,plan,ratio) end
        if ratio then
            local b = FrameBounds(frame,scale)
            if not b then return end
            local x = (rect.screenWidth/2 + row.applied[4] - b.width/2 - rect.left) * ratio
            local y = rect.screenHeight/2 + row.applied[5] - b.height/2
            if keyboard then y = y * ratio else y = rect.height*2/3 - b.height/2 * ratio end
            if x >= 40 and x + b.width + 40 <= rect.width and y >= 60 and y + b.height + 60 <= rect.height then
                row.applied[4] = rect.left + x + b.width/2 - rect.screenWidth/2
                row.applied[5] = y + b.height/2 - rect.screenHeight/2
            end
        end
    end
    if not SameOffset(CurrentPoint(frame),row.applied)
        and API.UpdateBridgePoint("EllesmereUI","fit." .. row.key,frame,row.applied) then
        row.entry = true
        recovered[frame] = row
        SyncChatPanel(eui,row.key,frame,rect)
    end
    if onUpdate and recovered[frame] and SameOffset(CurrentPoint(frame),row.applied) then
        -- Synchronize only the primary backdrop from our own update.
        -- Leave the normal queued pass in place for the provider's tabs.
        local panel = eui._ModuleNS[chat].ECHAT
        if type(panel._PositionChatPanelNow) == "function" then panel._PositionChatPanelNow(frame) end
    end
end

function ns.BeginChat(eui)
    if not Reviewed("chat",chat) or not CreateFrame or not GetPhysicalScreenSize then return end
    local pulse, count = CreateFrame("Frame"), 0
    ns.entryChat = eui
    pulse:SetScript("OnUpdate",function(self)
        count = count + 1
        if count == 2 then
            self:SetScript("OnUpdate",nil)
            ns.entryChat = nil
        end
        API.CallBridgeFeature("EllesmereUI","entryChat",ns.EntryChat,eui,true)
    end)
    ns.EntryChat(eui)
end

-- A provider callback can reuse the last fit only while the same profile,
-- mover, scale and display rectangle still own it.
local function CurrentProjectionRect(frame, row, w)
    local eui = _G.EllesmereUI
    local manager = _G.EditModeManagerFrame
    if not w or eui ~= w.eui
        or not API.IsEnabled() or API.IsLoggingOut() or API.IsGeometryTransitionActive() or API.IsInputReserved()
        or API.IsNativeGamepadInterface() or API.IsControllerOwned()
        or (manager and (manager.editModeActive or (manager.IsShown and manager:IsShown())))
        or eui._unlockActive or (eui.IsUnlockModeActive and eui:IsUnlockModeActive())
        or (eui.SpecOverrides_EditSessionActive and eui.SpecOverrides_EditSessionActive())
        or eui.GetActiveProfileData() ~= w.profile or HasOverrides(w.profile)
        or eui.IsUnlockAnchored(row.key) or ElementHidden(eui, row.key)
        or ElementFrame(eui, row.key) ~= frame or Scale(frame) ~= w.frameScale
        or frame:GetParent() ~= UIParent or Scale(UIParent) ~= w.scale then return end
    for _, link in pairs(EllesmereUIDB and EllesmereUIDB.unlockAnchors or {}) do
        if type(link) == "table" and link.target == row.key then return end
    end
    local rect = API.GetMainhandRect()
    if not rect or not rect.isSpanned or rect.left ~= w.left or rect.right ~= w.right
        or rect.top ~= w.top or rect.bottom ~= w.bottom or rect.screenWidth ~= w.sw
        or rect.screenHeight ~= w.sh or UIParent:GetWidth() ~= w.sw or UIParent:GetHeight() ~= w.sh then return end
    return rect
end

-- BlizzardSkin reapplies tooltipFixedPos inside GameTooltip_SetDefaultAnchor.
-- Waiting for the next HUD pass exposes that single-screen centre for a
-- frame. Restore only the fixed box, leaving the tooltip and its owner alone.
local function RestoreTooltipProjection(tooltip, frame, row)
    local w, db = row.tooltip, _G.EllesmereUIDB
    if not db or db.customTooltips == false or db.tooltipAnchorCursor
        or (tooltip.IsForbidden and tooltip:IsForbidden()) then return end
    local _, target = tooltip:GetPoint(1)
    if (issecretvalue and issecretvalue(target)) or target ~= frame then return end
    local current = CurrentPoint(frame)
    local saved = w.profile.tooltipFixedPos
    if not SameOffset(current, w.source) or SameOffset(current, row.applied)
        or not saved or saved.centerX ~= w.source[4] or saved.centerY ~= w.source[5]
        or not CurrentProjectionRect(frame, row, w) then return end
    local b = FrameBounds(frame, w.scale)
    if b and math.abs(b.width-w.width) < .01 and math.abs(b.height-w.height) < .01 then
        API.UpdateBridgePoint("EllesmereUI", "fit." .. row.key, frame, row.applied)
    end
end

local watchingTooltip
local function WatchTooltipProjection(eui, frame, row, rect)
    if not rect.isSpanned or not hooksecurefunc or type(GameTooltip_SetDefaultAnchor) ~= "function"
        or not ReviewedModule(blizzardSkin) or not eui.GetActiveProfileData then return end
    local profile = eui.GetActiveProfileData()
    local saved = profile and profile.tooltipFixedPos
    local p = row.original
    if not saved or not PublicNumber(saved.centerX) or not PublicNumber(saved.centerY)
        or p[1] ~= "CENTER" or p[3] ~= "CENTER"
        or math.abs(saved.centerX-p[4]) >= 1 or math.abs(saved.centerY-p[5]) >= 1 then return end
    local scale = Scale(UIParent)
    local b = scale and FrameBounds(frame, scale)
    if not b then return end
    row.tooltip = {eui=eui, profile=profile, scale=scale, frameScale=Scale(frame), width=b.width, height=b.height,
        source={"CENTER",UIParent,"CENTER",saved.centerX,saved.centerY},
        left=rect.left, right=rect.right, top=rect.top, bottom=rect.bottom, sw=rect.screenWidth, sh=rect.screenHeight}
    if watchingTooltip then return end
    hooksecurefunc("GameTooltip_SetDefaultAnchor", function(tooltip)
        local box = _G.EllesmereUI_TooltipFixedAnchor
        local active = recovered[box]
        if not active or not active.tooltip or InCombatLockdown()
            or (issecretvalue and issecretvalue(tooltip)) or tooltip ~= _G.GameTooltip then return end
        API.CallBridgeFeature("EllesmereUI", "tooltipReapply", RestoreTooltipProjection, tooltip, box, active)
    end)
    watchingTooltip = true
end

-- EUI reapplies its absolute TOPLEFT after every roster layout. Resolve
-- that one write before paint. Never hook a unit button, save a provider
-- position, or run the full recovery scan in a roster callback.
local watchedRaids = setmetatable({}, {__mode = "k"})
local function RaidContext(frame, row)
    local w, eui = row.raid, _G.EllesmereUI
    if not w or eui ~= w.eui or not eui._ModuleNS or eui._ModuleNS[raidFrames] ~= w.module then return end
    local rect = CurrentProjectionRect(frame, row, w)
    if not rect then return end
    local entry = eui._unlockRegisteredElements[row.key]
    local saved = entry == w.entry and entry.loadPosition(row.key)
    if not saved or saved.point ~= w.point or saved.relPoint ~= w.relPoint
        or saved.x ~= w.x or saved.y ~= w.y then return end
    return rect
end

local function RestoreRaidProjection(frame, row)
    local current, w = CurrentPoint(frame), row.raid
    if not current or current[1] ~= "TOPLEFT" or current[3] ~= "BOTTOMLEFT"
        or SameOffset(current, row.applied) then return end
    local rect = RaidContext(frame, row)
    local b = rect and FrameBounds(frame, w.scale)
    if not b then return end
    local module = w.module
    local tier, override = module._RFResolveTierOverride(module._GetEffectiveRaidSize())
    if tier == w.tier then
        if override ~= w.override or not SameOffset(current, row.original)
            or math.abs(b.width - w.width) >= .01 or math.abs(b.height - w.height) >= .01 then return end
        API.UpdateBridgePoint("EllesmereUI", "fit." .. row.key, frame, row.applied)
        return
    end
    -- A different raid size can move the growth corner and change both
    -- dimensions. Translate the provider's NEW point by the original fit
    -- delta, never the previous tier's clamped position. Require the very
    -- same underlying base footprint, and leave native placements alone.
    if Fits(b, rect, 1) or b.width > rect.width or b.height > rect.height then return end
    local x, y, width, height = module._RFBaseTopLeft()
    if x ~= w.baseX or y ~= w.baseY or width ~= w.baseW or height ~= w.baseH then return end
    local target = RaidTarget(current, rect, b, w.frameScale / w.scale, w.dx, w.dy)
    if API.UpdateBridgePoint("EllesmereUI", "fit." .. row.key, frame, target) then
        row.original, row.applied = current, target
        w.width, w.height, w.tier, w.override = b.width, b.height, tier, override
    end
end

local function WatchRaidProjection(eui, frame, row, rect)
    local module = eui._ModuleNS and eui._ModuleNS[raidFrames]
    local entry = eui._unlockRegisteredElements[row.key]
    if not hooksecurefunc or not rect.isSpanned or not module or not ReviewedModule(raidFrames)
        or type(module._ApplyTierOffset) ~= "function" or type(module._RFBaseTopLeft) ~= "function"
        or type(module._GetEffectiveRaidSize) ~= "function" or type(module._RFResolveTierOverride) ~= "function"
        or not entry or type(entry.loadPosition) ~= "function"
        or row.original[1] ~= "TOPLEFT" or row.original[3] ~= "BOTTOMLEFT" then return end
    local profile = eui.GetActiveProfileData and eui.GetActiveProfileData()
    local saved = entry.loadPosition(row.key)
    if not profile or type(saved) ~= "table" or not PublicNumber(saved.x) or not PublicNumber(saved.y) then return end
    local scale, fs = Scale(UIParent), Scale(frame)
    local b = scale and fs and FrameBounds(frame, scale)
    local bx, by, bw, bh = module._RFBaseTopLeft()
    if not b or not PublicNumber(bx) or not PublicNumber(by) or not PublicNumber(bw) or not PublicNumber(bh) then return end
    local tier, override = module._RFResolveTierOverride(module._GetEffectiveRaidSize())
    row.raid = {eui=eui, module=module, profile=profile, entry=entry, scale=scale, frameScale=fs,
        x=saved.x, y=saved.y, point=saved.point, relPoint=saved.relPoint, width=b.width, height=b.height,
        left=rect.left, right=rect.right, top=rect.top, bottom=rect.bottom, sw=rect.screenWidth, sh=rect.screenHeight,
        baseX=bx, baseY=by, baseW=bw, baseH=bh, tier=tier, override=override,
        dx=row.baseDX or (row.applied[4]-row.original[4])*fs/scale,
        dy=row.baseDY or (row.applied[5]-row.original[5])*fs/scale}
    if watchedRaids[module] then return end
    local busy
    hooksecurefunc(module, "_ApplyTierOffset", function()
        local container = _G.EllesmereUIRaidFrameContainer
        local active = recovered[container]
        if busy or not active or not active.raid or active.raid.module ~= module or InCombatLockdown() then return end
        busy = true
        API.CallBridgeFeature("EllesmereUI", "raidReapply", RestoreRaidProjection, container, active)
        busy = nil
    end)
    watchedRaids[module] = true
end

-- Both corners are independent wizard captures. Check the save and
-- replay separately. At entry, keep the top and right edges fixed in
-- physical pixels across the provider's pending scale change.
local function PresetCorners(eui, rect, scale, plan, profile, grid, ratio)
    local slot = profile.tooltipFixedPos
    if not PairedCorners(slot, profile.shardTransferPos) then return end
    local hw, hh = slot.centerX + 160, 260.5 - slot.centerY
    local function Corner(folder, key, name, point, relative, x, y, tx, ty)
        local entry = eui._unlockRegisteredElements[key]
        if not Reviewed("hud", folder) or not entry or not entry.loadPosition or not Unlinked(eui, key) then return end
        local saved = entry.loadPosition(key)
        if not saved or saved.point ~= point or saved.relPoint ~= relative
            or not PublicNumber(saved.x) or not PublicNumber(saved.y)
            or math.abs(saved.x-x) >= 1 or math.abs(saved.y-y) >= 1 then return end
        local row = ReadMover(eui, key, name, scale, rect, true, nil, nil, ratio ~= nil)
        local p = row and row.original
        if not p or row.frame:IsProtected() or row.ratio ~= 1 or p[1] ~= point or p[3] ~= relative
            or math.abs(p[4]-saved.x) >= 1 or math.abs(p[5]-saved.y) >= 1 then return end
        if grid then
            ratio = ratio or 1
            if key == "EQT_Tracker" then
                tx = rect.right-(grid.edge+grid.step*grid.columns+row.width)*ratio
                ty = rect.top-286*ratio
                if tx < rect.left or ty < rect.bottom then return end
            else
                tx = rect.right-126.33*ratio-rect.screenWidth/2
                ty = rect.top-156.5*ratio-rect.screenHeight/2
            end
        elseif API.IsNativeGamepadInterface() and StockPreset() then
            -- The tracker grows from its header to the full quest list.
            -- Reserve the same headroom as Modern before the screen clamp
            -- pushes the full-height list up. Match the pending UI scale.
            local factor = ratio or 1
            if key == "EQT_Tracker" then
                tx, ty = rect.right-341.67*factor, rect.top-286*factor
                if tx < rect.left or ty < rect.bottom then return end
            else
                tx = rect.right-118.33*factor-rect.screenWidth/2
                ty = rect.top-124*factor-rect.screenHeight/2
            end
        end
        PlanOffset(plan, row, tx-p[4], ty-p[5])
        if plan[row.frame] then plan[row.frame].independent = true end
    end
    Corner(minimap, "EBS_Minimap", "Minimap", "CENTER", "CENTER", hw-118.33, hh-124,
        rect.right-118.33-rect.screenWidth/2, rect.top-124-rect.screenHeight/2)
    Corner("EllesmereUIQuestTracker", "EQT_Tracker", "EUI_CustomQuestTracker", "TOPLEFT", "BOTTOMLEFT",
        2*hw-341.67, 2*hh-344.17, rect.right-341.67, rect.top-344.17)
end

local ModernUnits
-- One synchronous pass and two UI updates cover the saved-position
-- replay and UIParent scale change, independently of the chat module.
function ns.EntryCorners(eui)
    if ModuleVersion(actionBars) ~= "10.2.7" or not ReviewedHUD() or eui._applyingSavedPositions
        or (eui.IsUnlockModeActive and eui:IsUnlockModeActive()) then return end
    local rect, scale, m = EntryRect(eui)
    local profile = rect and eui.GetActiveProfileData and eui.GetActiveProfileData()
    if not profile or HasOverrides(profile) or not ForeverClassic(eui,rect) then return end
    local grid = ModernColumns(eui,rect,scale)
    local target = API.GetTargetHUDScale and API.GetTargetHUDScale(m)
    local plan = {}
    if grid then
        grid.pendingScale = target and target/scale
        local area = AlignedSidePlan(eui,rect,scale,plan,grid)
        if grid.columns and area and ProjectEdge(eui,area,"SCREEN_RIGHT") then
            -- PropagateAnchorChain normally queues this for the next
            -- update. Ask the owner to resolve its own link now as well.
            if type(eui.ReapplyUnlockAnchor)=="function" then eui.ReapplyUnlockAnchor("Bar4") end
        else
            plan = {}
        end
        if not grid.columns then
            grid.columns = 0
            for i=4,5 do
                local key = "Bar"..i
                local f = ElementFrame(eui,key)
                if f and Scale(f) and f:IsVisible() and not ElementHidden(eui,key) then grid.columns = i-3 end
            end
        end
    elseif not API.IsNativeGamepadInterface() then return end
    PresetCorners(eui,rect,scale,plan,profile,grid,target and target/scale or 1)
    for frame,row in pairs(plan) do
        if not SameOffset(CurrentPoint(frame),row.applied)
            and API.UpdateBridgePoint("EllesmereUI","fit."..row.key,frame,row.applied) then
            recovered[frame] = row
        end
    end
    if grid and type(eui.ReapplyUnlockAnchor)=="function"
        and PairedCorners(profile.tooltipFixedPos,profile.shardTransferPos)
        and ProjectEdge(eui,rect,"SCREEN_BOTTOM") then
        ModernUnits(eui,rect,scale,profile)
        for _,key in ipairs({"MainBar","Bar2","Bar3","player","target"}) do
            eui.ReapplyUnlockAnchor(key)
        end
        local stance = EllesmereUIDB.unlockAnchors.StanceBar
        if stance and stance.target=="Bar2" and stance.mode=="POINT" and not stance.edge and not stance.fallback
            and stance.sourcePoint=="BOTTOMLEFT" and stance.targetPoint=="TOPLEFT"
            and PublicNumber(stance.offsetX) and math.abs(stance.offsetX-8)<.51
            and PublicNumber(stance.offsetY) and math.abs(stance.offsetY-3)<.51 then
            eui.ReapplyUnlockAnchor("StanceBar")
        end
        -- Read the unit obstacles only after their linked anchors have
        -- settled. CapturedRow still validates each optional row separately.
        if ns.RefreshCapturedBars then ns.RefreshCapturedBars(eui,rect) end
    end
end

function ns.BeginCorners(eui)
    if not CreateFrame or ModuleVersion(actionBars) ~= "10.2.7" or not ReviewedHUD() then return end
    local pulse, count = CreateFrame("Frame"), 0
    if pulse.RegisterEvent then
        pulse:RegisterEvent("LOADING_SCREEN_DISABLED")
        pulse:SetScript("OnEvent",function(self)
            self:UnregisterEvent("LOADING_SCREEN_DISABLED")
            API.CallBridgeFeature("EllesmereUI","entryCorners",ns.EntryCorners,eui)
        end)
    end
    pulse:SetScript("OnUpdate",function(self)
        count = count+1
        if count >= 2 then
            self:SetScript("OnUpdate",nil)
            if self.UnregisterEvent then self:UnregisterEvent("LOADING_SCREEN_DISABLED") end
        end
        API.CallBridgeFeature("EllesmereUI","entryCorners",ns.EntryCorners,eui)
    end)
    ns.EntryCorners(eui)
end

-- EUI's point-anchor resolver consumes these transient contributions
-- before its idempotence check and subtracts them when measuring links.
-- Do not reposition protected units after the resolver or edit its DB.
local unitFit
local function ReleaseUnits()
    local fit = unitFit
    unitFit = nil
    if not fit then return end
    for _,key in ipairs({"player","target"}) do
        if fit.offsets[key] == fit[key] then
            fit.offsets[key] = nil
            if not fit.eui._unlockActive and fit.eui == _G.EllesmereUI then
                API.CallBridgeFeature("EllesmereUI","unitRelease",fit.eui.ReapplyUnlockAnchor,key)
            end
        end
    end
end

ModernUnits = function(eui,rect,scale,profile)
    local offsets, links = eui._anchorExtraOffset, EllesmereUIDB.unlockAnchors
    if (offsets ~= nil and type(offsets) ~= "table") or type(eui._ExtraAnchorOffset) ~= "function"
        or type(eui.ReapplyUnlockAnchor) ~= "function" or math.abs(links.player.offsetY-372)>.51
        or links.player.fallback or links.target.fallback or rect.width < 1600 or rect.height < 900 then return end
    -- Like EUI's own optional modules, register lazily on first use.
    offsets = offsets or {}
    local function Unit(key, name, sign)
        local frame = _G["EllesmereUIUnitFrames_"..name]
        local p = CurrentPoint(_G[name.."Frame"])
        local point = sign < 0 and "BOTTOMRIGHT" or "BOTTOMLEFT"
        local current = CurrentPoint(frame)
        if not p or p[1] ~= point or p[3] ~= "BOTTOM" or math.abs(p[4]-sign*300)>.01
            or math.abs(p[5]-250)>.01 or not current or current[1] ~= point or current[3] ~= "CENTER"
            or frame ~= ElementFrame(eui,key) or Scale(frame) ~= scale or frame:IsUserPlaced()
            or (offsets[key] and not (unitFit and offsets[key] == unitFit[key])) then return end
        local b = FrameBounds(frame,scale)
        return b and math.abs(b.width-232)<1 and math.abs(b.height-100)<1
    end
    if not Unit("player","Player",-1) or not Unit("target","Target",1) then return end
    if unitFit and unitFit.eui == eui and unitFit.profile == profile and unitFit.offsets == offsets
        and offsets.player == unitFit.player and offsets.target == unitFit.target
        and links.player == unitFit.source and links.target == unitFit.child then return true end
    ReleaseUnits()
    local fit = {eui=eui,profile=profile,offsets=offsets,source=links.player,child=links.target}
    local function Active()
        return unitFit == fit and API.IsEnabled() and not API.IsLoggingOut() and not eui._unlockActive
            and not API.IsNativeGamepadInterface() and not API.IsControllerOwned() and not API.IsHUDEditing()
            and StockPreset() and not links.player.fallback and not links.target.fallback
            and offsets.player == fit.player and offsets.target == fit.target
            and eui.GetActiveProfileData() == profile and not HasOverrides(profile)
            and EllesmereUIDB.unlockAnchors == links and links.player == fit.source and links.target == fit.child
            and math.abs(links.player.offsetY-372)<.51 and ForeverClassic(eui,rect)
    end
    -- The wizard snaps the visible portrait insets (+18,-7) and the
    -- target's inner edge (-38). Modern measures the whole 232x100 frame.
    function fit.player()
        if not Active() then return 0,0 end
        return -300-18-links.player.offsetX,250+7-links.player.offsetY
    end
    function fit.target()
        if not Active() then return 0,0 end
        return 600+38-links.target.offsetX,-links.target.offsetY
    end
    unitFit, offsets.player, offsets.target = fit, fit.player, fit.target
    eui._anchorExtraOffset = offsets
    eui.ReapplyUnlockAnchor("player")
    eui.ReapplyUnlockAnchor("target")
    return true
end

local function RefreshRecovery()
    if InCombatLockdown() or API.IsLoggingOut() or API.IsGeometryTransitionActive() or API.IsInputReserved() then return end
    local eui = _G.EllesmereUI
    local plan, movers, projection, rect, side, modernUnits
    local ready = API.IsEnabled() and eui and type(eui._unlockRegisteredElements) == "table"
        and type(eui.IsUnlockAnchored) == "function" and API.GetMainhandRect
        and not API.IsControllerOwned()
    local enabled = ready and ReviewedHUD() and not API.IsNativeGamepadInterface()
    local nativeChat = ready and ns.NativeChat()
    local nativeSides = ready and ns.NativeSides()
    if parkedSelection or (enabled and _G.BuffBarCooldownViewer) then
        API.CallBridgeFeature("EllesmereUI", "buffSelection", RefreshBuffSelection, eui, enabled)
    end
    if enabled or nativeChat or nativeSides then
        if eui.SpecOverrides_EditSessionActive and eui.SpecOverrides_EditSessionActive() then return end
        if eui._unlockActive or (eui.IsUnlockModeActive and eui:IsUnlockModeActive()) then
            if nativeChat or nativeSides then return end
            movers = UnlockMovers()
            if not movers then return end
        else
            editing = nil
        end
        rect = API.GetMainhandRect()
        local scale = Scale(UIParent)
        if rect and scale and rect.screenWidth == UIParent:GetWidth() and rect.screenHeight == UIParent:GetHeight() then
            if nativeChat or nativeSides then
                if nativeChat then plan = WizardChatPlan(eui, rect, scale) end
                local profile = eui.GetActiveProfileData and eui.GetActiveProfileData()
                if nativeSides and ModuleVersion(actionBars) == "10.2.7"
                    and rect.isSpanned and ReviewedHUD() and not eui._applyingSavedPositions
                    and profile and not HasOverrides(profile) and ForeverClassic(eui, rect) then
                    projection = rect
                    plan = plan or {}
                    PresetCorners(eui, rect, scale, plan, profile)
                end
            elseif ForeverClassic(eui, rect) and not (eui.GetActiveProfileData and HasOverrides(eui.GetActiveProfileData())) then
                if rect.isSpanned then projection = rect end
                plan = ClassicPlan(eui, rect, scale)
                if rect.isSpanned then plan = WizardPlan(eui, rect, scale, 0, plan) end
            else
                plan = PlanRecovery(eui, rect, scale)
            end
            local grid = enabled and plan and not editing and ModernColumns(eui,rect,scale)
            if nativeSides or ((projection or grid) and ReviewedSides()) then
                plan = plan or {}
                -- A generated HUD has no stock Modern grid. Without the optional
                -- minimap, ClassicPlan cannot infer the setup window. Verify the
                -- tracker's own wizard capture before reserving side-bar space.
                if enabled and projection and not grid and not editing and not eui._applyingSavedPositions
                    and ModuleVersion(actionBars) == "10.2.7" and not plan[_G.EUI_CustomQuestTracker]
                    and not eui._unlockRegisteredElements.EBS_Minimap then
                    local profile = eui.GetActiveProfileData and eui.GetActiveProfileData()
                    if profile and not HasOverrides(profile) then
                        PresetCorners(eui,rect,scale,plan,profile)
                    end
                end
                side = AlignedSidePlan(eui, rect, scale, plan, grid)
                local profile = grid and eui.GetActiveProfileData and eui.GetActiveProfileData()
                if profile and not HasOverrides(profile) and not eui._applyingSavedPositions then
                    grid.columns = grid.columns or 0
                    PresetCorners(eui,rect,scale,plan,profile,grid)
                    if projection and PairedCorners(profile.tooltipFixedPos,profile.shardTransferPos) then
                        modernUnits = ModernUnits(eui,rect,scale,profile)
                        if modernUnits then ClearModernPlayer(eui,rect,plan) end
                    end
                end
            end
            if enabled and plan and rect.isSpanned then PlanIndicators(plan, eui, rect, scale) end
        end
    end
    if unitFit and not modernUnits then ReleaseUnits() end
    if projection or projectedEdges.SCREEN_BOTTOM then ProjectEdge(eui, projection, "SCREEN_BOTTOM") end
    if projection or side or projectedEdges.SCREEN_RIGHT then
        local placed = ProjectEdge(eui, side or (enabled and projection and ClassicRight(eui, projection)), "SCREEN_RIGHT")
        if side and not placed and _G.EABBar_Bar5 then plan[_G.EABBar_Bar5] = nil end
    end
    for frame, row in pairs(plan or {}) do
        if not SameOffset(CurrentPoint(frame), row.applied) then
            if API.UpdateBridgePoint("EllesmereUI", "fit." .. row.key, frame, row.applied) then
                recovered[frame] = row
                if row.key == "RF_RaidFrames" then
                    API.CallBridgeFeature("EllesmereUI", "raidWatch", WatchRaidProjection, eui, frame, row, rect)
                elseif row.key == "EUI_TooltipAnchor" then
                    API.CallBridgeFeature("EllesmereUI", "tooltipWatch", WatchTooltipProjection, eui, frame, row, rect)
                end
                SyncChatPanel(eui, row.key, frame, rect)
                local mover = movers and movers[row.key]
                if mover then API.CallBridgeFeature("EllesmereUI", "sync." .. row.key, mover.Sync, mover) end
            elseif row.independent then
                plan[frame] = nil
            else
                plan = nil
                break
            end
        end
    end
    for frame, old in pairs(recovered) do
        if not plan or not plan[frame] then
            if not SameOffset(CurrentPoint(frame), old.applied)
                or API.UpdateBridgePoint("EllesmereUI", "release." .. old.key, frame, old.original) then
                recovered[frame] = nil
                SyncChatPanel(eui, old.key, frame)
            end
        end
    end
end

local function PlaceGroup(row, bounds, group, rect, ratio, obstacles, members)
    if group.width > rect.width or group.height > rect.height then
        row.position, row.proposed = nil, nil
        return
    end
    local dx, dy = row.proposed.left - bounds.left, row.proposed.bottom - bounds.bottom
    local left = math.max(rect.left, math.min(group.left + dx, rect.right - group.width))
    local bottom = math.max(rect.bottom, math.min(group.bottom + dy, rect.top - group.height))
    if obstacles then left, bottom = ClearPosition(left, bottom, group, rect, obstacles, members) end
    dx, dy = left - group.left, bottom - group.bottom
    row.position.x = row.position.x + (bounds.left + dx - row.proposed.left) * ratio
    row.position.y = row.position.y + (bounds.bottom + dy - row.proposed.bottom) * ratio
    row.proposed.left, row.proposed.bottom = bounds.left + dx, bounds.bottom + dy
    row.groupProposed = {left = left, bottom = bottom, width = group.width, height = group.height}
end

local function FitDefaultFocus(row, targetRow, rect)
    local focus = row.groupProposed
    local target = targetRow and (targetRow.groupProposed or targetRow.groupCurrent or targetRow.current)
    if not focus or not target or not Overlaps(focus.left, focus.bottom, focus, target) then return end
    -- Keep the stock horizontal relationship if the wider replacement fits.
    local left, bottom = target.left + target.width + frameClearance, focus.bottom
    if left + focus.width > rect.right then
        left, bottom = focus.left, target.bottom + target.height + frameClearance
    end
    if left < rect.left or left + focus.width > rect.right or bottom + focus.height > rect.top then return end
    local dx, dy = left - focus.left, bottom - focus.bottom
    row.position.x, row.position.y = row.position.x + dx, row.position.y + dy
    row.proposed.left, row.proposed.bottom = row.proposed.left + dx, row.proposed.bottom + dy
    focus.left, focus.bottom = left, bottom
end

local function GroupBounds(eui, key, bounds, uiScale, map)
    local anchors = EllesmereUIDB and EllesmereUIDB.unlockAnchors
    if eui.IsUnlockAnchored(key) then
        local link = type(anchors) == "table" and anchors[key]
        local target = type(link) == "table" and link.target or nil
        if target ~= nil and type(target) ~= "string" then return nil, nil, "ELLESMERE_HUD_ANCHOR_GRAPH" end
        local cursor, seen, count = key, {}, 0
        while type(anchors) == "table" and type(anchors[cursor]) == "table" and anchors[cursor].target do
            if seen[cursor] or count >= 100 then return nil, nil, "ELLESMERE_HUD_ANCHOR_GRAPH" end
            if type(anchors[cursor].target) ~= "string" then return nil, nil, "ELLESMERE_HUD_ANCHOR_GRAPH" end
            seen[cursor], cursor, count = true, anchors[cursor].target, count + 1
        end
        if target and type(eui.IsScreenEdgeKey) == "function" and eui.IsScreenEdgeKey(target) then
            return nil, nil, "ELLESMERE_HUD_SCREEN_EDGE", {ElementName(eui, target)}
        end
        return nil, nil, target and "ELLESMERE_HUD_FOLLOWS" or "ELLESMERE_HUD_ANCHORED",
            target and {ElementName(eui, target)} or nil
    end
    if not bounds then return nil, nil, "ELLESMERE_HUD_BOUNDS" end
    local padL, padR, padT, padB = ElementOverhang(eui, key, ElementFrame(eui, key), uiScale, map)
    local group = {left = bounds.left - padL, bottom = bounds.bottom - padB,
        width = bounds.width + padL + padR, height = bounds.height + padT + padB}
    local keys, members = {key}, {[key] = true}
    if key:match("^TBB_%d+$") then
        local ns = eui._ModuleNS and eui._ModuleNS[cooldowns]
        local tbb = ns and ns.GetTrackedBuffBars and ns.GetTrackedBuffBars()
        local bars = tbb and tbb.bars
        local cfg = bars and bars[tonumber(key:sub(5))]
        local gid = cfg and ns.TBBBarGroupID and ns.TBBBarGroupID(cfg)
        if gid and gid ~= 0 then
            for index, member in ipairs(bars) do
                local child = "TBB_" .. index
                if child ~= key and ns.TBBBarGroupID(member) == gid then
                    local b = FrameBounds(ElementFrame(eui, child), uiScale)
                    if not b then return nil, nil, "ELLESMERE_HUD_CHILD_BOUNDS", {ElementName(eui, child)} end
                    local right, top = math.max(group.left + group.width, b.left + b.width),
                        math.max(group.bottom + group.height, b.bottom + b.height)
                    group.left, group.bottom = math.min(group.left, b.left), math.min(group.bottom, b.bottom)
                    group.width, group.height = right - group.left, top - group.bottom
                    members[child], keys[#keys + 1] = true, child
                end
            end
        end
    end
    if type(anchors) == "table" then
        local i = 1
        while i <= #keys do
            for child, link in pairs(anchors) do
                if type(link) == "table" and link.target == keys[i] then
                    if members[child] or #keys >= 100 then return nil, nil, "ELLESMERE_HUD_ANCHOR_GRAPH" end
                    members[child], keys[#keys + 1] = true, child
                    local childFrame = ElementFrame(eui, child)
                    local b = FrameBounds(childFrame, uiScale)
                    if b then
                        local cl, cr, ct, cb = ElementOverhang(eui, child, childFrame, uiScale)
                        local right = math.max(group.left + group.width, b.left + b.width + cr)
                        local top = math.max(group.bottom + group.height, b.bottom + b.height + ct)
                        group.left, group.bottom = math.min(group.left, b.left - cl), math.min(group.bottom, b.bottom - cb)
                        group.width, group.height = right - group.left, top - group.bottom
                    elseif not ElementHidden(eui, child) then
                        return nil, nil, "ELLESMERE_HUD_CHILD_BOUNDS", {ElementName(eui, child)}
                    end
                end
            end
            i = i + 1
        end
    end
    return group, #keys > 1, nil, nil, members
end


local function FitPosition(map, left, bottom, bounds, rect, ratio)
    if map.centerXY then
        return {point = "CENTER", relPoint = "CENTER",
            x = left + bounds.width / 2 - rect.screenWidth / 2,
            y = bottom + bounds.height / 2 - rect.screenHeight / 2}
    end
    return {point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = left * ratio, y = bottom * ratio}
end

function Transfer:IsAvailable()
    local eui = _G.EllesmereUI
    return API.IsEnabled() and eui and type(eui.IsUnlockAnchored) == "function"
end

-- The partial import carries the selected wizard preset into a new
-- profile. Its MainBar row requests that copy, never a new screen offset.
-- After reload compare the active profile's snapshot with the live graph.
-- The original Default and pending imports still need the normal review.
local function ClassicCopyFits(context, profile, rows)
    local db, name, main = EllesmereUIDB, context.profileName, rows[1]
    if not db or type(name) ~= "string" or name == "" or name == "Default" or db.activeProfile ~= name
        or not db.profiles or db.profiles[name] ~= profile or type(profile) ~= "table"
        or not main or not main.classicCopy or not main.position or context.unavailable then return false end
    local bars = profile.addons and profile.addons[actionBars]
    local saved = bars and bars.barPositions and bars.barPositions.MainBar
    local pos = main.position
    if type(saved) ~= "table" or saved.point ~= pos.point or saved.relPoint ~= pos.relPoint
        or not PublicNumber(pos.x) or not PublicNumber(pos.y)
        or not PublicNumber(saved.x) or not PublicNumber(saved.y)
        or math.abs(saved.x - pos.x) > .01 or math.abs(saved.y - pos.y) > .01 then return false end
    local links = profile.unlockLayout and profile.unlockLayout.anchors
    local live = db.unlockAnchors or {}
    if not links and not next(live) and WizardBars(profile) then links = {} end
    if type(links) ~= "table" then return false end
    for key, link in pairs(live) do
        local snapshot = links[key]
        if type(snapshot) ~= "table" or type(link) ~= "table" then return false end
        for field, value in pairs(link) do if snapshot[field] ~= value then return false end end
        for field in pairs(snapshot) do if link[field] == nil then return false end end
    end
    for key in pairs(links) do if live[key] == nil then return false end end
    -- Each linked child is measured in its own right. Dormant unit cast
    -- strips may have no resolved rectangle until their unit is visible.
    for _, row in ipairs(rows) do
        if row.current then
            if not Fits(row.current, context.rect, 1) then return false end
        elseif not row.map.key:match("Castbar$") then
            return false
        end
    end
    return true
end

function Transfer:Preview(direction)
    direction = direction or "fit"
    local eui = _G.EllesmereUI
    if not self:IsAvailable() or not Enum then return nil, "ELLESMERE_HUD_UNAVAILABLE" end
    local manager = _G.EditModeManagerFrame
    if InCombatLockdown() or (manager and (manager.editModeActive or (manager.IsShown and manager:IsShown())))
        or (eui.IsUnlockModeActive and eui:IsUnlockModeActive())
        or (eui.SpecOverrides_EditSessionActive and eui.SpecOverrides_EditSessionActive())
        or API.IsInputReserved() then
        return nil, "ELLESMERE_HUD_BUSY"
    end
    local targetSizes = {}
    local uiScale = Scale(UIParent)
    for _, map in ipairs(Mappings(eui)) do
        if map.index == "RightBar1" or map.index == "RightBar2" then
            local bounds = uiScale and FrameBounds(ElementFrame(eui, map.key), uiScale)
            local index = Enum.EditModeActionBarSystemIndices and Enum.EditModeActionBarSystemIndices[map.index]
            if bounds and index then targetSizes[index] = {width = bounds.width, height = bounds.height} end
        end
    end
    local context = API.GetHUDTransferSource(direction == "fit", targetSizes)
    if not context and direction ~= "fit" then
        context = API.GetHUDTransferSource(true)
    end
    if not context then return nil, "ELLESMERE_HUD_NO_LAYOUT" end
    local rect = context.rect
    context.unavailable = nil
    context.block = nil
    context.workspace = HUD.GetWorkspaceRect()
    context.profileName = eui.GetActiveProfileName and eui.GetActiveProfileName()
    local profile = eui.GetActiveProfileData and eui.GetActiveProfileData()
    if HasOverrides(profile) then context.block = "ELLESMERE_HUD_OVERRIDES" end
    local classic = direction == "fit" and not context.controller and not context.block
        and ReviewedModule(actionBars)
        and (ForeverClassic(eui, rect) or WizardBars(profile))
    if (direction == "ellesmere" or direction == "blizzard") and not context.generated then
        context.block = "ELLESMERE_HUD_NEED_NATIVE"
    end
    local minimapObstacles = context.controller and direction ~= "blizzard" and uiScale and GamepadMinimapObstacles(eui, uiScale)
    local rows, targetRow = {}
    for _, map in ipairs(Mappings(eui)) do
        local destination = rect
        if map.fitFallback and rect.width > 32 and rect.height > 32 then
            destination = {left = rect.left + 8, bottom = rect.bottom + 8,
                right = rect.right - 8, top = rect.top - 8, width = rect.width - 16, height = rect.height - 16}
        end
        local row = {map = map}
        local frame = ElementFrame(eui, map.key)
        if not map.optional or (frame and not ElementHidden(eui, map.key)) then
            local bounds = uiScale and FrameBounds(frame, uiScale)
            row.current = bounds
            local group, members
            if direction ~= "blizzard" then
                group, row.linkedGroup, row.reason, row.reasonArgs, members = GroupBounds(eui, map.key, bounds, uiScale, map)
                if row.linkedGroup or (group and bounds and (group.left ~= bounds.left or group.bottom ~= bounds.bottom
                    or group.width ~= bounds.width or group.height ~= bounds.height)) then
                    row.groupCurrent = group
                end
            end
            local obstacles = map.folder == minimap and minimapObstacles
            if context.controller and map.folder == actionBars then
                row.reason = "ELLESMERE_HUD_NATIVE_PAD"
            elseif not frame then
                row.reason, row.reasonArgs = UnavailableReason(map.folder)
                context.unavailable = true
            elseif classic and bounds then
                -- The provider keeps the original links on a partial import.
                -- Offer one unchanged module to create a fresh named copy.
                -- Baking the temporary offsets into that copy would double
                -- the shift on reload and strand it on a restored window.
                if map.key == "MainBar" then
                    local pos = eui._unlockRegisteredElements.MainBar.loadPosition
                    row.position = pos and Copy(pos("MainBar"))
                    row.proposed, row.classicCopy = bounds, true
                    row.reason, row.reasonArgs = nil, nil
                else
                    row.reason = row.reason or "ELLESMERE_HUD_KEEP"
                end
            elseif direction ~= "blizzard" and not group then
                row.reason = row.reason or "ELLESMERE_HUD_BOUNDS"
            elseif direction ~= "blizzard" and not Fits(group, rect)
                and (group.width > destination.width or group.height > destination.height) then
                row.reason = "ELLESMERE_HUD_GROUP_TOO_LARGE"
            elseif direction == "fit" and bounds then
                -- Offer a temporary placement for explicit import even though
                -- its live bounds now fit the display.
                local temporary = recovered[frame] and SameOffset(CurrentPoint(frame), recovered[frame].applied)
                if Fits(group, rect) and not temporary and (not obstacles
                    or ClearsObstacles(group.left, group.bottom, group, obstacles, members)) then
                    row.reason = "ELLESMERE_HUD_KEEP"
                elseif group.width <= destination.width and group.height <= destination.height then
                    local left = math.max(destination.left, math.min(bounds.left, destination.right - bounds.width))
                    local bottom = math.max(destination.bottom, math.min(bounds.bottom, destination.top - bounds.height))
                    row.proposed = {left = left, bottom = bottom, width = bounds.width, height = bounds.height}
                    local ratio = ProfileOffsetScale(map, Scale(frame), uiScale)
                    row.position = FitPosition(map, left, bottom, bounds, rect, ratio)
                    PlaceGroup(row, bounds, group, destination, ratio, obstacles, members)
                end
            elseif direction == "blizzard" and bounds then
                HUD.Fallback(row, context, bounds)
            elseif direction == "ellesmere" and not context.block then
                local x, y
                row.position, x, y = HUD.Position(context, map, frame, ProfileOffsetScale)
                if row.position then
                    local width, height = bounds and bounds.width or 0, bounds and bounds.height or 0
                    local dx, dy = PointOrigin(row.position.point, 0, 0, width, height)
                    row.proposed = {left = x - dx, bottom = y - dy, width = width, height = height}
                    PlaceGroup(row, bounds, group, destination, ProfileOffsetScale(map, Scale(frame), uiScale),
                        obstacles, members)
                    if context.controller and map.key == "focus" and context.transferDefaults
                        and context.transferDefaults[FindSystem(context.transferLayout, map)] then
                        FitDefaultFocus(row, targetRow, rect)
                    end
                elseif map.fitFallback and bounds and Fits(group, rect) then
                    row.reason = "ELLESMERE_HUD_KEEP"
                elseif map.fitFallback and bounds and group.width <= destination.width and group.height <= destination.height then
                    -- EUI-only elements have no serialized Blizzard equivalent.
                    -- Project their screen proportions into Mainhand once, then
                    -- keep their linked group fully inside the viewport.
                    local left = rect.left + (bounds.left + bounds.width / 2) / rect.screenWidth * rect.width - bounds.width / 2
                    local bottom = rect.bottom + (bounds.bottom + bounds.height / 2) / rect.screenHeight * rect.height - bounds.height / 2
                    local ratio = ProfileOffsetScale(map, Scale(frame), uiScale)
                    row.proposed = {left = left, bottom = bottom, width = bounds.width, height = bounds.height}
                    row.position = FitPosition(map, left, bottom, bounds, rect, ratio)
                    PlaceGroup(row, bounds, group, destination, ratio, obstacles, members)
                end
            end
            if not (row.position or row.anchor or row.reason) then row.reason = "ELLESMERE_HUD_NO_ANCHOR" end
            if map.key == "target" then targetRow = row end
            rows[#rows + 1] = row
        end
    end
    if classic and not self:HasPendingReload() and ClassicCopyFits(context, profile, rows) then
        for _, row in ipairs(rows) do
            row.position, row.proposed, row.classicCopy, row.reasonArgs = nil, nil, nil, nil
            row.reason = row.current and "ELLESMERE_HUD_KEEP" or "ELLESMERE_HUD_BOUNDS"
        end
        context.classicFit = true
    end
    -- A mapped child follows the selected root rather than receiving its own
    -- saved position. Show that movement even when the child is not selectable.
    local roots = {}
    for _, row in ipairs(rows) do
        if row.position then roots[row.map.key] = row end
    end
    local links = EllesmereUIDB and EllesmereUIDB.unlockAnchors
    for _, row in ipairs(rows) do
        if direction ~= "blizzard" and not row.position and row.current and type(links) == "table" then
            local key, seen = row.map.key, {}
            while type(links[key]) == "table" and links[key].target and not seen[key] do
                seen[key], key = true, links[key].target
                local root = roots[key]
                if root then
                    row.followKey = key
                    row.reason, row.reasonArgs = "ELLESMERE_HUD_MOVES_WITH", {ElementName(eui, key) or key}
                    row.proposed = {left = row.current.left + root.proposed.left - root.current.left,
                        bottom = row.current.bottom + root.proposed.bottom - root.current.bottom,
                        width = row.current.width, height = row.current.height}
                    break
                end
            end
        end
    end
    local native = context.generated or context.source
    return rows, native and native.layoutName, context
end

function Transfer:HasPendingReload()
    local eui = _G.EllesmereUI
    return self.reloadProfile ~= nil and eui and eui.GetActiveProfileName
        and eui.GetActiveProfileName() == self.reloadProfile
end

-- Only verified preset copies can skip this step. Other profiles retain the
-- wizard's explicit choice of Fit or Copy from the native layout.
function Transfer:GetWizardFit()
    local rows, _, context = self:Preview("fit")
    if not rows or not context.classicFit then return end
    local signature = {context.profileName, API.GetGeometrySignature(context.rect)}
    local kept = 0
    for _, row in ipairs(rows) do
        local b = row.current
        if b then
            kept = kept + 1
            signature[#signature + 1] = string.format("%s,%.2f,%.2f,%.2f,%.2f",
                row.map.key, b.left, b.bottom, b.width, b.height)
        end
    end
    local summary = string.format("EllesmereUI  ·  %s\n%d / %d  ·  %s",
        context.profileName, kept, #rows, API.GetText("ELLESMERE_HUD_KEEP"))
    if kept < #rows then summary = summary .. "\n" .. string.format(API.GetText("HUD_PROFILE_BLOCKED"), #rows - kept) end
    return {signature = table.concat(signature, "|"), summary = summary}
end

local function ApplyProfileRootPositions(eui, rootRows)
    for _, row in ipairs(rootRows) do
        local map = row.map
        local element = eui._unlockRegisteredElements and eui._unlockRegisteredElements[map.key]
        if element and type(element.savePos) == "function" then
            pcall(element.savePos, map.key, row.position.point, row.position.relPoint, row.position.x, row.position.y)
        elseif eui.GetActiveProfileData then
            local profile = eui.GetActiveProfileData()
            if type(profile) == "table" then
                profile[map.positionKey] = map.centerXY
                    and {centerX = row.position.x, centerY = row.position.y}
                    or Copy(row.position)
            end
        end
        if element and type(element.applyPos) == "function" then
            pcall(element.applyPos)
        end
    end
end

function Transfer:OpenImport(rows, onComplete)
    local eui = _G.EllesmereUI
    local addons, cdmSpells, rootRows = {}, {}, {}
    local snapshot
    for _, row in ipairs(rows) do
        if row.position then
            local map = row.map
            if map.profileRoot then
                rootRows[#rootRows + 1] = row
            else
                if not snapshot then
                    if not (eui.SnapshotAllAddons and eui.EncodePayload and eui.ImportProfileInteractive
                        and eui.GetActiveProfileData) then return false end
                    snapshot = eui.SnapshotAllAddons()
                    if not snapshot or not snapshot.addons then return false end
                    if HasOverrides(snapshot) then
                        return false, "ELLESMERE_HUD_OVERRIDES"
                    end
                end
                local profile = snapshot.addons[map.folder]
                if type(profile) ~= "table" then return false end
                if map.specKey then
                    local ns = eui._ModuleNS and eui._ModuleNS[cooldowns]
                    if not ns or not ns.GetActiveSpecKey or ns.GetActiveSpecKey() ~= map.specKey then return false end
                    local store = EllesmereUIDB and EllesmereUIDB.spellAssignments
                    local bucket = store and store.profiles and store.profiles[eui.GetActiveProfileName()]
                    local spec = bucket and bucket.specProfiles and bucket.specProfiles[map.specKey]
                    if type(spec) ~= "table" then return false end
                    -- Vendor imports replace a spec bucket. Include its full copy,
                    -- preserving spell assignments and every unrelated setting.
                    cdmSpells[map.specKey] = cdmSpells[map.specKey] or Copy(spec)
                    profile = cdmSpells[map.specKey]
                end
                local positions
                if row.classicCopy then
                    if map.key ~= "MainBar" or not (ForeverClassic(eui, API.GetMainhandRect())
                        or WizardBars(eui.GetActiveProfileData())) then return false end
                    -- EUI's SnapshotUnlockLayout merges the live links into
                    -- the new profile. No changes to its saved points.
                elseif map.positionTable then
                    positions = profile[map.positionTable]
                    if not positions then positions = {}; profile[map.positionTable] = positions end
                    if type(positions) ~= "table" then return false end
                    positions[map.positionKey] = row.position
                else
                    profile[map.positionKey] = row.position
                end
                if map.specKey then
                    local ns = eui._ModuleNS[cooldowns]
                    local bars = profile.trackedBuffBars and profile.trackedBuffBars.bars
                    local cfg = bars and bars[tonumber(map.positionKey)]
                    local gid = cfg and ns.TBBBarGroupID and ns.TBBBarGroupID(cfg)
                    if gid and gid ~= 0 then
                        for index, member in ipairs(bars) do
                            if ns.TBBBarGroupID(member) == gid then positions[tostring(index)] = Copy(row.position) end
                        end
                    end
                end
                addons[map.folder] = snapshot.addons[map.folder]
            end
        end
    end
    if not next(addons) and #rootRows == 0 then return false, "ELLESMERE_HUD_NO_CHANGES" end
    if not next(addons) then
        ApplyProfileRootPositions(eui, rootRows)
        if onComplete then onComplete("applied") end
        return true
    end
    local base = eui.GetActiveProfileData()
    local payload = {version = 3, type = "full", data = {
        addons = addons, partialImport = true, layoutExcluded = true, overridesExcluded = true,
        windowSkinLook = base and base.windowSkinLook,
    }}
    if next(cdmSpells) then payload.data.cdmSpells = cdmSpells end
    if eui.StampPayloadClient then eui.StampPayloadClient(payload) end
    local encoded = eui.EncodePayload(payload)
    if not encoded then return false end

    local activeBefore = eui.GetActiveProfileName and eui.GetActiveProfileName()
    -- A name supplied by a partner addon can authorize replacing that profile
    -- in EllesmereUI. User-entered names go through its duplicate-name check.
    return eui.ImportProfileInteractive({
        importString = encoded, source = "Offhand",
        callback = function(accepted)
            local result
            if accepted then
                -- Spec assignments can leave the new profile inactive.
                local activeAfter = eui.GetActiveProfileName and eui.GetActiveProfileName()
                if activeBefore and activeAfter and activeAfter ~= activeBefore then
                    self.reloadProfile = activeAfter
                    result = "reload"
                    if #rootRows > 0 then
                        ApplyProfileRootPositions(eui, rootRows)
                    end
                else
                    result = "inactive"
                end
                if result == "inactive" then API.Print(API.GetText("ELLESMERE_HUD_SAVED_INACTIVE")) end
            end
            if onComplete then
                onComplete(result)
            elseif result == "reload" then
                if self.PromptImportReload then self:PromptImportReload()
                else API.Print(API.GetText("ELLESMERE_HUD_RELOAD")) end
            end
        end,
    })
end

function Transfer:Run(action)
    if action ~= "" and action ~= "preview" and action ~= "import" and action ~= "fallback" then
        API.Print(API.GetText("ELLESMERE_HUD_HELP"))
        return
    end
    if self.ShowPreview then
        self:ShowPreview(action == "import" and "ellesmere" or action == "fallback" and "blizzard" or "fit")
    else
        API.Print(API.GetText("ELLESMERE_HUD_UNAVAILABLE"))
    end
end

-- What core reads from the HUD transfer provider (docs/BRIDGES.md): the addon
-- whose load and enable state show the transfer controls, the import reload
-- popup, the preview direction that copies Offhand's native layout into the
-- profile, and the locale keys of the provider's texts (Bridge.lua beside this
-- file names them).

-- Forever Essentials and QoL can run without Action Bars or Unit Frames.
-- Keep their transient anchors independent of the linked HUD and of each
-- other. Only replace a verified default or our last translation of it.
local alerts = {}
local function MovableAlert(frame, parent)
    return Scale(frame) and frame:GetParent() == (parent or UIParent) and not frame:IsProtected()
        and not (frame.IsUserPlaced and frame:IsUserPlaced())
end

local function FitAlert(key, frame, point, x, y, dx, dy, feedRect, tolerance, relative, parent)
    local old = alerts[key]
    if old and old.frame ~= frame then
        if MovableAlert(old.frame, old.parent) and SameOffset(CurrentPoint(old.frame), old.applied)
            and not API.UpdateBridgePoint("EllesmereUI", "release."..key, old.frame, old.original) then return end
        alerts[key], old = nil, nil
    end
    if not MovableAlert(frame, parent) or (old and parent ~= old.parent) then alerts[key] = nil; return end
    relative = relative or point
    local current = CurrentPoint(frame)
    local owned = old and SameOffset(current, old.applied)
    local original = owned and old.original or current
    -- The provider snaps its default to the pixel grid (260 became 259.81
    -- at 70%). Retain the actual point for exact restoration and keep the
    -- stricter ownership comparison above for points we have written.
    -- A scale change must not invalidate the original snap on an owned point.
    tolerance = owned and old.tolerance or tolerance or .51
    if not original or original[1] ~= point or original[3] ~= relative
        or math.abs(original[4]-x) > tolerance or math.abs(original[5]-y) > tolerance then
        alerts[key] = nil
        return
    end
    local ratio = Scale(frame) / Scale(UIParent)
    if feedRect then
        -- Six default rows can cover the target portrait. Reserve the
        -- hidden unit frames as well, so acquiring a target won't move loot.
        local scale, obstacles = Scale(UIParent), {}
        local bounds = FrameBounds(frame, scale)
        if bounds then
            for _, name in ipairs({"EllesmereUIUnitFrames_Target", "EllesmereUIUnitFrames_TargetTarget",
                "EllesmereUIUnitFrames_Player", "EABBar_Bar4", "EABBar_Bar5", "ObjectiveTrackerFrame",
                "EUI_CustomQuestTracker", "MinimapCluster"}) do
                local f = _G[name]
                local b = f and Scale(f) and (name:find("UnitFrames") or f:IsVisible()) and FrameBounds(f, scale)
                if b then b.key = name; obstacles[#obstacles+1] = b end
            end
            local left = feedRect.right + original[4]*ratio - bounds.width
            local bottom = feedRect.bottom + original[5]*ratio
            -- Keep the provider's lower edge clear of the action bar rows.
            local area = {left=feedRect.left, right=feedRect.right, bottom=bottom, top=feedRect.top}
            local tx, ty = ClearPosition(left, bottom, bounds, area, obstacles, {})
            dx, dy = dx + (tx-left), dy + (ty-bottom)
        end
    end
    local target = {point, UIParent, relative, original[4]+dx/ratio, original[5]+dy/ratio}
    if not SameOffset(current, target) and API.UpdateBridgePoint("EllesmereUI", "fit."..key, frame, target) then
        alerts[key] = {frame=frame, original=original, applied=target, tolerance=tolerance, parent=parent}
    end
end

local function DefaultFeed(eui)
    local feed = eui._LootFeed
    if not feed or type(feed.Get) ~= "function" or not feed.Get("enabled") or feed.Get("pos")
        or not Unlinked(eui, "EUI_LootFeed")
        or ElementHidden(eui, "EUI_LootFeed") then return end
    return ElementFrame(eui, "EUI_LootFeed")
end

local function RefreshFeed(eui, rect)
    FitAlert("lootFeed", DefaultFeed(eui), "BOTTOMRIGHT", -320, 260, rect.right-rect.screenWidth, rect.bottom, rect)
end

-- Only the registered, visual roots in 10.2.5. In particular, the bobber
-- indicator is independent of both secure fishing buttons. The arrow is
-- independent of the moving world-space navigation marker.
local essentials, quality = "EllesmereUIForeverEssentials", "EllesmereUIQoL"
local optionalAlerts = {
    {key="EUI_ActiveForm", folder=essentials, field="_ActiveForm", name="EllesmereUIActiveForm", y=-200},
    {key="EUI_FishingBobber", folder=essentials, field="_Fishing", y=-180},
    {key="EUI_JunkList", folder=essentials, field="_JunkItems", name="EllesmereUIJunkList", y=0},
    {key="EUI_WaypointArrow", folder=quality, field="WaypointArrow", y=220},
}

local function RefreshOptional(eui, rect, spec)
    local key = spec.key
    local element = eui._unlockRegisteredElements and eui._unlockRegisteredElements[key]
    if type(element) ~= "table" then return FitAlert(key) end
    local reviewed = spec.folder == essentials and Reviewed("essentials",essentials)
        or spec.folder == quality and Reviewed("quality",quality)
    if not reviewed then
        -- Only already-created named visual roots can qualify by shape.
        -- Never probe an unknown lazy getter to discover its frame.
        local version = ModuleVersion("EllesmereUI")
        local root = spec.name and _G[spec.name]
        if type(version) ~= "string" or not version:find("%S") or ModuleVersion(spec.folder) ~= version
            or not root or type(eui.GetActiveProfileData) ~= "function"
            or type(eui.GetActiveProfileData()) ~= "table" or not EllesmereUIDB
            or type(EllesmereUIDB.unlockAnchors) ~= "table"
            or not API.HasBridgeMethods("EllesmereUI","visual."..key,root,"GetName","GetParent","IsProtected",
                "IsUserPlaced","IsForbidden","GetEffectiveScale","GetNumPoints","GetPoint","SetPoint")
            or not MovableAlert(root) or root:GetName() ~= spec.name then return FitAlert(key) end
    end
    local owner = eui
    if spec.folder == quality then owner = eui._ModuleNS and eui._ModuleNS[quality] end
    local feature = owner and owner[spec.field]
    -- The registered getter may construct an enabled widget. Check identity,
    -- settings and ownership before asking the provider for a frame.
    if element.key ~= key or element.folder ~= spec.folder or not feature
        or type(feature.Get) ~= "function" or type(element.loadPosition) ~= "function"
        or type(element.isHidden) ~= "function" or type(element.getFrame) ~= "function" then
        return FitAlert(key)
    end
    -- An explicit save can coincide with our last point. Respect it even
    -- when the first refresh after that save is Restore Window.
    if feature.Get("pos") ~= nil or not Unlinked(eui, key) then alerts[key] = nil; return end
    if not rect or element.isHidden(key) ~= false then return FitAlert(key) end
    if spec.field == "_Fishing" then
        if not feature.IndicatorOn or not feature.IndicatorOn() then return FitAlert(key) end
    elseif feature.Get("enabled") ~= true then return FitAlert(key) end
    local pos = element.loadPosition(key)
    if not pos or pos.point ~= "CENTER" or pos.relPoint ~= "CENTER" or pos.x ~= 0 or pos.y ~= spec.y then
        alerts[key] = nil
        return
    end
    local frame = element.getFrame(key)
    if not MovableAlert(frame) or frame:GetName() ~= spec.name or (spec.name and _G[spec.name] ~= frame) then
        return FitAlert(key)
    end
    -- The Unlock pass also snaps the anonymous arrow and bobber after
    -- initial placement. Permit half a physical pixel on verified defaults.
    local pixel = eui.PP and eui.PP.perfect
    local tolerance = PublicNumber(pixel) and pixel > 0 and pixel / Scale(UIParent) / 2 or 0
    FitAlert(key, frame, "CENTER", 0, spec.y, (rect.left+rect.right-rect.screenWidth)/2,
        (rect.bottom+rect.top-rect.screenHeight)/2, nil, tolerance+.01)
end

-- QoL 10.2.5 has no public handle for its lazily created warning. Identify
-- the unique anonymous overlay by its own methods, text owner and factory
-- dimensions, never by localized message text. Don't scan on every tick.
local warning, inspected, watched
local function FindWarning()
    local found
    for _, f in ipairs({UIParent:GetChildren()}) do
        if type(f) == "table" and not f:IsForbidden() and not f:IsProtected()
            and type(rawget(f, "_applySettings")) == "function" and type(rawget(f, "_show")) == "function"
            and not f:GetName() and f:GetFrameStrata() == "HIGH" and f:GetFrameLevel() == 50
            and math.abs(f:GetWidth()-400) < .01 and math.abs(f:GetHeight()-40) < .01 then
            local text = rawget(f, "_text")
            if type(text) == "table" and text.GetParent and text:GetParent() == f then
                if found then return end
                found = f
            end
        end
    end
    return found
end

local function RefreshWarning(eui, rect)
    if not watched and hooksecurefunc then
        -- ApplySettings reads this key immediately after resetting the
        -- point, before Show. Also catches repairs, previews and Y edits.
        watched = pcall(hooksecurefunc, eui, "QoLExtrasGet", function(key)
            if key == "durWarnTextSize" then
                inspected = nil
                API.CallBridgeFeature("EllesmereUI", "alerts", ns.RefreshAlerts, true)
            end
        end)
    end
    if not warning and not inspected then
        inspected = true
        warning = FindWarning()
    end
    local y = warning and (eui.QoLExtrasGet("durWarnYOffset") or 250)
    local frame = PublicNumber(y) and not eui.QoLExtrasGet("durWarnPos") and warning
    FitAlert("durability", frame, "CENTER", 0, y, (rect.left+rect.right-rect.screenWidth)/2,
        (rect.bottom+rect.top-rect.screenHeight)/2)
end

local function AlertContext()
    local eui = _G.EllesmereUI
    if not eui or InCombatLockdown() or API.IsLoggingOut() or API.IsGeometryTransitionActive()
        or API.IsInputReserved() or eui._applyingSavedPositions or eui._unlockActive
        or (eui.IsUnlockModeActive and eui:IsUnlockModeActive())
        or (eui.SpecOverrides_EditSessionActive and eui.SpecOverrides_EditSessionActive()) then return end
    local rect = API.IsEnabled() and API.GetMainhandRect
        and not API.IsControllerOwned() and API.GetMainhandRect()
    if rect and (rect.screenWidth ~= UIParent:GetWidth() or rect.screenHeight ~= UIParent:GetHeight()) then return end
    local active = rect and rect.isSpanned and Scale(UIParent)
        and not (eui.GetActiveProfileData and HasOverrides(eui.GetActiveProfileData()))
    -- Only the independent durability warning and captured rows have
    -- also been reviewed alongside Blizzard's native Gamepad interface.
    local keyboard = active and not API.IsNativeGamepadInterface() and rect
    if not reviews[ModuleVersion("EllesmereUI")] then return eui, nil, nil, keyboard end
    return eui, keyboard, active and rect, keyboard
end

-- Action Bars captures the hidden Blizzard rows on first login. The wizard
-- hides 6-8 but retains those CENTER saves, so the presence of a position
-- alone can't distinguish a captured row from one the player moved.
do
    local placed = {}
    local function CapturedY(value, top, height, pixel)
        local center = top-height/2
        if math.abs(value-center) < .001 then return true end
        -- EUI 10.2.5 SnapProfilePositions uses ppUIScale, which can differ
        -- from the spanned UIParent scale. Match a specific saved value.
        -- A one-unit range accepts deliberate seam saves such as -72.
        local savedScale = EllesmereUIDB and EllesmereUIDB.ppUIScale
        if not PublicNumber(savedScale) or savedScale <= 0 then return false end
        local unit = pixel/savedScale
        local function Matches(y)
            return math.abs(value-math.floor(y/unit+.501)*unit) < .001
        end
        if Matches(center) then return true end
        -- The first row sits directly on CENTER. Its previously snapped
        -- half-height can round inward again when changing pixel grids.
        -- Only accept that exact shorter half on the provider grid.
        return top == 0 and math.abs(value-center) <= 1 and Matches(-math.floor(height/2))
    end

    -- On the first live resize PP.perfect describes the new window while
    -- the profile can still be snapped to a previous one. Require a common
    -- physical grid confirmed by an independent fractional MainBar save.
    -- Never widen the tolerance for a single row near the default.
    local function PreviousGrid(pos, height)
        local scale = EllesmereUIDB and EllesmereUIDB.ppUIScale
        local main = pos.MainBar
        if not PublicNumber(scale) or scale <= 0 or not main or main.point ~= "CENTER"
            or main.relPoint ~= "CENTER" or not PublicNumber(main.x) or not PublicNumber(main.y)
            or main.x == math.floor(main.x) then return end
        for i=6,8 do
            local p = pos["Bar"..i]
            if not p or p.point ~= "CENTER" or p.relPoint ~= "CENTER" or p.x ~= 0
                or not PublicNumber(p.y) or math.abs(p.y+50*(i-6)+height/2) > 1 then return end
        end
        local function Integer(v) return math.abs(v-math.floor(v+.5)) < .00001 end
        -- Bounded by the pixel depth of the first half-button. Run only
        -- on a failed current-grid match, outside the frame update loop.
        for pixels=1,128 do
            local unit = -pos.Bar6.y/pixels
            if unit > 0 and Integer(768/(unit*scale)) and Integer(main.x/unit) and Integer(main.y/unit)
                and CapturedY(pos.Bar6.y,0,height,unit*scale)
                and CapturedY(pos.Bar7.y,-50,height,unit*scale)
                and CapturedY(pos.Bar8.y,-100,height,unit*scale) then return true end
        end
    end

    local function CapturedRow(eui, profile, key, i, f, original, scale)
        local entry = eui._unlockRegisteredElements[key]
        local s = profile.bars and profile.bars[key]
        local pos = profile.barPositions and profile.barPositions[key]
        if not s or s.alwaysHidden or s.barVisibility == "never" or s.enabled == false
            or s.orientation ~= "horizontal" or s.growDirection ~= "center"
            or s.overrideNumRows ~= 1 or s.overrideNumIcons ~= 12
            or not entry or entry.key ~= key or entry.folder ~= actionBars
            or not entry.isHidden or entry.isHidden(key) or ElementFrame(eui, key) ~= f
            or not Unlinked(eui, key) or f:GetParent() ~= UIParent or f:IsUserPlaced()
            or not f:IsVisible() or not pos or pos.point ~= "CENTER" or pos.relPoint ~= "CENTER"
            or pos.x ~= 0 or not PublicNumber(pos.y) or not original
            or original[1] ~= "CENTER" or original[3] ~= "CENTER" then return end

        -- Verify the native row as well as the capture. A custom Y on the
        -- seam must still win, even when the provider snaps the live frame.
        local native = _G["MultiBar"..(i-1)]
        local n = CurrentPoint(native)
        local y = -50 * (i-6)
        if not n or n[4] ~= 0 then return end
        local height
        if API.IsNativeGamepadInterface() then
            -- Forever parks MultiBar5-7 and has no Edit Mode default for
            -- them in this style. Only recognize the hidden placeholders.
            if not _G.GamepadMainActionBarFrame or n[1] ~= "TOPLEFT" or n[3] ~= "TOPLEFT"
                or n[5] ~= 0 or native:IsVisible() or native:GetParent() == UIParent
                or Scale(native) ~= scale then return end
            height = native:GetHeight()
            if not PublicNumber(height) or math.abs(height-45) > .001 then return end
        else
            -- A live resize can report -49.999996 until reload.
            if n[1] ~= "TOP" or n[3] ~= "CENTER" or math.abs(n[5]-y) > .001 then return end
            local a = EditModeManagerFrame:GetDefaultAnchor(native)
            if not a or a.point ~= "TOP" or (a.relativePoint or a.relPoint) ~= "CENTER"
                or (a.offsetX or a.x or 0) ~= 0 or (a.offsetY or a.y or 0) ~= y then return end
            local source = FrameBounds(native, scale)
            height = source and source.height
        end
        local b = FrameBounds(f, scale)
        local pixel = eui.PP and eui.PP.perfect
        if not b or not height or not PublicNumber(pixel) or pixel <= 0 or Scale(f) ~= scale
            or math.abs(b.height-height) > 1 or not (CapturedY(pos.y,y,height,pixel)
                or PreviousGrid(profile.barPositions, height)) then return end
        local snap = pixel / scale / 2 + .01
        if math.abs(original[4]) > snap or math.abs(original[5]-pos.y) > snap then return end
        return b
    end

    function ns.RefreshCapturedBars(eui, rect)
        if not ReviewedSides()
            or not EditModeManagerFrame or not EditModeManagerFrame.GetDefaultAnchor
            or not eui._unlockRegisteredElements or not eui.Lite or not eui.Lite.GetAddon then return end
        local ab = eui.Lite.GetAddon(actionBars, true)
        local profile = ab and ab.db and ab.db.profile
        if not profile then return end
        if not next(placed) then
            if not rect then return end
            local enabled
            for i=6,8 do
                local bar = profile.bars and profile.bars["Bar"..i]
                if bar and not bar.alwaysHidden and bar.barVisibility ~= "never" then enabled = true; break end
            end
            if not enabled then return end
        end
        local scale, rows, obstacles, width, height = Scale(UIParent), {}, {}, 0, 0
        for i=6,8 do
            local key = "Bar"..i
            local f = _G["EABBar_"..key]
            local old, current = placed[key], CurrentPoint(f)
            if old and (old.frame ~= f or not SameOffset(current, old.applied)) then
                placed[key], old = nil, nil
            end
            local original = old and old.original or current
            local saved = profile.barPositions and profile.barPositions[key]
            local b = rect and current and CapturedRow(eui, profile, key, i, f, original, scale)
            if b and b.width <= rect.width then
                rows[key] = {frame=f, original=original, saved=saved, y=saved.y}
                width, height = math.max(width, b.width), math.max(height, b.height)
            else
                -- Never undo a new save, link, reparent or external move.
                if not old or old.saved ~= saved or saved.x ~= 0 or saved.y ~= old.y
                    or not Unlinked(eui,key) or f:GetParent() ~= UIParent or f:IsUserPlaced()
                    or API.UpdateBridgePoint("EllesmereUI", "release."..key, f, old.original) then
                    placed[key] = nil
                end
                if rect and current and f:IsVisible() then obstacles[#obstacles+1] = FrameBounds(f, scale) end
            end
        end
        if not next(rows) then return end

        -- Keep all three slots in the same place when another row hides.
        -- A straight horizontal translation can put the third row over
        -- both portraits. Reserve the target's space even without a target.
        local group = {width=width, height=100+height+2}
        local left = (rect.left+rect.right-width)/2
        local top = (rect.top+rect.bottom)/2
        for _,name in ipairs({"EllesmereUIUnitFrames_Player","EllesmereUIUnitFrames_Target",
            "EABBar_MainBar","EABBar_Bar2","EABBar_Bar3","EABBar_StanceBar","EABBar_PetBar"}) do
            local b = FrameBounds(_G[name], scale)
            if b then
                obstacles[#obstacles+1] = b
                if (name == "EllesmereUIUnitFrames_Player" or name == "EllesmereUIUnitFrames_Target")
                    and Overlaps(left, top-group.height, group, b) then
                    top = math.min(top, b.bottom-frameClearance)
                end
            end
        end
        if group.height > rect.height then return end
        -- The native stack reserves space even when no buff icons are lit.
        -- On Forever the Main Hand timer can sit across the third row.
        -- Prefer the upper edge to covering the character or splitting the
        -- rows across a timer. Leave both Blizzard and custom frames alone.
        for _,name in ipairs({"BottomManagedFrameContainer","SwingTimerMainHandFrame",
            "SwingTimerOffHandFrame","EssentialCooldownViewer","BuffIconCooldownViewer"}) do
            local f = _G[name]
            local b = FrameBounds(f, scale)
            if b and f:IsVisible() then obstacles[#obstacles+1] = b end
        end
        local native = API.IsNativeGamepadInterface()
        if native then
            for _,name in ipairs({"GamepadMainActionBarFrame","GamepadReticle","ChatFrame1"}) do
                local f = _G[name]
                local b = FrameBounds(f, scale)
                if b and f:IsVisible() then obstacles[#obstacles+1] = b end
            end
        end
        local bottom = top-group.height
        if native or bottom < rect.bottom or not ClearsObstacles(left, bottom, group, obstacles, {}) then
            bottom = math.max(rect.bottom,rect.top-frameClearance-group.height)
        end
        local x,y = ClearPosition(left, bottom, group, rect, obstacles, {})
        local dx,dy = x+width/2-rect.screenWidth/2, y+group.height-1-rect.screenHeight/2
        for key,row in pairs(rows) do
            local p = row.original
            row.applied = {p[1],p[2],p[3],p[4]+dx,p[5]+dy}
            if SameOffset(CurrentPoint(row.frame),row.applied)
                or API.UpdateBridgePoint("EllesmereUI","fit."..key,row.frame,row.applied) then
                placed[key] = row
            end
        end
    end
end

-- Action Bars owns these two holders only when its replacement is selected.
-- Its "ExtraActionButton" is explicitly removed on Forever. EncounterBar
-- belongs to Edit Mode, and neither has a holder to move here.
local function RefreshProgress(eui, rect, key, y)
    local el = eui._unlockRegisteredElements and eui._unlockRegisteredElements[key]
    if not el or el.key ~= key or el.folder ~= actionBars or type(el.loadPosition) ~= "function"
        or not ReviewedSides() then
        return FitAlert(key)
    end
    local provider = eui.Lite and eui.Lite.GetAddon and eui.Lite.GetAddon(actionBars, true)
    local profile = provider and provider.db and provider.db.profile
    if not profile or type(profile.barPositions) ~= "table" then return FitAlert(key) end
    if profile.barPositions[key] or el.loadPosition(key) or not Unlinked(eui, key) then
        alerts[key] = nil
        return
    end
    if not rect or profile.useBlizzardDataBars ~= false then return FitAlert(key) end
    local frame = _G["EllesmereEAB_"..key]
    if not frame or frame ~= ElementFrame(eui, key) then return FitAlert(key) end
    FitAlert(key, frame, "TOP", 0, y, (rect.left+rect.right-rect.screenWidth)/2, rect.top-rect.screenHeight)
end

-- Listen only to the provider's presentation callbacks. No child search,
-- message inspection or keyboard handler is needed to identify these frames.
local levelToast, copyDialog, copyDimmer
local watchedArrival, watchedStay, watchedChat
local function PlaceLevel(eui, rect)
    if not rect or not levelToast then return FitAlert("levelUp") end
    local y = eui.PP.Scale(-284)
    if PublicNumber(y) then
        FitAlert("levelUp", levelToast, "BOTTOM", 0, y, (rect.left+rect.right-rect.screenWidth)/2,
            rect.top-rect.screenHeight, nil, .01, "TOP")
    end
end

local function ShowLevel(frame)
    local eui, rect = AlertContext()
    if not rect or not Reviewed("quality",quality) or not MovableAlert(frame)
        or frame:GetName() or frame:GetFrameStrata() ~= "FULLSCREEN_DIALOG"
        or math.abs(frame:GetWidth()-640) > .01 then return end
    levelToast = frame
    PlaceLevel(eui, rect)
end

local function RefreshLevel(eui, rect)
    if rect and not (watchedArrival and watchedStay) and hooksecurefunc
        and type(eui._previewLevelUpToast) == "function" and eui.Motion and eui.Motion.Toast
        and eui.PP and eui.PP.Scale and not (EllesmereUIDB and EllesmereUIDB.levelUpToast == false) then
        -- Toast() returns the same motion table even with animations off.
        local motion = eui.Motion.Toast()
        if not watchedArrival and motion and type(motion.Arrive) == "function" then
            hooksecurefunc(motion, "Arrive", function(f, kind)
                if kind == "toast" then API.CallBridgeFeature("EllesmereUI", "alert.levelUp", ShowLevel, f) end
            end)
            watchedArrival = true
        end
        if not watchedStay and motion and type(motion.Stay) == "function" then
            hooksecurefunc(motion, "Stay", function(f)
                if f and f == levelToast then API.CallBridgeFeature("EllesmereUI", "alert.levelUp", ShowLevel, f) end
            end)
            watchedStay = true
        end
    end
    PlaceLevel(eui, rect)
end

local function PlaceCopy(rect)
    if not rect or not copyDialog then return FitAlert("copyChat") end
    FitAlert("copyChat", copyDialog, "CENTER", 0, 60, (rect.left+rect.right-rect.screenWidth)/2,
        (rect.bottom+rect.top-rect.screenHeight)/2, nil, .01, "CENTER", copyDimmer)
end

local function ShowCopy(dimmer)
    local dialog = dimmer and dimmer._popup
    if not dialog or dialog._dimmer ~= dimmer or not dialog._textBox or not dialog._editBox then return end
    local _, rect = AlertContext()
    if not rect or not Reviewed("chat",chat) or not MovableAlert(dialog, dimmer)
        or dialog:GetName() or dialog:GetFrameStrata() ~= "FULLSCREEN_DIALOG"
        or math.abs(dialog:GetWidth()-520) > .01 or math.abs(dialog:GetHeight()-340) > .01 then return end
    copyDialog, copyDimmer = dialog, dimmer
    PlaceCopy(rect)
end

local function RefreshCopy(eui, rect)
    local mod = eui._ModuleNS and eui._ModuleNS[chat]
    local host = mod and mod.ECHAT
    if rect and host and host ~= watchedChat and hooksecurefunc and type(host.HostPopup) == "function" then
        hooksecurefunc(host, "HostPopup", function(f)
            API.CallBridgeFeature("EllesmereUI", "alert.copyChat", ShowCopy, f)
        end)
        watchedChat = host
    end
    PlaceCopy(rect)
end

function ns.RefreshAlerts(warningOnly)
    local eui, rect, independent, visual = AlertContext()
    if not eui then return end
    local active = rect
    local qol = active and Reviewed("quality",quality)
    if independent and Reviewed("quality",quality) and type(eui.QoLExtrasGet) == "function"
        and type(eui._durWarnPreviewShown) == "function" then
        API.CallBridgeFeature("EllesmereUI", "alert.durability", RefreshWarning, eui, independent)
    else
        API.CallBridgeFeature("EllesmereUI", "alert.durability", FitAlert, "durability")
    end
    if warningOnly then return end
    if levelToast or (qol and eui._previewLevelUpToast) then
        API.CallBridgeFeature("EllesmereUI", "alert.levelUp", RefreshLevel, eui, qol and rect)
    end
    if copyDialog or (rect and eui._ModuleNS and eui._ModuleNS[chat]) then
        API.CallBridgeFeature("EllesmereUI", "alert.copyChat", RefreshCopy, eui, rect and Reviewed("chat",chat) and rect)
    end
    local forever = active and Reviewed("essentials",essentials)
    if forever and eui._LootFeed then
        API.CallBridgeFeature("EllesmereUI", "alert.lootFeed", RefreshFeed, eui, rect)
    else
        API.CallBridgeFeature("EllesmereUI", "alert.lootFeed", FitAlert, "lootFeed")
    end
    if IsMouseButtonDown and (IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton")
        or IsMouseButtonDown("MiddleButton")) then return end
    local elements = eui._unlockRegisteredElements
    if elements and (elements.Bar6 or elements.Bar7 or elements.Bar8) then
        API.CallBridgeFeature("EllesmereUI", "capturedBars", ns.RefreshCapturedBars, eui, independent)
    end
    if alerts.XPBar or (rect and elements and elements.XPBar) then
        API.CallBridgeFeature("EllesmereUI", "alert.XPBar", RefreshProgress, eui, rect, "XPBar", -100)
    end
    if alerts.RepBar or (rect and elements and elements.RepBar) then
        API.CallBridgeFeature("EllesmereUI", "alert.RepBar", RefreshProgress, eui, rect, "RepBar", -84)
    end
    for _, spec in ipairs(optionalAlerts) do
        local target = (spec.name and visual) or (((spec.folder == essentials and forever) or (spec.folder == quality and qol)) and rect)
        if alerts[spec.key] or (target and eui._unlockRegisteredElements and eui._unlockRegisteredElements[spec.key]) then
            API.CallBridgeFeature("EllesmereUI", "alert."..spec.key, RefreshOptional, eui, target, spec)
        end
    end
end

-- These defaults can exist before the first display refresh, even when
-- neither Unit Frames nor the main action bar is loaded. Recheck after
-- the provider finishes replaying positions and registers its data bars.
function ns.BeginAlerts(eui)
    if not reviews[ModuleVersion("EllesmereUI")] then return end
    local busy
    local function refresh()
        if busy or _G.EllesmereUI ~= eui or not API.IsEnabled() then return end
        busy = true
        API.CallBridgeFeature("EllesmereUI", "alerts", ns.RefreshAlerts)
        busy = false
    end
    if hooksecurefunc and type(eui._EnsureFallbackWatchers) == "function" then
        pcall(hooksecurefunc, eui, "_EnsureFallbackWatchers", refresh)
    end
    if hooksecurefunc and type(eui.RegisterUnlockElements) == "function" then
        pcall(hooksecurefunc, eui, "RegisterUnlockElements", function(owner, elements, folder)
            if owner ~= eui or folder ~= actionBars or type(elements) ~= "table" then return end
            for _, el in ipairs(elements) do
                if type(el) == "table" and (el.key == "XPBar" or el.key == "RepBar") then
                    refresh()
                    return
                end
            end
        end)
    end
    refresh()
    if C_Timer and C_Timer.After then C_Timer.After(0, refresh) end
end

-- A tall workspace chat can cover both the tracker and the bag buttons
-- when the game is restored to a single monitor.
function ns.RestoredChatObstacles()
    if not ClassicPlayerOverlap() or not ReviewedModule("EllesmereUIQuestTracker") then return end
    local eui = _G.EllesmereUI
    if eui._unlockRegisteredElements.ECHAT_MainChat and ReviewedModule(chat)
        and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(chat) then return end
    if _G.EUI_CustomQuestTracker and ElementFrame(eui,"EQT_Tracker") == _G.EUI_CustomQuestTracker then
        return _G.EUI_CustomQuestTracker, _G.BagsBar, _G.EllesmereUIUnitFrames_Player
    end
end
ns.ReviewedModule = ReviewedModule
function ns.ReviewedReplay()
    return ReviewedModule("EllesmereUI") or (ReviewedHUD() and ModuleVersion("EllesmereUI") == "10.2.7")
end
ns.ReviewedHUD = ReviewedHUD
ns.RefreshRecovery = RefreshRecovery
Transfer.id = "EllesmereUI"
Transfer.addon = "EllesmereUI"
Transfer.reloadPopup = "OFFHAND_ELLESMERE_HUD_RELOAD"
Transfer.copyDirection = "ellesmere"
Transfer.text = ns.transferText

-- The EllesmereUI files share one bridge object (the namespace's bridge).
local bridge = ns.bridge or { contract = API.BRIDGE_CONTRACT }
ns.bridge = bridge

if API.RegisterHUDTransfer(Transfer) then
    ns.Transfer = Transfer
    bridge.slashCommands = {
        ellesmere = function(arg) Transfer:Run(strtrim(arg or "")) end,
    }
    API.RegisterBridge("EllesmereUI", bridge)
end
