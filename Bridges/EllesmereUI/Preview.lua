-- Native profile review and reload handling remain within this bridge.
local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or API.BRIDGE_CONTRACT ~= 1 or type(API.GetBridgeNamespace) ~= "function"
    or type(API.GetControls) ~= "function" or type(API.GetText) ~= "function" then return end
local Transfer = API.GetBridgeNamespace("EllesmereUI").Transfer
if not Transfer then return end

local L = setmetatable({}, {__index = function(_, key) return API.GetText(key) end})
local importReturn, watchedImporter

function Transfer:PromptImportReload()
    if not self:HasPendingReload() or not (StaticPopupDialogs and API.ShowPopup) then return end
    local manual = not API.GetReloadFunction() or (InCombatLockdown and InCombatLockdown())
        or API.IsNativeGamepadInterface()
    StaticPopupDialogs.OFFHAND_ELLESMERE_HUD_RELOAD = {
        offhandAcceptBeforeHide = true,
        text = L[manual and "ELLESMERE_HUD_IMPORT_RELOAD_MANUAL" or "ELLESMERE_HUD_IMPORT_RELOAD_PROMPT"],
        button1 = manual and (OKAY or "OK") or L["ONBOARD_RELOAD_UI"],
        button2 = not manual and L["CHARACTER_SETUP_LATER"] or nil,
        OnAccept = not manual and function()
            if not self:HasPendingReload() then return end
            local reload = API.GetReloadFunction()
            if reload and not (InCombatLockdown and InCombatLockdown())
                and not API.IsNativeGamepadInterface() then
                reload()
            else
                self:PromptImportReload()
            end
        end or nil,
        timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    }
    return API.ShowPopup("OFFHAND_ELLESMERE_HUD_RELOAD")
end

function Transfer:ReviewImport(dialog, plan, rows)
    local onDismiss = dialog.onDismiss
    dialog.onDismiss = nil
    dialog:Hide()
    local function Failed(reason)
        if dialog.plan ~= plan or dialog:IsShown() then return end
        dialog.onDismiss = onDismiss
        dialog.status:SetText(L[reason or "ELLESMERE_HUD_IMPORT_FAILED"])
        dialog:Show()
        dialog:Raise()
    end
    local function CanContinue()
        if dialog.plan ~= plan or dialog:IsShown() then return false end
        if InCombatLockdown() then
            Failed("ELLESMERE_HUD_BUSY")
            return false
        end
        return true
    end

    local needsProfileImport = false
    for _, row in ipairs(rows) do
        if row.position and not row.map.profileRoot then
            needsProfileImport = true
            break
        end
    end
    if not needsProfileImport then
        local called, opened, reason = pcall(Transfer.OpenImport, Transfer, rows, function(result)
            if onDismiss then onDismiss(result) end
        end)
        if not (called and opened) then
            Failed(reason == "ELLESMERE_HUD_OVERRIDES" and reason or nil)
        end
        return
    end

    -- Let the click and preview close finish before opening the load-on-demand
    -- options panel. Give Profiles its own pass before starting async decode.
    C_Timer.After(0, function()
        if not CanContinue() then return end
        local eui = _G.EllesmereUI
        if not (eui and eui.NavigateToElementSettings and eui.GetActiveModule and eui.GetActivePage) then
            Failed()
            return
        end
        local ok = pcall(eui.NavigateToElementSettings, eui, "_EUIProfiles", "Profiles")
        if not ok then
            Failed()
            return
        end
        C_Timer.After(0, function()
            if not CanContinue() then return end
            if eui.IsShown and not eui:IsShown() then
                if onDismiss then onDismiss() end
                return
            end
            if eui:GetActiveModule() ~= "_EUIProfiles" or eui:GetActivePage() ~= "Profiles" then
                Failed()
                return
            end
            -- The cached tab can be active while its separately pooled content
            -- is hidden. Repair it before there is an import session to orphan.
            local root = eui._profilesRoot
            if eui.RefreshPage and (not root or not root:IsVisible()) then
                local refreshed = pcall(eui.RefreshPage, eui, true)
                if not refreshed then
                    Failed()
                    return
                end
            end
            local function ImportFinished(result)
                if not onDismiss and result ~= "reload" then return end
                local function Return()
                    if onDismiss then
                        onDismiss(result)
                    else
                        Transfer:PromptImportReload()
                    end
                end
                C_Timer.After(0, function()
                    local frame = eui.GetMainFrame and eui:GetMainFrame()
                    if not (frame and frame:IsShown()) then
                        Return()
                        return
                    end
                    -- A decode error leaves EllesmereUI visible. Return when
                    -- the user closes it, just as after a normal review.
                    importReturn = Return
                    if watchedImporter == frame then return end
                    watchedImporter = frame
                    frame:HookScript("OnHide", function()
                        if watchedImporter ~= frame then return end
                        local callback = importReturn
                        importReturn = nil
                        if callback then C_Timer.After(0, callback) end
                    end)
                end)
            end
            local called, opened, reason = pcall(Transfer.OpenImport, Transfer, rows, ImportFinished)
            if not (called and opened) then
                Failed(reason == "ELLESMERE_HUD_OVERRIDES" and reason or nil)
            end
        end)
    end)
end

API.GetBridgeNamespace("HUD").AttachPreview(Transfer)
