--[[
    Offhand: Multi-Monitor Setup Addon
    Bridges/EllesmereUI/Windows.lua: built-in bridge for EllesmereUI's
    presentation windows, Unlock Mode toolbar, chat bubble ownership and
    onboarding advice

    This is the former EllesmereUI window fitting of Core/PopupBounds.lua, the
    chat bubble ownership probe of Core/ChatBubbles.lua and the profile backup
    advice of UI/Onboarding.lua, moved behind the bridge contract; their
    behaviour is unchanged. Offhand's options metrics, client and locale text
    are read through Offhand.API only.

    Core calls InitializePopupWindows() once where PopupBounds created the 0.2 s
    ticker; like the core module the ticker starts only on Forever and only when
    EllesmereUI exists at that moment. OwnsFeature("chatBubbles") answers the
    chat bubble replacement decision, and GetSetupNotes("before-span") the
    onboarding span step. Registered on every client, like the checks it
    replaces.

    The same ticker, while Unlock Mode is open, post-hooks each mover's click
    and its cog button's click. When either leaves the mover's cog menu open,
    the menu's "Center on Screen" item (found by its translated label, only when
    exactly one item has it) gets one OnClick post-hook: while Offhand is
    enabled and spanned and outside combat, an element EllesmereUI's own action
    left on UIParent's horizontal centre gets one further EllesmereUI nudge onto
    the game rectangle's horizontal centre. The cog step buttons and arrow keys
    use the same nudge function, which is never wrapped.

    Refresh() (every core refresh, the Forever tick included) and a geometry
    callback run a shared-helper anchor fitter over the DataBars bars
    (EllesmereUIDataBarsBar<id> for the ids in DataBars' profile): a bar at the
    vendor's no-saved-position default (UIParent CENTER 0,0) is shown at the game
    rectangle's centre while spanned and returned to that default afterwards.
--]]

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or API.BRIDGE_CONTRACT ~= 1 or type(API.RegisterBridge) ~= "function"
    or type(API.IsForeverClient) ~= "function" or type(API.GetOptionsMetrics) ~= "function"
    or type(API.GetBridgeNamespace) ~= "function" then return end

local Windows = {}

local function Positionable(frame)
    if not frame or not frame.GetLeft or not frame.GetRight
        or not frame.GetTop or not frame.GetBottom or not frame.GetEffectiveScale
        or not frame.ClearAllPoints or not frame.SetPoint then return false end
    if frame.IsForbidden and frame:IsForbidden() then return false end
    return true
end

local function Accessible(frame)
    if not Positionable(frame) then return false end
    if frame.IsShown and not frame:IsShown() then return false end
    return true
end

local function PublicNumber(value)
    -- Retail may expose secret coordinates even outside combat (for example
    -- encounter-warning previews in Edit Mode). Never compare or calculate
    -- with these values; leave their tooltip placement to Blizzard.
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, value)
        if not ok or secret then return false end
    end
    return type(value) == "number" and value == value
        and value > -math.huge and value < math.huge
end

local function FrameBounds(frame)
    if not Accessible(frame) then return nil end
    local uiScale = 1
    if UIParent and UIParent.GetEffectiveScale then uiScale = UIParent:GetEffectiveScale() end
    local frameScale = frame:GetEffectiveScale()
    if not PublicNumber(uiScale) or not PublicNumber(frameScale)
        or uiScale <= 0 or frameScale <= 0 then return nil end
    local left, right = frame:GetLeft(), frame:GetRight()
    local top, bottom = frame:GetTop(), frame:GetBottom()
    if not PublicNumber(left) or not PublicNumber(right)
        or not PublicNumber(top) or not PublicNumber(bottom) then return nil end
    local toUI = frameScale / uiScale
    return left * toUI, right * toUI, top * toUI, bottom * toUI, uiScale, frameScale
end

-- These are EllesmereUI presentation roots. Its HUD, movers, dimmers and
-- input handlers keep their own layout. The full UIParent can include space
-- with no physical display, so fit these windows once per presentation.
local ellesmereWindows = {
    "EllesmereUIFrame", "EUIFirstInstallPopup", "EUIStyleChoicePopup", "EUISetupWizardPopup",
    "EUIConfirmPopup", "EUIInfoPopup", "EUIInputPopup",
}
local ellesmerePlacement = setmetatable({}, { __mode = "k" })
local unlockToolbar
local unlockPlacement

