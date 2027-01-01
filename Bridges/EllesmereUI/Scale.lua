--[[
    Offhand: Multi-Monitor Setup Addon
    Bridges/EllesmereUI/Scale.lua: built-in bridge for EllesmereUI's pixel grid

    This is the former Core/EllesmereScaleCompatibility.lua moved behind the
    bridge contract. It reads Offhand's enabled and
    spanned state and requests a full layout through Offhand.API only.

    Core calls RefreshScale() on every full layout pass, right after Offhand
    applies its global UI scale. Like the core module it registers on every
    client before EllesmereUI exists and looks EllesmereUI.PP up on each call,
    so an EllesmereUI that loads after Offhand is still hooked.
--]]

-- Coordinate EllesmereUI's pixel grid with the live root used for spanning.
local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or API.BRIDGE_CONTRACT ~= 1 or type(API.RegisterBridge) ~= "function"
    or type(API.IsEnabled) ~= "function" or type(API.GetOptionsMetrics) ~= "function"
    or type(API.RequestFullLayout) ~= "function" or type(API.GetBridgeNamespace) ~= "function" then return end

local Compatibility = {}
local updateHooks, scaleHooks = setmetatable({}, {__mode = "k"}), setmetatable({}, {__mode = "k"})
local syncedMult = setmetatable({}, {__mode = "k"})
local pending
local reloadPending = setmetatable({}, {__mode = "k"})

local function Positive(value)
    if type(value) ~= "number" then return false end
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, value)
        if not ok or secret then return false end
    end
    return value == value and value > 0 and value < math.huge
end

-- Options metrics are the viewport metrics while Offhand is enabled and spanned.
local function Active(pp)
    if InCombatLockdown and InCombatLockdown() then return false end
    if not EllesmereUI or EllesmereUI.PP ~= pp or not API.IsEnabled() then return false end
    return API.GetOptionsMetrics() ~= nil
end

local function SyncGrid(pp)
    if not Active(pp) or not UIParent or type(UIParent.GetScale) ~= "function" then return end
    local ok, scale = pcall(UIParent.GetScale, UIParent)
    if ok and Positive(scale) and Positive(pp.perfect) then
        -- UpdateMult normally uses the saved preference. Offhand changes only
        -- the runtime root, so that saved value can describe a different grid.
        pp.mult = pp.perfect / scale
    end
end

-- In 10.2.7 ReloadFrames only arms a coalescing OnUpdate. Going through
-- another timer first can push a second full refresh into the first visible
-- Gamepad frame. Keep other implementations on the deferred path.
local function QueueGamepadUnits(pp, reload)
    if type(reload) ~= "function" or not API.IsForeverClient or not API.IsForeverClient()
        or not API.IsNativeGamepadInterface or not API.IsNativeGamepadInterface()
        or not Active(pp) then return end
    local modules = EllesmereUI._ModuleNS
    local units = type(modules) == "table" and modules.EllesmereUIUnitFrames
    local metadata = C_AddOns and C_AddOns.GetAddOnMetadata
    if type(units) == "table" and units.ReloadFrames == reload and type(metadata) == "function"
        and metadata("EllesmereUI", "Version") == "10.2.7"
        and metadata("EllesmereUIUnitFrames", "Version") == "10.2.7" then
        reload()
        return reload
    end
end

local function NotifyVendorScaleChanged(pp)
    syncedMult[pp] = pp.mult
    if type(pp.ResnapAllBorders) == "function" then pcall(pp.ResnapAllBorders) end
    if EllesmereUI and type(EllesmereUI.ReapplyPxBorders) == "function" then
        pcall(EllesmereUI.ReapplyPxBorders)
    end
    local tracker = _G.EllesmereUIQuestTracker
    local reload = _G._EUF_ReloadFrames
    if not (C_Timer and C_Timer.After) or (type(reload) ~= "function"
        and not (tracker and type(tracker.RefreshFonts) == "function")) then return end

    -- A second grid change can arrive while tracker work is pending. Let
    -- the provider coalesce unit requests on its own update boundary.
    local request = reloadPending[pp]
    local ok, queued = pcall(QueueGamepadUnits, pp, reload)
    if request then
        request.queued = ok and queued
        return
    end
    request = {queued = ok and queued}
    reloadPending[pp] = request
    C_Timer.After(0, function()
        reloadPending[pp] = nil
        if not Active(pp) then return end
        local current = _G._EUF_ReloadFrames
        if type(current) == "function" and current ~= request.queued then pcall(current) end
        -- Remeasure cached row heights only for the same visible tracker.
        local frame = _G.EUI_CustomQuestTracker
        if tracker and tracker == _G.EllesmereUIQuestTracker and type(tracker.RefreshFonts) == "function"
            and frame and not (frame.IsForbidden and frame:IsForbidden()) and frame.IsVisible and frame:IsVisible() then
            pcall(tracker.RefreshFonts)
        end
    end)
