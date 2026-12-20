--[[
    Offhand: Multi-Monitor Setup Addon
    Core/Mainhand.lua: Safe frame gathering and Mainhand event coordination
--]]

local _, Offhand = ...

local Mainhand = assert(Offhand.Mainhand, "Offhand Mainhand geometry must load before Mainhand")
local Geometry = assert(
    Offhand.MainhandGeometry,
    "Offhand Mainhand geometry must load before Mainhand"
)
local IsPlayerCombatRestricted = Geometry.IsPlayerCombatRestricted
local CurrentRect = Geometry.GetCurrentRect

local editModeNames = {
    MainMenuBar = true, MainActionBar = true, StatusTrackingBarManager = true,
    MainMenuExpBar = true, MultiBarBottomLeft = true, MultiBarBottomRight = true,
    MultiBarLeft = true, MultiBarRight = true, StanceBar = true,
    PetActionBar = true, PossessActionBar = true, MinimapCluster = true,
    PlayerFrame = true, TargetFrame = true, FocusFrame = true, PetFrame = true,
    BossTargetFrameContainer = true, PartyFrame = true,
    PartyMemberFrame1 = true, CompactPartyFrame = true,
    CompactRaidFrameContainer = true, BuffFrame = true, BuffCluster = true,
    CastingBarFrame = true, PlayerCastingBarFrame = true,
    ExtraAbilityContainer = true, ExtraActionBarFrame = true, ZoneAbilityFrame = true,
    EncounterBar = true, UIWidgetPowerBarContainerFrame = true, LossOfControlFrame = true,
    MainMenuBarVehicleLeaveButton = true, VehicleExitButton = true,
    TotemFrame = true, MultiCastActionBarFrame = true, PersonalResourceDisplayFrame = true,
    DurabilityFrame = true, DamageMeter = true,
    CastingBarFrame = true, PlayerCastingBarFrame = true,
    EssentialCooldownViewer = true, UtilityCooldownViewer = true,
    BuffIconCooldownViewer = true, BottomManagedFrameContainer = true,
}

local function IsEditModeOwned(frame, name)
    if frame and frame.isManagedFrame == true then return true end
    return type(name) == "string" and (editModeNames[name]
        or name:match("^EditMode")
        or name:match("CooldownViewer")
        or name:match("ManagedFrameContainer")
        or name:match("^PartyMemberFrame")
        or name:match("^CompactPartyFrame")
        or name:match("^CompactRaidFrame")) or false
end

local function SafeGatherCandidate(frame)
    if not frame or frame == UIParent or frame == WorldFrame or Geometry.IsAnchor(frame)
        or frame == Offhand.canvas then return false end
    if frame.IsForbidden and frame:IsForbidden() then return false end
    if frame.IsProtected and frame:IsProtected() then return false end
    if not frame.IsShown or not frame:IsShown() then return false end
    if not frame.IsMovable or not frame:IsMovable() then return false end
    if frame.IsObjectType and frame:IsObjectType("GameTooltip") then return false end
    local name = frame.GetName and frame:GetName() or nil
    if IsEditModeOwned(frame, name) then return false end
    return true
end

local function Clamp(value, low, high)
    if high < low then return (low + high) / 2 end
    return math.max(low, math.min(value, high))
end