local function Fits(left, right, top, bottom, minLeft, maxRight, maxTop, minBottom)
    return left >= minLeft and right <= maxRight and top <= maxTop and bottom >= minBottom
end

local function SetWindowPoint(frame, name, point, before, scale)
    if scale ~= before then frame:SetScale(scale) end
    if API.PlaceBridgeWindow("EllesmereUI", name, frame, point) then return true end
    if scale ~= before and frame:GetScale() == scale then frame:SetScale(before) end
    return false
end

local function OwnsEllesmerePlacement(frame, placement)
    if not placement.original or frame:GetNumPoints() ~= 1
        or frame:GetScale() ~= placement.scale then return false end
    local point, relative, relativePoint, x, y = frame:GetPoint(1)
    local applied = placement.applied
    return point == applied[1] and relative == applied[2] and relativePoint == applied[3]
        and PublicNumber(x) and PublicNumber(y)
        and math.abs(x - applied[4]) < 0.01 and math.abs(y - applied[5]) < 0.01
end

local function RestoreEllesmereWindow(frame, placement)
    if OwnsEllesmerePlacement(frame, placement) then
        return SetWindowPoint(frame, "restore." .. placement.name, placement.original,
            placement.scale, placement.originalScale)
    end
    return true
end

local function GetUnlockToolbar(overlay)
    if unlockToolbar and unlockToolbar:GetParent() == overlay then return unlockToolbar end
    local getAnchor = _G.EllesmereUI.GetUnlockModeTopBarAnchor
    if type(getAnchor) ~= "function" then return end
    local hoverZone = getAnchor(_G.EllesmereUI)
    if not hoverZone or hoverZone:GetParent() ~= overlay then return end
    for _, child in ipairs({overlay:GetChildren()}) do
        if child._hoverZone == hoverZone then
            unlockToolbar = child
            return child
        end
    end
end

local function RefreshEllesmereUnlockToolbar(metrics)
    local overlay = _G.EllesmereUnlockMode
    if not overlay then return end
    local frame = overlay:IsVisible() and GetUnlockToolbar(overlay) or unlockToolbar
    if not frame or frame:IsForbidden() or frame:IsProtected() then return end
    if not metrics or not frame:IsVisible() then
        if unlockPlacement and not RestoreEllesmereWindow(frame, unlockPlacement) then return end
        unlockPlacement = nil
        return
    end
    -- Window/UI scale and topology can settle after the first span callback.
    -- Ownership alone does not mean that the old physical target still fits.
    local geometry = { UIParent:GetWidth(), UIParent:GetHeight(), UIParent:GetEffectiveScale(),
        metrics.gameLeft, metrics.gameRight, metrics.gameBottom, metrics.gameTop,
        metrics.workspaceLeft, metrics.workspaceRight, metrics.workspaceBottom, metrics.workspaceTop,
        frame:GetWidth(), frame:GetHeight() }
    for index = 1, 13 do if not PublicNumber(geometry[index]) then return end end
    if unlockPlacement and OwnsEllesmerePlacement(frame, unlockPlacement) then
        local same = unlockPlacement.geometry ~= nil
        for index = 1, 13 do
            if not same or math.abs(geometry[index] - unlockPlacement.geometry[index]) > 0.01 then
                same = false
                break
            end
        end
        if same then return end
        -- Refit from the vendor's original size, never from our shrunken size.
        if not RestoreEllesmereWindow(frame, unlockPlacement) then return end
    end
    unlockPlacement = nil

    -- Wait for EllesmereUI to finish sliding the banner in or resizing it.
    -- Its hover handler uses the real UIParent top, so keep the banner flush
    -- with that edge and choose a physical display that reaches it.
    if frame:GetNumPoints() ~= 1 then return end
    local point, relative, relativePoint, x, y = frame:GetPoint(1)
    if point ~= "TOP" or relative ~= UIParent or relativePoint ~= "TOP"
        or not PublicNumber(x) or not PublicNumber(y) or x ~= 0 or y ~= 0 then return end
    local left, right, top, bottom, uiScale, frameScale = FrameBounds(frame)
    if not left or right <= left or top <= bottom then return end
    if Fits(left, right, top, bottom, metrics.gameLeft, metrics.gameRight, metrics.gameTop, metrics.gameBottom)
        or Fits(left, right, top, bottom, metrics.workspaceLeft, metrics.workspaceRight,
            metrics.workspaceTop, metrics.workspaceBottom) then return end

    local screenWidth, screenHeight = UIParent:GetWidth(), UIParent:GetHeight()
    local minLeft, maxRight, minBottom
    if math.abs(metrics.gameTop - screenHeight) < 1 then
        minLeft, maxRight, minBottom = metrics.gameLeft, metrics.gameRight, metrics.gameBottom
    elseif math.abs(metrics.workspaceTop - screenHeight) < 1 then
        minLeft, maxRight, minBottom = metrics.workspaceLeft, metrics.workspaceRight, metrics.workspaceBottom
    else
        return
    end
    local scale = frame:GetScale()
    local ratio = math.min(1, (maxRight - minLeft - 8) / (right - left),
        (screenHeight - minBottom) / (top - bottom))
    if ratio <= 0 or not PublicNumber(scale) or scale <= 0 then return end
    local offset = ((minLeft + maxRight - screenWidth) / 2) * uiScale / (frameScale * ratio)
    local applied = {"TOP", UIParent, "TOP", offset, 0}
    if not SetWindowPoint(frame, "toolbar", applied, scale, scale * ratio) then return end
    unlockPlacement = {
        name = "toolbar",
        original = {point, relative, relativePoint, x, y},
        originalScale = scale, scale = frame:GetScale(), applied = applied, geometry = geometry,
    }
