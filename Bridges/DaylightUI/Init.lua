local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local ns = shared
if type(shared) == "table" and shared.API and shared.API.GetBridgeNamespace then
    ns = shared.API.GetBridgeNamespace("DaylightUI")
end

-- ---------------------------------------------------------------------
-- Facts registered on every client, whether or not DaylightUI was there when
-- this file loaded (formerly in Offhand's core): the Spellbook and Trainer
-- panels DaylightUI lends back for some views count as parked while their
-- parent is one of its follower holders (Forever only, read live on every
-- check, so a DaylightUI the bridge below did not see is still answered);
-- the reason Offhand reports for them; and DaylightUI's own book and NPC
-- windows in the panel placement diagnostics.
-- ---------------------------------------------------------------------

local function IsFollowerParkedPanel(frame)
    local win = _G.DaylightUI and _G.DaylightUI.Win
    local followers = win and win.Followers
    if not followers or not frame.GetParent or (frame.IsForbidden and frame:IsForbidden()) then return false end
    local parent = frame:GetParent()
    return parent ~= nil and (parent == followers.aside or parent == followers.hidden or parent == followers.veil)
end

-- In 3.0.2 EditModeBase.lua, systems 20/0 and 20/2 are independent
-- UIParent anchors. Only borrow them while the single copy is active.
local function SingleViewer(frame, point, y)
    if not frame or frame:IsForbidden() or frame:IsProtected() or frame:GetParent() ~= UIParent
        or frame:GetNumPoints() ~= 1 or not ns or not ns.layout
        or not ns.UsesSingleResource or not ns.UsesSingleResource() then return false end
    local p, r, rp, dx, dy = frame:GetPoint(1)
    return p == point and rp == p and r == UIParent
        and math.abs(dx) < .01 and math.abs(dy - y) < .01
end

local function IsLoaded(name)
    local query = C_AddOns and C_AddOns.IsAddOnLoaded or _G.IsAddOnLoaded
    if type(query) ~= "function" then return _G[name] ~= nil end
    local ok, loaded = pcall(query, name)
    return ok and loaded and true or false
end

-- DaylightUI 3.0.2 EditMode.LayoutNames uses the plain alias when the
-- client rejects punctuation. Only copies created by this bridge qualify.
-- A profile reset preserves these records. Never guess after a full wipe.
local function ManagedLayout(layout)
    local api = Offhand and Offhand.API
    if not api or not api.IsForeverClient or not api.IsForeverClient() then return false end
    local account = Enum and Enum.EditModeLayoutType and Enum.EditModeLayoutType.Account
    if not account or type(layout) ~= "table" or layout.layoutType ~= account then return false end
    local name = layout.layoutName
    if type(name) ~= "string" or not name:match("^DaylightUI ") then return false end
    local db = api.GetBridgeStorage and api.GetBridgeStorage("DaylightUI")
    if type(db) ~= "table" or type(db.profiles) ~= "table" then return false end
    for _, copies in pairs(db.profiles) do
        if type(copies) == "table" then
            for _, copy in pairs(copies) do
                if type(copy) == "string" and copy ~= "" and
                    (name == "DaylightUI - " .. copy or name == "DaylightUI " .. copy:gsub("[^%w ]", "")) then
                    return true
                end
            end
        end
    end
    return false
end

local function OwnsInactiveLayout(layout)
    return not _G.DaylightUI and not IsLoaded("DaylightUI") and ManagedLayout(layout)
end

-- A recorded row is only the running suite's responsibility when the
-- active Daylight profile itself recognizes the selected native layout.
local function OwnsActiveLayout(layout)
    return ns and ns.layout and ns.DUI == _G.DaylightUI and ManagedLayout(layout)
        and type(ns.DUI.EditMode.IsActive) == "function" and ns.DUI.EditMode.IsActive() == true
end

if type(shared) == "table" and type(shared.API) == "table" and type(shared.API.RegisterAddonData) == "function" then
    shared.API.RegisterAddonData("DaylightUI", {
        ownership = {
            -- The suite owns its native layout even during login on Modern,
            -- before either the profile or the managed roots have been aligned.
            {role = "hud.layoutSignature", name = "DaylightUI", order = 140, suitePattern = "^DaylightUI$",
                ownsInactiveLayout = OwnsInactiveLayout,
                ownsActiveLayout = OwnsActiveLayout,
                wizard = ns and ns.wizard,
                detect = {forever = true, global = "DaylightUI", active = function()
                    return ns and ns.layout and ns.DUI == _G.DaylightUI or false
                end}},
            {role = "hud.modernRoots", name = "DaylightUI",
                detect = {forever = true, global = "DaylightUI", active = function()
                    return ns and ns.layout and ns.UsesModernRoots and ns.UsesModernRoots() or false
                end}},
            {role = "hud.singleResource", name = "DaylightUI",
                detect = {forever = true, global = "DaylightUI", active = function()
                    return ns and ns.layout and ns.UsesSingleResource and ns.UsesSingleResource() or false
                end}},
            {role = "hud.singleCooldown", name = "DaylightUI",
                detect = {forever = true, global = "DaylightUI", active = function()
                    return SingleViewer(_G.EssentialCooldownViewer, "BOTTOM", 182)
                end}},
            {role = "hud.singleBuffIcons", name = "DaylightUI",
                detect = {forever = true, global = "DaylightUI", active = function()
                    return SingleViewer(_G.BuffIconCooldownViewer, "CENTER", -300)
                end}},
        },
        parkedReason = "daylight-parked",
        windows = { inventory = {
            DaylightUI = {
                "DaylightUIBook", "DaylightUICharacter", "DaylightUICraft", "DaylightUIGuild",
                "DaylightUILegacy", "DaylightUILfg", "DaylightUINpc", "DaylightUIOptions", "DaylightUISocial",
            },
            DaylightUI_Bags = { "DaylightUIBag", "DaylightUIBank" },
            DaylightUI_AuctionHouse = { "DaylightUIAuctionHouse" },
        } },
        frameRules = {
            parkedNativePanel = {
                { identity = { "PlayerSpellsFrame", "ClassTrainerFrame" }, when = { forever = true },
                    verify = IsFollowerParkedPanel },
            },
            diagnosticFrame = { "DaylightUIBook", "DaylightUINpc" },
        },
    })
end

if type(ns) ~= "table" or not ns.active then return end

-- ---------------------------------------------------------------------
-- The layout's upkeep: Offhand rescales the UI and follows the monitors
-- without an event of the game's to go by, so it calls the bridge (twice a
-- second on this client, and on its layout and map updates) and reports
-- each change of the game rectangle.
-- ---------------------------------------------------------------------