end

function Compatibility:Refresh()
    local pp = EllesmereUI and EllesmereUI.PP
    if type(pp) ~= "table" or type(pp.UpdateMult) ~= "function" then return end
    if type(hooksecurefunc) == "function" then
        if updateHooks[pp] ~= pp.UpdateMult then
            hooksecurefunc(pp, "UpdateMult", function() SyncGrid(pp) end)
            updateHooks[pp] = pp.UpdateMult
        end
        if type(pp.SetUIScale) == "function" and scaleHooks[pp] ~= pp.SetUIScale then
            hooksecurefunc(pp, "SetUIScale", function()
                if not Active(pp) or pending or not C_Timer or not C_Timer.After then return end
                pending = true
                C_Timer.After(0, function()
                    pending = nil
                    if Active(pp) then
                        -- Recompute physical offsets after the vendor setter has
                        -- finished, retaining the scale the player just selected.
                        API.RequestFullLayout(true)
                    end
                end)
            end)
            scaleHooks[pp] = pp.SetUIScale
        end
    end
    local previousMult = pp.mult
    pp.UpdateMult()
    SyncGrid(pp)
    if Active(pp) and Positive(pp.mult) then
        local baseline = syncedMult[pp]
        if baseline == nil and Positive(previousMult) then
            baseline = previousMult
        end
        if baseline ~= nil and math.abs(pp.mult - baseline) > 1e-6 then
            NotifyVendorScaleChanged(pp)
        else
            syncedMult[pp] = pp.mult
        end
    end
end

-- The EllesmereUI files share one bridge object (the namespace's bridge).
local ns = API.GetBridgeNamespace("EllesmereUI")
local bridge = ns.bridge or { contract = API.BRIDGE_CONTRACT }
ns.bridge = bridge

function bridge:RefreshScale()
    Compatibility:Refresh()
end

-- ApplyFontsForBar also changes bindings, anchors and visibility. For
-- unfamiliar builds require the actual bar parent and all three explicit
-- sizes. Viewport independently checks font ownership and measured drift.
-- Only expose the suite's own numbered action buttons, never pet/stance.
function bridge:VisitResizeFonts(visit)
    local modules = _G.EllesmereUI and EllesmereUI._ModuleNS
    local bars = modules and modules.EllesmereUIActionBars
    local db = bars and bars.EAB and bars.EAB.db
    local settings = db and db.profile and db.profile.bars
    if type(settings) ~= "table" or type(bars.barButtons) ~= "table" or not C_AddOns or not C_AddOns.GetAddOnMetadata then return end
    local version = C_AddOns.GetAddOnMetadata("EllesmereUIActionBars", "Version")
    local core = C_AddOns.GetAddOnMetadata("EllesmereUI", "Version")
    local legacy = version == "10.2.2" or version == "10.2.5"
    if type(version) ~= "string" or not version:find("%S") or (core ~= version and (core or not legacy)) then return end
    for id = 1, 10 do
        local key = id == 1 and "MainBar" or "Bar" .. id
        local buttons, style = bars.barButtons[key], settings[key]
        local parent = _G["EABBar_"..key]
        if type(buttons) == "table" and type(style) == "table" and (legacy or
            (parent and type(style.keybindFontSize) == "number" and type(style.macroFontSize) == "number"
                and type(style.countFontSize) == "number")) then
            for index = 1, 12 do
                local b = buttons[index]
                local name = type(b) == "table" and type(b.IsForbidden) == "function" and not b:IsForbidden()
                    and type(b.GetName) == "function" and b:GetName()
                if type(name) == "string" and name:match("^EABButton%d+$") and _G[name] == b
                    and (legacy or (type(b.GetParent) == "function" and b:GetParent() == parent)) then
                    visit(b, style.keybindFontSize or 12, style.macroFontSize or 12, style.countFontSize or 12)
                end
            end
        end
    end
end

if API.RegisterBridge("EllesmereUI", bridge) then
    ns.Scale = Compatibility
end