end

-- Unlock Mode's cog menu action "Center on Screen" puts an element on the
-- horizontal centre of UIParent, the seam of a side-by-side span. EllesmereUI
-- rebuilds the menu (an anonymous child of EllesmereUnlockMode anchored below
-- the mover's cog button) on every open, so its item is looked up each time the
-- menu opens. The further move goes through EllesmereUI's own nudge, which keeps
-- its stored and pending position and its readout, and follows its rules for
-- elements linked to another element.
local CENTER_LABEL = "Center on Screen"
local cogMovers = setmetatable({}, { __mode = "k" })
local cogMenus = setmetatable({}, { __mode = "k" })
local centerItems = setmetatable({}, { __mode = "k" })
local unlockChildCount

-- The mover is attached to its element's frame; a detached mover sits on
-- UIParent and its registered element names the frame.
local function ElementFrame(eui, mover)
    local _, relative = mover:GetPoint(1)
    if relative and relative ~= UIParent then return relative end
    local elements = eui._unlockRegisteredElements
    local element = type(elements) == "table" and elements[mover._barKey]
    if type(element) == "table" and type(element.getFrame) == "function" then
        local ok, frame = pcall(element.getFrame, mover._barKey)
        if ok then return frame end
    end
end

local function CenterOnGame(mover)
    if InCombatLockdown and InCombatLockdown() then return end
    local eui = _G.EllesmereUI
    local nudge = eui and eui._unlockNudge
    local pp = eui and eui.PP
    if type(nudge) ~= "function" or type(pp) ~= "table" or type(pp.ToPixels) ~= "function"
        or type(pp.FromPixels) ~= "function" or type(API.GetGameRect) ~= "function" then return end
    local ok, rect = pcall(API.GetGameRect)
    if not ok or type(rect) ~= "table" or not rect.isSpanned then return end
    local width = UIParent:GetWidth()
    if not PublicNumber(rect.left) or not PublicNumber(rect.right) or not PublicNumber(width)
        or rect.right <= rect.left then return end
    local pixels = pp.ToPixels((rect.left + rect.right) / 2 - width / 2)
    if not PublicNumber(pixels) or pixels == 0 then return end
    -- The vendor action stops early without a rectangle to read; move only an
    -- element it left on UIParent's horizontal centre (within one pixel: an
    -- odd-width element rests on a half pixel).
    local frame = ElementFrame(eui, mover)
    if not frame or not frame.GetLeft or not frame.GetRight or not frame.GetEffectiveScale then return end
    local left, right = frame:GetLeft(), frame:GetRight()
    local scale, uiScale = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if not PublicNumber(left) or not PublicNumber(right) or not PublicNumber(scale)
        or not PublicNumber(uiScale) or uiScale <= 0 then return end
    local pixel = PublicNumber(pp.mult) and pp.mult > 0 and pp.mult or 1
    if math.abs((left + right) / 2 * scale / uiScale - width / 2) > pixel + 0.01 then return end
    nudge(pp.FromPixels(pixels), 0, mover, true)
    if type(mover.ReanchorToBar) == "function" then mover:ReanchorToBar() end