function ns.RefreshLayout()
    if not ns.layout then return end
    ns.Refresh()
    if ns.inWorld and ns.Check then ns.Check() end
    if ns.SceneRefresh then ns.SceneRefresh() end
    if ns.FireRefresh then ns.FireRefresh() end
    if ns.LightRefresh then ns.LightRefresh() end
    if ns.BarRefresh then ns.BarRefresh() end
    if ns.CdmRefresh then ns.CdmRefresh() end
end

local bridge = {
    contract = 1,
    mapAddons = { "DaylightUI" },
    catalog = {
        suitePrefix = "daylightui_",
        settings = { position = "addon", close = "native", learnPlacementFile = "options/panel.lua" },
        hud = { position = "addon", close = "native" },
    },
}

function bridge:Refresh(reason)
    if ns.Map then ns.Map:Refresh() end
    if ns.Bags and ns.Bags.Tick then ns.Bags.Tick() end
    if ns.Windows and ns.Windows.Refresh then ns.Windows.Refresh(reason) end
    ns.RefreshLayout()
end

function bridge:RefreshBags(services)
    if ns.Bags then ns.Bags.Refresh(services) end
end

function bridge:CaptureWorkspaceState()
    if ns.Bags and ns.Bags.CaptureWorkspaceState then ns.Bags.CaptureWorkspaceState() end
    if ns.Windows and ns.Windows.CaptureWorkspaceState then ns.Windows.CaptureWorkspaceState() end
