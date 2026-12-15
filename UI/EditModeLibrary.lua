-- Extend the tagged dropdown with actions, not fake Blizzard layout IDs.
local _, Offhand = ...
local library, L = Offhand.EditModeLibrary, Offhand.L
if not library or not EventRegistry or not Menu or not Menu.ModifyMenu then return end

local pending
local function Report(code)
    Offhand:Print(L["LAYOUT_LIBRARY_" .. code:upper()])
end

local function Accept(frame, request)
    local name
    if request.action == "create" or request.action == "rename" then
        local input = frame.EditBox or frame.editBox
        name = input and input:GetText()
    end
    local ok, code = library:Commit(request, name)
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
    local key = "OFFHAND_LAYOUT_LIBRARY_" .. action:upper()
    StaticPopupDialogs[key] = {
        text = L["LAYOUT_LIBRARY_" .. action:upper()],
        button1 = action == "import" and ACCEPT or L[labels[action]], button2 = CANCEL, timeout = 0, hideOnEscape = true,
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
    if not Offhand:ShowPopup(key, argument, nil, request) then Report("unavailable") end
end

local function Choose(action, name)
    local request, reason = library:Prepare(action, name)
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
    menu:SetScrollMode(360)
    manage:SetScrollMode(360)
    for _, entry in ipairs(entries) do
        local name = entry.name
        local item = manage:CreateButton(name)
        item:CreateButton(L.WORKSPACE_PROFILE_RENAME, function() Choose("rename", name) end)
        item:CreateButton(L.PROFILES_BTN_DELETE, function() Choose("delete", name) end)
        local label = entry.active and L.LAYOUT_LIBRARY_ACTIVE:format(name) or name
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