function Mainhand:GatherSafeUI()
    if IsPlayerCombatRestricted() then return false, "combat", 0, 0 end
    if Offhand.Canvas and Offhand.Canvas.GatherSafeUIToMainhand then
        return Offhand.Canvas:GatherSafeUIToMainhand()
    end
    -- Canvas consumes live viewport metrics. The fallback must do the same:
    -- the anchor rectangle may still contain its pre-topology value just after
    -- /reload even though Companion geometry is already active.
    local rect = CurrentRect()
    if not rect.isSpanned then return false, "span", 0, 0 end
    local parentScale = UIParent:GetEffectiveScale() or 1
    local candidates = {}
    for name in pairs(UIPanelWindows or {}) do
        if _G[name] then candidates[_G[name]] = true end
    end
    if UIParent.GetChildren then
        for _, child in ipairs({ UIParent:GetChildren() }) do candidates[child] = true end
    end

    local moved, skipped = 0, 0
    for frame in pairs(candidates) do
        local eligible = false
        local ok = pcall(function() eligible = SafeGatherCandidate(frame) end)
        if not ok or not eligible then
            skipped = skipped + 1
        else
            local placed = pcall(function()
                local scale = frame:GetEffectiveScale()
                local left, right = frame:GetLeft(), frame:GetRight()
                local bottom, top = frame:GetBottom(), frame:GetTop()
                if not scale or scale <= 0 or not left or not right or not bottom or not top then return end
                local factor = scale / parentScale
                left, right = left * factor, right * factor
                bottom, top = bottom * factor, top * factor
                if left >= rect.left and right <= rect.right
                    and bottom >= rect.bottom and top <= rect.top then return end
                local width, height = right - left, top - bottom
                local cx = Clamp((left + right) / 2,
                    rect.left + width / 2 + 8, rect.right - width / 2 - 8)
                local cy = Clamp((bottom + top) / 2,
                    rect.bottom + height / 2 + 8, rect.top - height / 2 - 8)
                frame:ClearAllPoints()
                frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx / factor, cy / factor)
                moved = moved + 1
            end)
            if not placed then skipped = skipped + 1 end
        end
    end
    return true, nil, moved, skipped
end


-- Forever docks its party tools to UIParent again on every fold/unfold,
-- including through gamepad bindings. Clip the folded body at the game edge
-- just as the physical screen clips it in an ordinary single-window layout.
local partyDockClip, hookedManager, clipX, clipY, clipCustom
local function NativePartyDock(frame)
    if not frame or (frame.IsForbidden and frame:IsForbidden()) then return false end
    local parent = frame:GetParent()
    if parent ~= UIParent and parent ~= partyDockClip then return false end
    local point, relative, corner, x, y = frame:GetPoint(1)
    return frame:GetNumPoints() == 1 and point == "TOPLEFT" and corner == point
        and (relative == UIParent or relative == partyDockClip)
        and (math.abs(x) < 0.1 or math.abs(x + 200) < 0.1) and math.abs(y + 140) < 0.1
end

local function SavedLeaderToolsPosition()
    local p = Offhand.db and Offhand.db.leaderToolsPosition
    if type(p) == "table" and type(p.x) == "number" and p.x >= 0 and p.x <= 1
        and type(p.y) == "number" and p.y >= 0 and p.y <= 1 then return p end
end

local function DrawerTravel(frame, rect)
    local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return math.max(0, rect.width - frame:GetWidth() * scale),
        math.max(0, rect.height - frame:GetHeight() * scale), 140 * scale
end

local function UpdatePartyDock()
    local frame = _G.CompactRaidFrameManager
    local position = SavedLeaderToolsPosition()
    if not Offhand.isForever and not (Offhand.isRetail and (position or partyDockClip)) then return end
    if not frame or not hooksecurefunc or (frame.IsForbidden and frame:IsForbidden()) then return end
    local parent = frame:GetParent()
    if parent ~= UIParent and parent ~= partyDockClip then return end
    local locked = InCombatLockdown and InCombatLockdown()
    if locked and (position or clipCustom or not Offhand.isForever or parent ~= partyDockClip or frame:IsProtected()) then return end
    if hookedManager ~= frame then
        hookedManager = frame
        hooksecurefunc(frame, "SetPoint", function(_, _, relative)
            if relative ~= partyDockClip then UpdatePartyDock() end
        end)
        -- The available travel changes when Blizzard lays out a different set of group controls.
        if frame.SetHeight then
            hooksecurefunc(frame, "SetHeight", function()
                if SavedLeaderToolsPosition() then UpdatePartyDock() end
            end)
        end
    end
    local point, relative, corner, x, y = frame:GetPoint(1)
    local rect = Mainhand:GetRect()
    if not NativePartyDock(frame) or not rect.isSpanned or (not Offhand.isForever and not position) then
        if not locked and partyDockClip and parent == partyDockClip then
            frame:SetParent(UIParent)
            if relative == partyDockClip then frame:SetPoint(point, UIParent, corner, x, y) end
        end
        return
    end

    if not partyDockClip then
        partyDockClip = CreateFrame("Frame", nil, UIParent)
        -- Edit Mode's party and raid selection overlays can intercept both arrows.
        partyDockClip:SetFrameStrata("DIALOG")
        partyDockClip:EnableMouse(false)
        partyDockClip:SetClipsChildren(true)
    end
    local dx, dy = 0, 0
    if position then
        local travelX, travelY, nativeInset = DrawerTravel(frame, rect)
        dx, dy = position.x * travelX, nativeInset - position.y * travelY
    end
    if not locked and (dx ~= clipX or dy ~= clipY) then
        local anchor = Mainhand:CreateAnchor()
        partyDockClip:ClearAllPoints()
        if dx == 0 and dy == 0 then
            partyDockClip:SetAllPoints(anchor)
        else
            -- Move the clipping edge along with the tab so the folded body stays hidden.
            partyDockClip:SetPoint("TOPLEFT", anchor, "TOPLEFT", dx, dy)
            partyDockClip:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT")
        end
        clipX, clipY = dx, dy
    end
    clipCustom = position ~= nil
    if parent ~= partyDockClip then frame:SetParent(partyDockClip) end
    if relative ~= partyDockClip then frame:SetPoint(point, partyDockClip, corner, x, y) end