end

local function FindCogMenu(mover, overlay)
    local button = mover._cogBtn
    local menu = cogMenus[mover]
    if menu and select(2, menu:GetPoint(1)) == button then return menu end
    for _, child in ipairs({overlay:GetChildren()}) do
        if child ~= mover and child ~= button and child.GetNumPoints and child:GetNumPoints() == 1 then
            local point, relative, relativePoint = child:GetPoint(1)
            if relative == button and point == "TOPLEFT" and relativePoint == "BOTTOMLEFT" then
                cogMenus[mover] = child
                return child
            end
        end
    end
end

local function FindCenterItem(menu)
    local label = CENTER_LABEL
    if type(_G.EllesmereUI.L) == "function" then
        local ok, text = pcall(_G.EllesmereUI.L, CENTER_LABEL)
        if ok and type(text) == "string" then label = text end
    end
    local found
    for _, child in ipairs({menu:GetChildren()}) do
        if child.GetObjectType and child:GetObjectType() == "Button" and child.GetRegions then
            for _, region in ipairs({child:GetRegions()}) do
                if region.GetObjectType and region:GetObjectType() == "FontString"
                    and region:GetText() == label then
                    if found then return end
                    found = child
                    break
                end
            end
        end
    end
    return found
end

local function ObserveCogMenu(mover)
    local overlay = _G.EllesmereUnlockMode
    if not overlay or not _G.EllesmereUI then return end
    local menu = FindCogMenu(mover, overlay)
    if not menu or not menu:IsShown() then return end
    local item = FindCenterItem(menu)
    if item and not centerItems[item] and item.HookScript then
        centerItems[item] = true
        item:HookScript("OnClick", function() pcall(CenterOnGame, mover) end)
    end
end

-- Movers are created when Unlock Mode opens; look again only when the
-- overlay's child count changes.
local function HookCogMenus(overlay)
    local count = overlay.GetNumChildren and overlay:GetNumChildren()
    if count and count == unlockChildCount then return end
    for _, child in ipairs({overlay:GetChildren()}) do
        local button = child._cogBtn
        if not cogMovers[child] and type(child._barKey) == "string"
            and type(child._openCogMenu) == "function" and child.HookScript
            and type(button) == "table" and button.HookScript then
            cogMovers[child] = true
            local function observe() pcall(ObserveCogMenu, child) end
            child:HookScript("OnClick", observe)
            button:HookScript("OnClick", observe)
        end
    end
    unlockChildCount = count
end

-- Options metrics are the viewport metrics while Offhand is enabled and spanned.
local function GetEllesmereMetrics()
    return API.GetOptionsMetrics() or false
end

-- In 10.2 the opening lock has its own animated scale, independent of the
-- toolbar. Follow the Mainhand centre at zero offset through every scale
-- step. Keep the full-screen overlay, grid and drag coordinates untouched.
local unlockLogo, logoAnchor
local function CenteredOn(frame, parent)
    if not frame or frame:IsForbidden() or frame:IsProtected() or frame:GetNumPoints() ~= 1 then return false end
    local point, target, relative, x, y = frame:GetPoint(1)
    if issecretvalue and (issecretvalue(point) or issecretvalue(target) or issecretvalue(relative)) then return false end
    return point == "CENTER" and relative == "CENTER" and target == parent
        and PublicNumber(x) and PublicNumber(y) and x == 0 and y == 0