end

function bridge:RestoreWorkspaceState(mode)
    if ns.Bags and ns.Bags.RestoreWorkspaceState then ns.Bags.RestoreWorkspaceState(mode) end
    if ns.Windows and ns.Windows.RestoreWorkspaceState then ns.Windows.RestoreWorkspaceState(mode) end
end

function bridge:PrepareSingleScreenRecovery(metrics)
    if ns.Bags and ns.Bags.PrepareSingleScreenRecovery then ns.Bags.PrepareSingleScreenRecovery(metrics) end
    if ns.Windows and ns.Windows.PrepareSingleScreenRecovery then ns.Windows.PrepareSingleScreenRecovery(metrics) end
end

function bridge:IsParkedNativePanel(frame)
    return ns.Windows and ns.Windows.IsParkedNativePanel(frame) or false
end

function bridge:GetHUDLayoutActions()
    if not ns.layout then return nil end
    local stale = ns.layoutStale and ns.layoutStale() or false
    local dismissed = stale and ns.sameArea and ns.sameArea(ns.DB().dismissedRect, ns.signature()) or false
    local status = dismissed
        and "DaylightUI Edit Mode layout is kept as configured (automatic prompt muted for this monitor setup). Click Align DaylightUI HUD anytime to rebuild it for Mainhand."
        or stale
        and "DaylightUI Edit Mode layout is set for a different screen area. Align it to move action bars and HUD onto Mainhand."
        or "DaylightUI Edit Mode layout is aligned to Mainhand."
    return {
        {
            id = "DaylightUI",
            title = "DaylightUI HUD Alignment",
            status = status,
            stale = stale,
            primaryLabel = "Align DaylightUI HUD",
            primaryTooltip = "Moves DaylightUI's Edit Mode layout onto Offhand's Mainhand area and reloads the UI (same as /ohdaylight apply). On DaylightUI 2.8.6+ this creates or reuses a profile for this monitor setup and leaves the original unchanged.",
            onPrimary = function()
                if ns.Ask then ns.Ask() end
            end,
            secondaryLabel = "Reset DaylightUI positions",
            secondaryTooltip = "Resets manually dragged DaylightUI frame positions back to their Mainhand defaults (same as /dui reset).",
            onSecondary = function()
                if ns.ResetMovers then ns.ResetMovers() end
            end,
        },
    }
end

function bridge:GetDiagnostics()
    return ns.Map and ns.Map:GetDiagnostics() or nil
end

function bridge:ShouldPreserveSingleScreenPosition(frame, metrics)
    return ns.Map and ns.Map:ShouldPreserveSingleScreenPosition(frame, metrics) or false
end

function bridge:GetBagFrames()
    return ns.Bags and ns.Bags.GetFrames() or nil
end

function bridge:IsEditModeActive()
    local dui = _G.DaylightUI or ns.DUI
    if type(dui) == "table" and type(dui.Movers) == "table" and dui.Movers.unlocked == true then
        return true
    end
    local cdm = _G.DaylightUICdmEditor
    return type(cdm) == "table" and type(cdm.IsShown) == "function" and cdm:IsShown() == true
end

function bridge:IdentifyLearnPlacement(frame, name, file)
    if name == "DaylightUIOptions" and file == "options/panel.lua" and IsLoaded("DaylightUI")
        and frame and frame.GetParent and frame:GetParent() == UIParent
        and not (frame.IsForbidden and frame:IsForbidden())
        and not (frame.IsProtected and frame:IsProtected()) then
        return "settings"
    end
end