end

Mainhand.RefreshLeaderTools = UpdatePartyDock

function Mainhand:GetLeaderToolsPlacement()
    if InCombatLockdown() then return nil, "LEADER_TOOLS_COMBAT" end
    local rect = self:GetRect()
    if not rect.isSpanned then return nil, "LEADER_TOOLS_SPAN" end
    local frame = _G.CompactRaidFrameManager
    if not NativePartyDock(frame) then return nil, "LEADER_TOOLS_OWNER" end
    local travelX, travelY, inset = DrawerTravel(frame, rect)
    local p = SavedLeaderToolsPosition()
    return {
        left = rect.left, top = rect.top, travelX = travelX, travelY = travelY,
        x = p and p.x * travelX or 0, y = p and p.y * travelY or math.min(inset, travelY),
    }
end

function Mainhand:PlaceLeaderTools(left, top)
    local area, reason = self:GetLeaderToolsPlacement()
    if not area then return false, reason end
    Offhand.db.leaderToolsPosition = {
        x = area.travelX > 0 and Clamp((left - area.left) / area.travelX, 0, 1) or 0,
        y = area.travelY > 0 and Clamp((area.top - top) / area.travelY, 0, 1) or 0,
    }
    UpdatePartyDock()
    return true
end

function Mainhand:ResetLeaderTools()
    Offhand.db.leaderToolsPosition = {}
    UpdatePartyDock()
end

if Offhand.API and Offhand.API.RegisterGeometryCallback then
    Offhand.API.RegisterGeometryCallback("partyDock", UpdatePartyDock)
end

local events = CreateFrame and CreateFrame("Frame") or nil
if events then
    if Offhand.isForever then events:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED") end
    for _, event in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "DISPLAY_SIZE_CHANGED",
        "UI_SCALE_CHANGED", "PLAYER_REGEN_ENABLED" }) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function(_, event, arg1)
        -- The user can select Modern without resizing the window. Its
        -- single-screen points need the same review as a span transition.
        if event == "EDIT_MODE_LAYOUTS_UPDATED" then
            if Offhand.db and not Offhand._loggingOut and Mainhand.RefreshModernRoots then
                Mainhand:RefreshModernRoots()
            end
            return
        end
        Mainhand:Update(event)
        if event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_REGEN_ENABLED"
            or (event == "ADDON_LOADED" and arg1 == "Blizzard_CompactRaidFrames") then
            UpdatePartyDock()
        end
        if event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
            Mainhand:EnableForeverGamepadMainMenuAdapter()
        end
        if event == "PLAYER_ENTERING_WORLD" and C_Timer and C_Timer.After then
            C_Timer.After(0, function() Mainhand:Update("settled") end)
        end
    end)
end