end

local function RefreshUnlockLogo(active)
    if InCombatLockdown() then return end
    local overlay = _G.EllesmereUnlockMode
    if not active or not overlay or not overlay:IsVisible() or not GetEllesmereMetrics() then
        if CenteredOn(unlockLogo, logoAnchor) and not API.UpdateBridgePoint("EllesmereUI", "restoreLogo",
            unlockLogo, {"CENTER", UIParent, "CENTER", 0, 0}) then return end
        unlockLogo, logoAnchor = nil, nil
        return
    end
    if unlockLogo or not API.GetMainhandFrame or API.IsNativeGamepadInterface() or API.IsControllerOwned() then return end
    for _, child in ipairs({overlay:GetChildren()}) do
        local logo = child._container
        if logo and child._inner and child._outer and child._top and child._sweepClip
            and logo:GetParent() == child and PublicNumber(logo:GetWidth()) and PublicNumber(logo:GetHeight())
            -- At the final animation scale the 412-unit box reads 411.9992.
            and math.abs(logo:GetWidth() - 412) < .01 and math.abs(logo:GetHeight() - 412) < .01
            and CenteredOn(logo, UIParent) then
            local anchor = API.GetMainhandFrame()
            if anchor and API.UpdateBridgePoint("EllesmereUI", "unlockLogo", logo, {"CENTER", anchor, "CENTER", 0, 0}) then
                unlockLogo, logoAnchor = logo, anchor
            end
            return
        end
    end
end

local function FitEllesmereWindow(frame, metrics, name)
    local left, right, top, bottom, uiScale, frameScale = FrameBounds(frame)
    if not left or right <= left or top <= bottom then return end
    if frame:GetNumPoints() ~= 1 then return {} end
    local point, relative, relativePoint, x, y = frame:GetPoint(1)
    if not point or (relative and relative ~= UIParent)
        or (not relative and frame:GetParent() ~= UIParent)
        or not PublicNumber(x) or not PublicNumber(y) then return {} end
    -- The stock setup shell centres on the entire span. In an asymmetric
    -- layout this can even put it wholly on the workspace. Leave its dimmer
    -- and any user-positioned window alone.
    local wizard = name == "EUISetupWizardPopup" and point == "CENTER"
        and (relativePoint or point) == "CENTER" and x == 0 and y == 0
    if not wizard and (Fits(left, right, top, bottom, metrics.gameLeft, metrics.gameRight, metrics.gameTop, metrics.gameBottom)
        or Fits(left, right, top, bottom, metrics.workspaceLeft, metrics.workspaceRight,
            metrics.workspaceTop, metrics.workspaceBottom)) then return {} end

    local scale = frame:GetScale()
    local minLeft, maxRight = metrics.gameLeft + 4, metrics.gameRight - 4
    local minBottom, maxTop = metrics.gameBottom + 4, metrics.gameTop - 4
    if not PublicNumber(scale) or scale <= 0 or maxRight <= minLeft or maxTop <= minBottom then return {} end
    local width, height = right - left, top - bottom
    local ratio = math.min(1, (maxRight - minLeft) / width, (maxTop - minBottom) / height)
    local fromUI = uiScale / (frameScale * ratio)
    local newLeft = math.max(minLeft, math.min(left, maxRight - width * ratio))
    local newTop = math.min(maxTop, math.max(top, minBottom + height * ratio))
    if wizard then
        newLeft = (minLeft + maxRight - width * ratio) / 2
        newTop = (minBottom + maxTop + height * ratio) / 2
    end
    local applied = {"TOPLEFT", UIParent, "BOTTOMLEFT", newLeft * fromUI, newTop * fromUI}
    if not SetWindowPoint(frame, name, applied, scale, scale * ratio) then return end
    return {
        name = name,
        original = {point, relative or UIParent, relativePoint or point, x, y},
        originalScale = scale, scale = frame:GetScale(), applied = applied,
    }
end