Offhand.API.RegisterBridge("DaylightUI", bridge)
Offhand.API.RegisterGeometryCallback(ns, function()
    Offhand.API.CallBridgeFeature("DaylightUI", "geometry", ns.RefreshLayout)
    return true
end)

-- ---------------------------------------------------------------------
-- Events and /ohdaylight
-- ---------------------------------------------------------------------

local events = CreateFrame("Frame")
for _, event in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED",
                         "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED" }) do
    events:RegisterEvent(event)
end

events:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" then
        if name == ADDON_NAME or name == "Offhand" then ns.DB() end
        if ns.Windows and ns.Windows.Refresh and C_Timer and C_Timer.After then
            C_Timer.After(0, function() ns.Windows.Refresh("addon") end)
        end
        if name ~= ADDON_NAME and name ~= "Offhand" then return end
    elseif event == "PLAYER_LOGIN" then
        if ns.legacy then
            ns.Print("the older DaylightOffhand addon is still enabled; disable or delete it so Offhand's built-in bridge can take over DaylightUI's layout.")
        end
        if ns.layout and ns.Sweep then ns.Sweep() end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if ns.Windows and ns.Windows.Refresh then ns.Windows.Refresh("combat") end
        if not (ns.pending or ns.sweepPending) then return end
        ns.pending = false
        if ns.sweepPending and ns.layout and ns.Sweep then ns.Sweep() end
    end
    if not ns.layout then return end
    ns.RefreshLayout()
    if event == "PLAYER_ENTERING_WORLD" then
        -- Offhand's own start-up can come after this.
        C_Timer.After(1, function() ns.Refresh() end)
        ns.inWorld = true
        if ns.Check then ns.Check() end
    end
end)

SLASH_OFFHANDDAYLIGHTUI1 = "/ohdaylight"
SlashCmdList.OFFHANDDAYLIGHTUI = function(msg)
    msg = string.lower(string.match(msg or "", "^%s*(.-)%s*$"))
    local Print = ns.Print
    local function MapLine()
        local ok, who = pcall(function() return ns.Map and ns.Map:GetDiagnostics() end)
        Print("world map: " .. tostring(ok and who or "DaylightUI's own mover (Offhand has no saved map position)"))
    end
    if not ns.layout then
        if ns.legacy then
            Print("standing aside: the older DaylightOffhand addon is still enabled and places DaylightUI's layout.")
        else
            Print("DaylightUI's Movers or EditMode weren't found; its layout is left as it is.")
        end
        MapLine()
        return
    end
    if msg == "apply" then
        if ns.Ask then ns.Ask() end
        return
    elseif msg == "reset" then
        if ns.ResetMovers then ns.ResetMovers() end
        return
    end
    ns.Refresh()
    local l, b, r, t, sw, sh = ns.gameRect()
    Print(string.format("game area %.0f,%.0f to %.0f,%.0f of a %.0f x %.0f screen; layout %s.",
        l, b, r, t, sw, sh, (ns.layoutStale and ns.layoutStale()) and "needs moving (/ohdaylight apply)" or "in place"))
    MapLine()
    local GameMovers = ns.DUI.GameMovers
    if type(GameMovers) == "table" and type(GameMovers.RollSlot) == "function" then
        local ok, x, y = pcall(GameMovers.RollSlot)
        if ok and type(x) == "number" and type(y) == "number" then
            Print(string.format("loot rolls hang at %.0f,%.0f (%s)", x + sw / 2, y + sh / 2,
                type(GameMovers.Spot) == "function" and GameMovers.Spot(ns.ROLLS) and "where you put DaylightUI's handle"
                or (ns.rollSpot and ns.rollSpot(100)) and "Offhand's spot on the game area" or "DaylightUI's own spot"))
        end
    end
    Print("/ohdaylight apply - align DaylightUI's Edit Mode layout for the game area and reload | /ohdaylight reset - reset frame positions")
end
