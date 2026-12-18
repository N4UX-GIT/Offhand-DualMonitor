-- Extend the tagged dropdown with actions, not fake Blizzard layout IDs.
local _, Offhand = ...
local library, L = Offhand.EditModeLibrary, Offhand.L
if not library or not EventRegistry or not Menu or not Menu.ModifyMenu then return end

local pending, offered, lastMode, declined
local function Report(code)
    Offhand:Print(L["LAYOUT_LIBRARY_" .. code:upper()])
end

local function Accept(frame, request)
    if request.automatic then
        if offered ~= request then return end
        offered = nil
    end
    local name
    if request.action == "create" or request.action == "rename" then
        local input = frame.EditBox or frame.editBox
        name = input and input:GetText()
    end
    local ok, code = library:Commit(request, name)
    if ok and request.action == "link" and not lastMode then lastMode = request.mode end
    if ok and code == "reload" then
        Offhand.Mainhand:PromptReload()
    else
        Report(code)
    end
end

local labels = {create = "PROFILES_BTN_CREATE", rename = "WORKSPACE_PROFILE_RENAME",
    delete = "PROFILES_BTN_DELETE", load = "BTN_APPLY_SHORT"}

local function Confirm(request)
    local action, name = request.action, request.name
    local input = action == "create" or action == "rename"
    local key = request.automatic and "OFFHAND_DISPLAY_SWITCH" or "OFFHAND_LAYOUT_LIBRARY_" .. action:upper()
    local text = L["LAYOUT_LIBRARY_" .. action:upper()]
    if action == "link" or action == "load" and request.panelName then
        text = text .. "\n\n" .. (request.panelName and L.LAYOUT_LIBRARY_PANEL or L.LAYOUT_LIBRARY_HUD_ONLY)
    end
    if (action == "link" or action == "load") and Offhand.Bridges:HasRole("hud.actionBars") then
        text = text .. "\n\n" .. L.LAYOUT_LIBRARY_EXTERNAL_BARS
    end
    StaticPopupDialogs[key] = {
        text = text,
        button1 = labels[action] and L[labels[action]] or ACCEPT, button2 = CANCEL, timeout = 0, hideOnEscape = true,
        OnCancel = function()
            if offered == request then offered, declined = nil, request.link end
        end,
        OnHide = function(frame)
            -- Gamepad popups can be replaced without invoking OnCancel.
            if offered == request and frame == Offhand._gamepadSafePopup then
                offered, declined = nil, request.link
            end
            if request.automatic and Offhand.WhatsNew then Offhand.WhatsNew:DisplayOfferChanged(frame, false) end
        end,
        hasEditBox = input, editBoxWidth = 245, maxLetters = 64,
        gamepadEditBoxText = input and (name or "") or nil,
        OnShow = function(frame)
            if input then
                local box = frame.EditBox or frame.editBox
                box:SetText(name or "")
                box:HighlightText()
                box:SetFocus()
            end
        end,
        EditBoxOnEscapePressed = function(box) box:GetParent():Hide() end,
        offhandAcceptBeforeHide = true, OnAccept = Accept,
    }
    local argument = request.plan and tostring(#request.plan) or name
    local frame = Offhand:ShowPopup(key, argument, request.panelName, request)
    if not frame then Report("unavailable"); return false end
    if request.automatic and Offhand.WhatsNew then Offhand.WhatsNew:DisplayOfferChanged(frame, true) end
    return true
end

local function Choose(action, name, panel)
    local request, reason = library:Prepare(action, name, panel)
    if not request then Report(reason); return end
    pending = nil
    if action == "load" then
        -- Finish native editing before even offering a hardware-click apply.
        pending = request
        Report("queued")
    else
        Confirm(request)
    end
end

function library:DismissDisplayOffer()
    if not offered then return end
    offered = nil
    Offhand:HidePopup("OFFHAND_DISPLAY_SWITCH")
end

-- A missing verified slot can be offered once on login. Never select a
-- layout without the player's confirmation or replace a surviving choice.
function library:ObserveDisplay(metrics, recovering)
    if Offhand._displayGeometryTransitionActive or type(metrics.isSpanned) ~= "boolean" then return false end
    local mode = metrics.isSpanned and "span" or "single"
    local first = lastMode == nil
    local changed = not first and mode ~= lastMode
    lastMode = mode
    if changed then
        declined = nil
        self:DismissDisplayOffer()
    end
    if not self:HasLinks() then return false end
    if offered then return true end
    if Offhand._loggingOut or pending or EditModeManagerFrame and EditModeManagerFrame.editModeActive then return false end
    local request, active, reason = self:DisplayRequest()
    if reason == "full" and (first or changed) then Report(reason) end
    if not request or request.mode ~= mode then return false end
    if active or declined == request.link then return true end
    local missing = first and not request.index and request.slot
        and request.slot.entry == request.name and request.slot.text == request.original
    -- Either client may reload before it observes a resize. Only offer
    -- the switch from the verified wizard row or the intact working slot.
    local otherMode = first and (request.fromSetup or request.index
        and request.slot.entry ~= request.name and request.active == request.slot.text
        and request.source == request.slot.name)
    if not (changed or recovering or missing or otherMode) or Offhand.Onboarding and Offhand.Onboarding:IsOpen()
        or Offhand.Wizard and Offhand.Wizard:IsOpen() then
        return false
    end
    -- Restore Window can arrive while the wizard's final, span-only tip
    -- still occupies the popup host. Keep all other dialogs in place.
    local host = Offhand._gamepadSafePopup
    if mode == "single" and host and host.popupKey == "OFFHAND_WORKSPACE_READY" then
        Offhand:HidePopup("OFFHAND_WORKSPACE_READY")
    end
    if Offhand._gamepadSafePopup and Offhand._gamepadSafePopup.popupKey then return false end
    request.automatic = true
    offered = request
    if not Confirm(request) then offered = nil; return false end
    return true
end

function library:HasDisplayOffer()
    return offered ~= nil
end

-- A linked working slot is intentionally distinct from the legacy Mainhand
-- designation. Keep that designation intact for recovery after unlinking.
function library:HandlesDisplaySetup()
    if offered then return true end
    local _, active = self:DisplayRequest()
    return active == true
end

local function Populate(_, root)
    if not Offhand.db or not Offhand.db.enabled or not library:Available() then return end
    local manager = EditModeManagerFrame
    if not manager or not manager.editModeActive or manager.layoutApplyInProgress then return end
    root:CreateDivider()
    local menu = root:CreateButton(L.LAYOUT_LIBRARY_TITLE)
    if pending then
        menu:CreateButton(L.LAYOUT_LIBRARY_CANCEL, function() pending = nil end)
    end
    local entries, reason, missing = library:List()
    if not entries then
        menu:CreateButton(L["LAYOUT_LIBRARY_" .. reason:upper()]):SetEnabled(false)
        return
    end
    if missing then
        menu:CreateButton(L.LAYOUT_LIBRARY_RESTORE:format(missing), function() Choose("load", missing) end)
    end
    menu:CreateButton(L.WORKSPACE_PROFILE_NEW, function() Choose("create") end)
    menu:CreateButton(L.LAYOUT_LIBRARY_IMPORT_BUTTON, function() Choose("import") end)
    if #entries == 0 then return end
    menu:CreateDivider()
    local manage = menu:CreateButton(L.LAYOUT_LIBRARY_MANAGE)
    local panels = Offhand.WorkspaceProfiles and Offhand.WorkspaceProfiles:DisplayPanels() or {}
    menu:SetScrollMode(360)
    manage:SetScrollMode(360)
    for _, entry in ipairs(entries) do
        local name = entry.name
        local item = manage:CreateButton(name)
        if entry.matches and entry.mode then
            local link = item:CreateButton(entry.mode == "span" and L.LAYOUT_LIBRARY_SPAN or L.LAYOUT_LIBRARY_SINGLE)
            link:SetScrollMode(320)
            link:CreateButton(L.LAYOUT_LIBRARY_HUD_ONLY, function() Choose("link", name) end)
            for _, panel in ipairs(panels) do
                local id = panel.id
                link:CreateButton(panel.name, function() Choose("link", name, id) end)
            end
        end
        if entry.linked then
            item:CreateButton(L.LAYOUT_LIBRARY_UNLINK_BUTTON, function() Choose("unlink", name) end)
        end
        item:CreateButton(L.WORKSPACE_PROFILE_RENAME, function() Choose("rename", name) end)
        item:CreateButton(L.PROFILES_BTN_DELETE, function() Choose("delete", name) end)
        local label = entry.active and L.LAYOUT_LIBRARY_ACTIVE:format(name) or name
        if entry.linked then label = L.LAYOUT_LIBRARY_LINKED:format(label) end
        local button = menu:CreateButton(label, function() Choose("load", name) end)
        if not entry.matches then
            button:SetEnabled(false)
            button:SetTooltip(function(tooltip)
                GameTooltip_SetTitle(tooltip, L.LAYOUT_LIBRARY_MISMATCH)
            end)
        end
    end
end

EventRegistry:RegisterCallback("EditMode.Enter", function()
    library:DismissDisplayOffer()
    pending = nil
    library:BeginEdit()
end, library)
EventRegistry:RegisterCallback("EditMode.SavedLayouts", function()
    pending = nil
    library:Saved()
end, library)
EventRegistry:RegisterCallback("EditMode.Exit", function()
    library:EndEdit()
    local request = pending
    pending = nil
    if request and not InCombatLockdown() then
        C_Timer.After(0, function()
            if not EditModeManagerFrame.editModeActive and not InCombatLockdown() then Confirm(request) end
        end)
    end
end, library)
Menu.ModifyMenu("MENU_EDIT_MODE_MANAGER", Populate)