function Windows:Refresh()
    if not API.IsForeverClient() or not _G.EllesmereUI
        or (InCombatLockdown and InCombatLockdown()) then return end
    local metrics
    local overlay = _G.EllesmereUnlockMode
    if unlockLogo then RefreshUnlockLogo(overlay and overlay:IsVisible()) end
    if unlockPlacement or (overlay and overlay:IsVisible()) then
        metrics = GetEllesmereMetrics()
        RefreshEllesmereUnlockToolbar(metrics)
    end
    if overlay and overlay:IsVisible() then pcall(HookCogMenus, overlay) end
    for _, name in ipairs(ellesmereWindows) do
        local frame = _G[name]
        if frame and frame.IsProtected and not frame:IsProtected()
            and frame.IsForbidden and not frame:IsForbidden() then
            local placement = ellesmerePlacement[frame]
            local visible = frame:IsVisible()
            if visible or placement then
                if metrics == nil then metrics = GetEllesmereMetrics() end
                if metrics and visible then
                    if not placement then ellesmerePlacement[frame] = FitEllesmereWindow(frame, metrics, name) end
                elseif placement and RestoreEllesmereWindow(frame, placement) then
                    ellesmerePlacement[frame] = nil
                end
            end
        end
    end
end

local function EllesmereOwnsChatBubbles()
    -- Compatibility-only, read-only ownership probe. Offhand does not call the
    -- other addon's layout, refresh or mutation paths. A missing or changed
    -- interface fails open; the native-child alpha gate of Offhand's bubble
    -- pass remains the final authority before Offhand claims a bubble.
    local eui = _G and _G.EllesmereUI
    if not eui or type(eui.GetActiveProfileData) ~= "function" then return false end
    local ok, profile = pcall(eui.GetActiveProfileData)
    local config = ok and type(profile) == "table" and profile.chatBubbles or nil
    return ok and type(config) == "table" and config.enabled == true
end

-- A DataBars bar without a saved position sits at EllesmereUIDataBars' own
-- default, CENTER of UIParent at 0,0 (ApplyBarPosition's plain branch when
-- savedPos has no point, no full length and no valid screen edge), which is the
-- seam of a span. Frame rule externalHUD keeps the generic popup rescue away from
-- the bars, so this shared-helper fitter moves such a bar to the centre of the
-- game rectangle and back when the span ends. The vendor re-applies the default
-- on every apply; the fitter's SetPoint post-hook (refit) follows it at once.
-- A bar with a saved point, linked in Unlock Mode, or any bar while Unlock Mode
-- is open is never touched; the vendor's saved variables are only read.
local Shared = API.GetBridgeNamespace("Shared")
local dataBars = type(Shared.NewOwnedFitter) == "function" and Shared.NewOwnedFitter("EllesmereUI", {}) or nil

local function DataBarsProfile()
    local lite = _G.EllesmereUI and _G.EllesmereUI.Lite
    if type(lite) ~= "table" or type(lite.GetAddon) ~= "function" then return end
    local ok, addon = pcall(lite.GetAddon, "EllesmereUIDataBars", true)
    local profile = ok and type(addon) == "table" and type(addon.db) == "table" and addon.db.profile
    if type(profile) == "table" and type(profile.bars) == "table" then return profile end
end

local function BarAtVendorDefault(id)
    local eui = _G.EllesmereUI
    local overlay = _G.EllesmereUnlockMode
    if eui._unlockActive or (overlay and overlay.IsVisible and overlay:IsVisible()) then return false end
    local profile = DataBarsProfile()
    local cfg
    for _, bar in ipairs(profile and profile.bars or {}) do
        if type(bar) == "table" and bar.id == id then cfg = bar break end
    end
    if not cfg then return false end
    local saved = cfg.savedPos
    if saved and saved.point then return false end
    if cfg.lengthMode == "full" then return false end
    local edge = cfg.snapEdge
    if cfg.orientation == "V" then
        if edge == "left" or edge == "right" then return false end
    elseif edge == "bottom" or edge == "top" then
        return false
    end
    local anchored = eui.IsUnlockAnchored or eui.IsAnchored
    if type(anchored) ~= "function" then return false end
    local ok, linked = pcall(anchored, "EDB_" .. tostring(id))
    return ok and not linked
end

local function RefreshDataBars()
    if not dataBars or not API.IsForeverClient() or not _G.EllesmereUI then return end
    local profile = DataBarsProfile()
    for _, bar in ipairs(profile and profile.bars or {}) do
        local id = type(bar) == "table" and bar.id
        local name = id and "EllesmereUIDataBarsBar" .. tostring(id)
        if name and dataBars.spots[name] == nil then
            dataBars:Add(name, { "CENTER", "CENTER", 0, 0, refit = true,
                default = function() if BarAtVendorDefault(id) then return 0, 0 end end })
        end
    end
    dataBars:Refresh()
end

local ns = API.GetBridgeNamespace("EllesmereUI")
local bridge = ns.bridge or { contract = API.BRIDGE_CONTRACT }
ns.bridge = bridge

function bridge:Refresh()
    RefreshDataBars()
    self:DisplaySettled()
end

function bridge:DisplaySettled()
    if ns.RefreshRecovery and _G.EllesmereUI then
        API.CallBridgeFeature("EllesmereUI", "hudRecovery", ns.RefreshRecovery)
    end
    if ns.RefreshAlerts and _G.EllesmereUI then
        API.CallBridgeFeature("EllesmereUI", "alerts", ns.RefreshAlerts)
    end
end

-- 10.2's Forever Classic calls UseModernEditMode just before returning
-- from Apply. Scope recovery to that invocation, before its immediate reload.
local function HookWizard(eui)
    local layout = eui._SetupWizard and eui._SetupWizard._Layout
    if not layout or not hooksecurefunc or not API.CaptureWizardMainhand
        or type(layout.WriteChatToasts) ~= "function" or type(layout.Apply) ~= "function" then return end
    local state, restore
    hooksecurefunc(layout, "WriteChatToasts", function(_, _, st)
        state, restore = nil, nil
        if st and st.layout == "foreverclassic" then
            local ok, captured = pcall(API.CaptureWizardMainhand)
            if ok and captured then
                state, restore = st, captured
                C_Timer.After(0, function() if restore == captured then state, restore = nil, nil end end)
            end
        end
    end)
    hooksecurefunc(layout, "Apply", function(st)
        local apply = state == st and restore
        state, restore = nil, nil
        if apply then pcall(apply) end
    end)
end

-- EAB 10.2 restores its saved offsets during setup and again 1.5s after
-- its deferred visuals pass. Start the interval after loading so the
-- callbacks cannot all expire together behind the loading screen.
local startupChecked
function bridge:BeginSession()
    if startupChecked then return end
    startupChecked = true -- once per login or reload, never on later zone changes
    if not API.IsForeverClient() or not API.IsEnabled() or not _G.EllesmereUI then return end
    if ns.BeginAlerts then
        API.CallBridgeFeature("EllesmereUI", "beginAlerts", ns.BeginAlerts, _G.EllesmereUI)
    end
    local nativeChat = ns.NativeChat and ns.NativeChat()
    local nativeSides = ns.NativeSides and ns.NativeSides()
    if not ns.RefreshRecovery or not C_Timer or not C_Timer.After
        or not (nativeChat or nativeSides or (ns.ReviewedHUD and ns.ReviewedHUD())) then return end

    if ns.ReviewedModule("EllesmereUIActionBars") then HookWizard(_G.EllesmereUI) end

    local remaining, eui, busy = 12, _G.EllesmereUI
    if ns.BeginCorners then API.CallBridgeFeature("EllesmereUI","beginCorners",ns.BeginCorners,eui) end
    if ns.BeginChat then API.CallBridgeFeature("EllesmereUI","beginChat",ns.BeginChat,eui) end
    local function Recover()
        if remaining < 0 or busy or _G.EllesmereUI ~= eui or API.IsLoggingOut()
            or not API.IsEnabled() or InCombatLockdown() then return end
        local entries = eui and eui._unlockRegisteredElements
        if type(entries) == "table" and (entries.MainBar or (nativeChat and entries.ECHAT_MainChat)
            or (nativeSides and entries.Bar4)) and not eui._unlockActive
            and not eui._applyingSavedPositions then
            busy = true
            API.CallBridgeFeature("EllesmereUI", "hudRecovery", ns.RefreshRecovery)
            busy = false
        end
    end
    -- EUI 10.2 replays saved points both on load and after its bars settle.
    -- Observe the final watcher refresh AFTER linked elements have followed.
    -- Do not wrap _applySavedPositions or intervene during an unlock session.
    if hooksecurefunc and eui and ns.ReviewedReplay and ns.ReviewedReplay()
        and type(eui._EnsureFallbackWatchers) == "function" then
        pcall(hooksecurefunc, eui, "_EnsureFallbackWatchers", function()
            if remaining >= 0 and not busy and ns.EntryCorners and API.IsGeometryTransitionActive() then
                API.CallBridgeFeature("EllesmereUI","entryCorners",ns.EntryCorners,eui)
            end
            Recover()
        end)
    end
    local function Check()
        if API.IsLoggingOut() or not API.IsEnabled() then remaining = -1; return end
        Recover()
        remaining = remaining - 1
        if remaining >= 0 then
            C_Timer.After(0.2, Check)
        end
    end
    C_Timer.After(0, Check)
end

function bridge:InitializePopupWindows()
    -- Observe from Offhand's own timer. These windows can raise Forever's
    -- gamepad cursor from their show handlers and may be created lazily.
    if API.IsForeverClient() and _G.EllesmereUI and C_Timer and C_Timer.NewTicker then
        Windows.ticker = C_Timer.NewTicker(0.2, function() Windows:Refresh() end)
        if type(EllesmereUI.RegisterUnlockModeListener) == "function" and C_Timer.After
            and ns.ReviewedModule and ns.ReviewedModule("EllesmereUI") then
            -- EUI_UnlockMode_Session creates the art immediately after
            -- announcing Unlock Mode, so resolve it on the next frame.
            EllesmereUI:RegisterUnlockModeListener(Windows, function(active)
                C_Timer.After(0, function()
                    API.CallBridgeFeature("EllesmereUI", "unlockLogo", RefreshUnlockLogo, active)
                end)
            end)
        end
    end
end

function bridge:OwnsFeature(feature)
    return feature == "chatBubbles" and EllesmereOwnsChatBubbles()
end

-- A Character pin alone can dock a visible map, but is not a persistent map
-- override. Keep it in diagnostics and avoid warning every Shifter user.
function bridge:GetOwnershipConflicts()
    if not API.IsForeverClient() or not ns.ShifterSettings or API.IsGamepadUIEnabled() then return end
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if not loaded or not loaded("EllesmereUIQoL") then return end
    local positions, scales = ns.ShifterSettings()
    if not positions or not (positions.WorldMapFrame or scales.WorldMapFrame) then return end
    return {{
        id = "worldmap-mover:EllesmereUIShifter", order = 21,
        kind = "worldmap-mover", messageKey = "COMPAT_CONFLICT_SHIFTER_MAP",
    }}
end

-- Before the span on Forever, advise exporting the EllesmereUI profile while
-- EllesmereUI can export it.
function bridge:GetSetupNotes(context)
    if context == "confirm-placement" and API.IsForeverClient() and EllesmereUI then
        return API.GetText("ELLESMERE_CHECK_AFTER_SPAN")
    end
    if context == "before-span" and API.IsForeverClient() and EllesmereUI
        and type(EllesmereUI.ExportProfile) == "function" then
        return API.GetText("ELLESMERE_HUD_BACKUP_BEFORE_SPAN")
    end
end

function bridge:CollectSupport(probe)
    probe:Frame("player",_G.EllesmereUIUnitFrames_Player)
    probe:Frame("target",_G.EllesmereUIUnitFrames_Target)
    probe:Frame("tracker",_G.EUI_CustomQuestTracker)
    probe:Frame("bar",_G.EABBar_MainBar,1)
    for i=2,8 do probe:Frame("bar",_G["EABBar_Bar"..i],i) end
end

if API.RegisterBridge("EllesmereUI", bridge) then
    ns.Windows = Windows
    ns.DataBars = dataBars
    if dataBars and type(API.RegisterGeometryCallback) == "function" then
        API.RegisterGeometryCallback(dataBars, function()
            API.CallBridgeFeature("EllesmereUI", "dataBars", RefreshDataBars)
            return true
        end)
    end
end
