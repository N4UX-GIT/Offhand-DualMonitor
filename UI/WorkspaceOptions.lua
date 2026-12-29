local _,Offhand=...
local UI={}
Offhand.WorkspaceOptions=UI

-- The planner, routing rules, and saved-window list all use the client menu.
-- On clients with the classic menu API, close our popup with its owning control.
local legacyMenu, menuOwner
local function OpenChoices(button, entries, get, set)
    if MenuUtil and MenuUtil.CreateContextMenu then
        MenuUtil.CreateContextMenu(button, function(_, root)
            for _, entry in ipairs(entries) do
                if get then
                    root:CreateRadio(entry.label, function(id) return get() == id end, set, entry.id)
                else
                    local id = entry.id
                    root:CreateButton(entry.label, function() set(id) end)
                end
            end
        end)
    elseif UIDropDownMenu_Initialize and UIDropDownMenu_AddButton and ToggleDropDownMenu then
        legacyMenu = legacyMenu or CreateFrame("Frame", "OffhandPanelRoutingMenu", UIParent, "UIDropDownMenuTemplate")
        menuOwner = button
        UIDropDownMenu_Initialize(legacyMenu, function()
            for _, entry in ipairs(entries) do
                local id = entry.id
                UIDropDownMenu_AddButton({text = entry.label, notCheckable = not get,
                    checked = get and get() == id, func = function() set(id) end}, 1)
            end
        end, "MENU")
        ToggleDropDownMenu(1, nil, legacyMenu, "cursor", 0, 0)
    end
end

local function OnMenuOwnerHide(button)
    if legacyMenu and menuOwner == button and CloseDropDownMenus and
        (UIDROPDOWNMENU_OPEN_MENU == legacyMenu or UIDROPDOWNMENU_OPEN_MENU == legacyMenu:GetName()) then CloseDropDownMenus() end
    if menuOwner == button then menuOwner = nil end
end

local function MenuArrow(button)
    local arrow = button:CreateTexture(nil, "ARTWORK")
    arrow:SetSize(16, 16)
    arrow:SetPoint("RIGHT", button, "RIGHT", -5, 0)
    arrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
    local text = button:GetFontString()
    if text then text:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -23, 2) end
end

Offhand.ChoiceMenu = {Open = OpenChoices, OwnerHidden = OnMenuOwnerHide, AddArrow = MenuArrow}

local function BuildPlacementPreview(parent, getGroup, Text, Button, Report, options)
    local routing, L, C = Offhand.WorkspaceRouting, Offhand.L, Offhand.UIControls
    local box = C.CreateFrame("Frame", nil, parent)
    local plan, group, expanded, ghost, drag, ratio, priorError
    local function Metrics() return Offhand.Viewport and Offhand.Viewport:GetMetrics() end
    local function DestinationLabel(id, metrics)
        if id == "MAINHAND" then return L.WORKSPACE_ROUTE_MAINHAND end
        for i, region in ipairs(metrics.workspaceRegions or {}) do
            if region.id == id then return string.format(L.WORKSPACE_PLAN_REGION, i) end
        end
        return L.WORKSPACE_PLAN_OFFHAND
    end
    local source = Text(box, "", 12, 0, 628)
    local function Stop()
        if not drag then return end
        drag = nil
        ghost:SetScript("OnUpdate", nil)
    end
    local function Reset()
        Stop()
        plan, priorError, expanded = nil, nil, false
    end
    local toggle = Button(box, L.WORKSPACE_PLAN_EDIT, 12, 0, 304, function()
        if expanded then Reset() else expanded = true end
        UI:Refresh()
    end)
    local starter = Button(box, "", 328, 0, 310, function(self)
        local db = Offhand.db
        local profile = type(db.workspaceProfiles) == "table" and db.workspaceProfiles.active
        local metrics = Metrics()
        local rules = routing:StarterRules(metrics)
        local name = routing:StarterName(rules)
        if not name then Report(false, "WORKSPACE_PLAN_UNAVAILABLE"); return end
        if name ~= self:GetText() then Report(false, "WORKSPACE_PLAN_CHANGED"); return end
        local lines = {L.WORKSPACE_PLAN_STARTER_HELP, ""}
        for _, group in ipairs(routing:GetGroups()) do
            if rules[group.id] then
                lines[#lines+1] = string.format(L.WORKSPACE_PLAN_ASSIGNMENT, L[group.label], DestinationLabel(rules[group.id], metrics))
            end
        end
        lines[#lines+1] = ""
        lines[#lines+1] = L.WORKSPACE_PLAN_PRESET
        options:Confirm(table.concat(lines, "\n"), function()
            if db ~= Offhand.db or profile ~= (type(db.workspaceProfiles) == "table" and db.workspaceProfiles.active) then
                Report(false, "WORKSPACE_PLAN_CHANGED")
            else
                local ok, result = routing:ApplyStarter(Metrics(), rules)
                if ok and Offhand.Print then Offhand:Print(L.WORKSPACE_PROFILE_ACTIVE, result) end
                Report(ok, result)
            end
        end)
    end)
    local body = C.CreateFrame("Frame", nil, box)
    local help = Text(body, "", 12, 0, 628)
    local board = C.CreateFrame("Frame", nil, body)
    local function Fill(widget, layer, r, g, b)
        local texture = widget:CreateTexture(nil, layer)
        texture:SetPoint("TOPLEFT", widget, "TOPLEFT")
        texture:SetPoint("BOTTOMRIGHT", widget, "BOTTOMRIGHT")
        texture:SetTexture("Interface\\Buttons\\WHITE8X8")
        texture:SetVertexColor(r, g, b, 1)
    end
    local function Visible(widget, show)
        if show then widget:Show() else widget:Hide() end
    end
    Fill(board, "BACKGROUND", 0.12, 0.16, 0.21)
    local outlines = {}
    local function Outline()
        local frame = C.CreateFrame("Frame", nil, board)
        frame:EnableMouse(false)
        for index, side in ipairs({{"TOPLEFT","TOPRIGHT"}, {"BOTTOMLEFT","BOTTOMRIGHT"},
            {"TOPLEFT","BOTTOMLEFT"}, {"TOPRIGHT","BOTTOMRIGHT"}}) do
            local line = frame:CreateTexture(nil, "ARTWORK")
            line:SetTexture("Interface\\Buttons\\WHITE8X8")
            line:SetVertexColor(0.65, 0.78, 0.82, 1)
            line:SetPoint(side[1], frame, side[1])
            line:SetPoint(side[2], frame, side[2])
            if index <= 2 then line:SetHeight(1) else line:SetWidth(1) end
        end
        frame.label = Text(frame, "", 3, -3, 1)
        frame.label:SetWordWrap(false)
        return frame
    end
    local function DrawPeers(peers)
        for index, peer in ipairs(peers) do
            local frame = outlines[index] or Outline()
            outlines[index] = frame
            frame:SetPoint("TOPLEFT", board, "TOPLEFT", (peer.x-plan.left)*ratio, (peer.y-plan.top)*ratio)
            frame:SetSize(peer.width*ratio, peer.height*ratio)
            frame.label:SetWidth(math.max(1, peer.width*ratio-6))
            frame.label:SetText(L[peer.label])
            frame:Show()
        end
        for i = #peers+1, #outlines do outlines[i]:Hide() end
    end
    ghost = C.CreateFrame("Button", nil, board)
    Fill(ghost, "ARTWORK", 0.16, 0.57, 0.71)
    ghost:RegisterForDrag("LeftButton")
    local function Draw()
        ghost:ClearAllPoints()
        ghost:SetPoint("TOPLEFT", board, "TOPLEFT", (plan.x-plan.left)*ratio, (plan.y-plan.top)*ratio)
        -- An oversized window is clipped to this thumbnail. Canvas chooses
        -- the actual fit and destination when the player next opens it.
        ghost:SetSize(math.max(3, math.min(plan.width, plan.right-plan.x)*ratio),
            math.max(3, math.min(plan.height, plan.y-plan.bottom)*ratio))
    end
    local function Track()
        if not drag or not drag.active then return end
        local db = Offhand.db
        if drag.plan ~= plan or plan.db ~= db or not db
            or plan.profile ~= (type(db.workspaceProfiles) == "table" and db.workspaceProfiles.active)
            or (InCombatLockdown and InCombatLockdown()) then
            Stop()
            return
        end
        local x, y = GetCursorPosition()
        local divisor = board:GetEffectiveScale()*ratio
        routing:MovePlan(plan, drag.left+(x-drag.x)/divisor, drag.top+(y-drag.y)/divisor)
        Draw()
    end
    ghost:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" then return end
        Stop()
        if not plan or (InCombatLockdown and InCombatLockdown()) then return end
        -- WoW waits for pointer travel before OnDragStart. Keep the original grab point.
        local x, y = GetCursorPosition()
        drag = {plan=plan, x=x, y=y, left=plan.x, top=plan.y}
    end)
    ghost:SetScript("OnDragStart", function()
        if not drag then return end
        drag.active = true
        ghost:SetScript("OnUpdate", Track)
        Track()
    end)
    local function Release()
        Track()
        Stop()
    end
    ghost:SetScript("OnMouseUp", function(_, button) if button == "LeftButton" then Release() end end)
    ghost:SetScript("OnDragStop", Release)
    ghost:SetScript("OnHide", Stop)
    local target = Button(body, "", 12, 0, 304, function(button)
        if not plan then return end
        local m = Metrics()
        if not m then return end
        local draft = plan
        local values = {{id = "MAINHAND", label = L.WORKSPACE_ROUTE_MAINHAND}}
        for _, region in ipairs(m.workspaceRegions or {}) do
            values[#values+1] = {id = region.id, label = DestinationLabel(region.id, m)}
        end
        if #values == 1 then values[2] = {id = "WORKSPACE", label = L.WORKSPACE_PLAN_OFFHAND} end
        OpenChoices(button, values, function() return plan and plan.target end, function(id)
            if plan ~= draft or id == draft.target then return end
            Stop()
            plan, priorError = routing:BeginPlan(group, Metrics(), id)
            UI:Refresh()
        end)
    end)
    target:SetScript("OnHide", OnMenuOwnerHide)
    MenuArrow(target)
    local apply = Button(body, L.WORKSPACE_PLAN_APPLY, 328, 0, 144, function()
        local ok, err, owner = routing:ApplyPlan(plan, Metrics())
        Reset()
        Report(ok, err, owner)
    end)
    local cancel = Button(body, CANCEL or L.REGION_SCALE_CANCEL, 480, 0, 158, function()
        Reset()
        UI:Refresh()
    end)
    local mapSettings = Button(box, L.MAP_SETTINGS, 12, 0, 304, function()
        if options.ShowMapSettings then options:ShowMapSettings() end
    end)
    box:SetScript("OnHide", Reset)
    box:SetScript("OnShow", function() UI:Refresh() end)
    function box:Layout(metrics, y)
        self:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -y)
        if group ~= getGroup() then Reset(); group = getGroup() end
        local current = routing:GetPlacement(group, metrics)
        local owner = routing:GetPreviewMapOwner(group)
        local compat = Offhand.CanvasCompatibility
        local facts = owner and compat.GetWorldMapOwnerFacts and compat.GetWorldMapOwnerFacts(owner)
        local placementHelp = facts and facts.placementHelpKey
        local summary = current and L[current.source] or L.WORKSPACE_PLAN_UNAVAILABLE
        if current and current.source == "WORKSPACE_PLAN_MANUAL" and not current.rule then summary = L.WORKSPACE_PLAN_SAVED end
        local zoneMap = group == "map" and Offhand.WorkspaceZones
            and Offhand.WorkspaceZones:HasPanel("WorldMapFrame", metrics)
        if zoneMap then
            Reset()
            summary = L.WORKSPACE_ZONES_MAP_PLACEMENT
        elseif owner then
            Reset()
            summary = placementHelp and L[placementHelp] or string.format(L.WORKSPACE_PLAN_MAP_OWNER, owner)
        elseif current and current.source ~= "WORKSPACE_PLAN_AUTO" then
            summary = string.format(summary, DestinationLabel(current.target, metrics))
            if current.missing then summary = summary.." ("..string.format(L.WORKSPACE_MISSING_REGION, current.missing)..")" end
        end
        source:SetText(summary)
        local offset = C.FitCompactParagraph(source, summary, 628)+6
        toggle:SetText(expanded and (CLOSE or L.REGION_SCALE_CANCEL) or L.WORKSPACE_PLAN_EDIT)
        toggle:SetPoint("TOPLEFT", self, "TOPLEFT", 12, -offset)
        Visible(toggle, not owner and not zoneMap)
        local showMapSettings = (zoneMap or placementHelp) and options.ShowMapSettings
        Visible(mapSettings, showMapSettings)
        mapSettings:SetPoint("TOPLEFT", self, "TOPLEFT", 12, -offset)
        starter:SetPoint("TOPLEFT", self, "TOPLEFT", 328, -offset)
        local starterName = routing:StarterName(routing:StarterRules(metrics))
        starter:SetText(starterName or "")
        Visible(starter, starterName ~= nil)
        local rowHeight = math.max(26, C.MeasureWrappedText(toggle:GetFontString(), L.WORKSPACE_PLAN_EDIT, 286, 14)+8,
            starterName and C.MeasureWrappedText(starter:GetFontString(), starterName, 292, 14)+8 or 0)
        rowHeight = math.max(rowHeight, showMapSettings and C.MeasureWrappedText(mapSettings:GetFontString(), L.MAP_SETTINGS, 286, 14)+8 or 0)
        toggle:SetHeight(rowHeight); starter:SetHeight(rowHeight); mapSettings:SetHeight(rowHeight)
        if (not owner and not zoneMap) or showMapSettings or starterName then offset = offset+rowHeight+6 end
        if expanded then
            if not plan then plan, priorError = routing:BeginPlan(group, metrics) end
            local message = plan and L.WORKSPACE_PLAN_HELP or L[priorError]
            local peers = plan and routing:GetPlanPeers(plan, metrics)
            if peers and #peers > 0 then
                local names = {}
                for _, peer in ipairs(peers) do names[#names+1] = L[peer.label] end
                message = message.." "..string.format(L.WORKSPACE_PLAN_PEERS, table.concat(names,", "))
            end
            if plan and plan.fallback then message = message.." "..L.WORKSPACE_PLAN_FIT
            elseif plan and plan.overflow then message = message.." "..L.WORKSPACE_PLAN_OVERFLOW end
            help:SetText(message)
            local bodyY = C.FitCompactParagraph(help, message, 628)+8
            Visible(board, plan)
            Visible(target, plan); Visible(apply, plan)
            Visible(cancel, plan)
            if plan then
                ratio = math.min(600/(plan.right-plan.left), 144/(plan.top-plan.bottom))
                board:SetSize((plan.right-plan.left)*ratio, (plan.top-plan.bottom)*ratio)
                board:SetPoint("TOPLEFT", body, "TOPLEFT", 12, -bodyY)
                DrawPeers(peers)
                Draw()
                bodyY = bodyY + (plan.top-plan.bottom)*ratio + 8
                target:SetText(L.WORKSPACE_ROUTE_DESTINATION.."  "..DestinationLabel(plan.target, metrics))
                target:SetPoint("TOPLEFT", body, "TOPLEFT", 12, -bodyY)
                apply:SetPoint("TOPLEFT", body, "TOPLEFT", 328, -bodyY)
            end
            cancel:SetPoint("TOPLEFT", body, "TOPLEFT", 480, -bodyY)
            local actionsHeight = plan and math.max(26, C.MeasureWrappedText(cancel:GetFontString(), cancel:GetText(), 140, 14)+8) or 0
            if plan then
                actionsHeight = math.max(actionsHeight, C.MeasureWrappedText(apply:GetFontString(), apply:GetText(), 126, 14)+8,
                    C.MeasureWrappedText(target:GetFontString(), target:GetText(), 286, 14)+8)
                target:SetHeight(actionsHeight); apply:SetHeight(actionsHeight)
            end
            if plan then cancel:SetHeight(actionsHeight) end
            body:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -offset)
            body:SetSize(650, bodyY+actionsHeight+4)
            offset = offset+bodyY+actionsHeight+4
        end
        Visible(body, expanded)
        self:SetSize(650, offset)
        return offset
    end
    return box
end

local function BuildZoneOverlay(Text, Button, labels, options)
    local zones, L = Offhand.WorkspaceZones, Offhand.L
    local controls = Offhand.UIControls
    local CreateFrame = controls.CreateFrame
    local overlay = CreateFrame("Frame", "OffhandZoneEditor", UIParent)
    overlay:SetAllPoints(UIParent)
    overlay:SetFrameStrata("FULLSCREEN_DIALOG")
    overlay:EnableMouse(false)
    overlay:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, overlay:GetName()) end

    local session, drag, panelDrag
    local outlines, handles = {}, {}
    local function Fill(frame, layer, r, g, b, a)
        local texture = frame:CreateTexture(nil, layer)
        texture:SetAllPoints(frame)
        texture:SetColorTexture(r, g, b, a)
        return texture
    end
    local toolbar = CreateFrame("Frame", nil, overlay)
    toolbar:SetSize(460, 94)
    toolbar:SetFrameLevel(overlay:GetFrameLevel()+4)
    Fill(toolbar,"BACKGROUND",.06,.08,.12,.96)
    local status = Text(toolbar,L.WORKSPACE_ZONES_OVERLAY_HELP,12,-10,436)
    local apply, cancel
    local function SetStatus(message)
        status:SetText(message)
        local buttonTop = 18 + controls.FitCompactParagraph(status, message, 436)
        apply:SetPoint("TOPLEFT", toolbar, "TOPLEFT", 112, -buttonTop)
        cancel:SetPoint("TOPLEFT", toolbar, "TOPLEFT", 238, -buttonTop)
        toolbar:SetHeight(buttonTop + 36)
    end
    local function Current()
        local db = Offhand.db
        return session and db == session.db and db.enabled and zones:Layout() == session.applied
            and (db.workspaceProfiles and db.workspaceProfiles.active) == session.profile
            and not InCombatLockdown()
    end
    local function StopDrag()
        if drag then drag.handle:SetScript("OnUpdate",nil); drag=nil end
    end
    overlay:SetScript("OnHide",function()
        StopDrag()
        panelDrag, session = nil, nil
    end)
    for _, event in ipairs({"PLAYER_REGEN_DISABLED","DISPLAY_SIZE_CHANGED","UI_SCALE_CHANGED"}) do
        overlay:RegisterEvent(event)
    end
    overlay:SetScript("OnEvent",function() overlay:Hide() end)

    apply = Button(toolbar,APPLY or L.WORKSPACE_ZONES_APPLY,112,-56,110,function()
        if not Current() then overlay:Hide(); return end
        StopDrag()
        local ok, err, panel = zones:Apply(session.draft)
        if ok then
            overlay:Hide()
            UI:Refresh()
        else
            SetStatus(string.format(L[err],labels[panel] or L.WORKSPACE_ZONES_TITLE))
        end
    end)
    cancel = Button(toolbar,CANCEL or L.REGION_SCALE_CANCEL,238,-56,110,function() overlay:Hide() end)

    local function Place(frame,left,bottom,right,top)
        frame:SetPoint("BOTTOMLEFT",overlay,"BOTTOMLEFT",left,bottom)
        frame:SetSize(math.max(1,right-left),math.max(1,top-bottom))
        frame:Show()
    end
    local function Draw()
        local metrics = Offhand.Viewport:GetMetrics()
        local leaves, dividers = zones:Bounds(session.draft,metrics)
        if not leaves then overlay:Hide(); return end
        session.dividers, session.leaves = dividers, leaves
        local left, top, right = leaves[1][1], leaves[1][4], leaves[1][3]
        for index, leaf in ipairs(leaves) do
            local frame = outlines[index]
            Place(frame,leaf[1],leaf[2],leaf[3],leaf[4])
            local width = math.max(1, leaf[3] - leaf[1] - 16)
            frame.label:SetWidth(width)
            if leaf.panel then frame.label:Hide() else frame.label:Show() end
            frame.panel:SetWidth(math.min(210, width))
            frame.panel:SetText(labels[leaf.panel] or "")
            if leaf.panel then frame.panel:Show() else frame.panel:Hide() end
            left, top, right = math.min(left,leaf[1]), math.max(top,leaf[4]), math.max(right,leaf[3])
        end
        local gameLeft, gameRight = metrics.gameLeft or left, metrics.gameRight or right
        toolbar:SetPoint("TOP",overlay,"BOTTOMLEFT",(gameLeft+gameRight)/2,(metrics.gameTop or top)-8)
        for index, handle in ipairs(handles) do
            local divider = dividers[index]
            if not divider then handle:Hide()
            elseif divider.axis == "x" then
                Place(handle,divider.at-5,divider.bottom,divider.at+5,divider.top)
            else
                Place(handle,divider.left,divider.at-5,divider.right,divider.at+5)
            end
        end
        for index = #leaves+1, #outlines do outlines[index]:Hide() end
    end

    local function Cursor(axis)
        local x,y = GetCursorPosition()
        return (axis=="x" and x or y)/UIParent:GetEffectiveScale()
    end
    local function Track()
        if not drag or not drag.active then return end
        if not Current() then overlay:Hide(); return end
        local divider = drag.divider
        if zones:ResizeDivider(session.draft,divider,divider.at+Cursor(divider.axis)-drag.cursor) then
            if status:GetText() ~= L.WORKSPACE_ZONES_OVERLAY_HELP then
                SetStatus(L.WORKSPACE_ZONES_OVERLAY_HELP)
            end
            Draw()
        end
    end
    local function Release() Track(); StopDrag() end
    for index = 1, zones.maxZones do
        local frame = CreateFrame("Frame",nil,overlay)
        frame:EnableMouse(false)
        Fill(frame,"BACKGROUND",.12,.25,.33,.14)
        for side, points in ipairs({{"TOPLEFT","TOPRIGHT"},{"BOTTOMLEFT","BOTTOMRIGHT"},
            {"TOPLEFT","BOTTOMLEFT"},{"TOPRIGHT","BOTTOMRIGHT"}}) do
            local line = frame:CreateTexture(nil,"ARTWORK")
            line:SetPoint(points[1],frame,points[1]); line:SetPoint(points[2],frame,points[2])
            line:SetColorTexture(.44,.79,.91,.95)
            if side<=2 then line:SetHeight(2) else line:SetWidth(2) end
        end
        frame.label = Text(frame,L.WORKSPACE_ZONES_EMPTY,8,-9,1)
        local panel = Button(frame,"",8,-8,152,function() end)
        panel:SetFrameLevel(overlay:GetFrameLevel()+2)
        panel:RegisterForDrag("LeftButton")
        panel:SetScript("OnDragStart",function(self)
            if not Current() then return end
            local leaf = session.leaves[index]
            if leaf and leaf.panel then
                panelDrag = leaf.path
                self:LockHighlight()
            end
        end)
        panel:SetScript("OnDragStop",function(self)
            self:UnlockHighlight()
            local source = panelDrag
            panelDrag = nil
            if not source or not Current() then return end
            local x, y = Cursor("x"), Cursor("y")
            for _, leaf in ipairs(session.leaves) do
                if x >= leaf[1] and x < leaf[3] and y >= leaf[2] and y < leaf[4] then
                    if zones:SwapDraft(session.draft,source,leaf.path) then
                        SetStatus(L.WORKSPACE_ZONES_OVERLAY_HELP)
                        Draw()
                    end
                    return
                end
            end
        end)
        panel:SetScript("OnHide",function(self) self:UnlockHighlight() end)
        frame.panel = panel
        outlines[index] = frame
        if index<zones.maxZones then
            local handle = CreateFrame("Button",nil,overlay)
            handle:SetFrameLevel(overlay:GetFrameLevel()+3)
            Fill(handle,"ARTWORK",.16,.55,.70,.85)
            Fill(handle,"HIGHLIGHT",.62,.87,.96,.8)
            handle:RegisterForDrag("LeftButton")
            handle:SetScript("OnMouseDown",function(self,button)
                if button~="LeftButton" or not Current() then return end
                StopDrag()
                local divider=session.dividers[index]
                if divider then drag={handle=self,divider=divider,cursor=Cursor(divider.axis)} end
            end)
            handle:SetScript("OnDragStart",function(self)
                if not drag or drag.handle~=self then return end
                drag.active=true
                self:SetScript("OnUpdate",Track)
                Track()
            end)
            handle:SetScript("OnDragStop",Release)
            handle:SetScript("OnMouseUp",function(_,button) if button=="LeftButton" then Release() end end)
            handles[index]=handle
        end
    end

    return function(draft)
        local db = Offhand.db
        if not db or not db.enabled or InCombatLockdown()
            or not zones:Bounds(draft,Offhand.Viewport:GetMetrics()) then return end
        overlay:Hide()
        session={draft=zones:Copy(draft),applied=zones:Layout(),db=db,
            profile=db.workspaceProfiles and db.workspaceProfiles.active}
        if options.Close then options:Close() end
        SetStatus(L.WORKSPACE_ZONES_OVERLAY_HELP)
        overlay:Show()
        Draw()
    end
end

function UI.Build(tabs,card,options)
    local L=Offhand.L
    local Controls=Offhand.UIControls
    local CreateFrame=Controls.CreateFrame
    local refreshers={}
    local function Text(parent,value,x,y,width)
        local f=parent:CreateFontString(nil,"ARTWORK","GameFontHighlightSmall")
        f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y);f:SetWidth(width);f:SetJustifyH("LEFT")
        if f.SetWordWrap then f:SetWordWrap(true) end
        f:SetText(value);return f
    end
    local function Button(parent,label,x,y,width,action)
        local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
        b:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y);b:SetSize(width,26);b:SetText(label)
        b:SetScript("OnClick",action);return b
    end
    local function Report(ok,err,detail)
        if not ok and err and Offhand.Print then
            Offhand:Print(detail and string.format(L[err], detail) or L[err] or err)
        end
        UI:Refresh()
    end
    local function Choice(parent,x,y,width,choices,get,set,missingLabel)
        local b
        local function Values() return type(choices)=="function" and choices() or choices end
        local function Update()
            local value=get();local label
            for _,entry in ipairs(Values()) do if entry.id==value then label=entry.label or entry.name end end
            b:SetText((label or missingLabel or string.format(L.WORKSPACE_MISSING_REGION,tostring(value))).."  >")
            if Offhand.SetTooltip then Offhand:SetTooltip(b,L.WORKSPACE_NEXT_CHOICE,L.WORKSPACE_NEXT_CHOICE_HELP) end
        end
        b=Button(parent,"",x,y,width,function()
            local values=Values();local current=get();local index=0
            if #values==0 then Report(false,"WORKSPACE_PROFILE_INVALID");return end
            for i,entry in ipairs(values) do if entry.id==current then index=i end end
            local value=values[index%#values+1].id
            Report(set(value));Update()
        end)
        refreshers[#refreshers+1]=Update;return b
    end
    local function Regions()
        local m=Offhand.Viewport and Offhand.Viewport:GetMetrics()
        return m and m.workspaceRegions or {}
    end

    local learning
    if Offhand.LearnedAddonWindows and Offhand.LearnedAddonWindows.supportsPlacement and Offhand.AddonWindowSelection then
        learning = card(tabs.panels, L.LEARN_WINDOW_MODE_TITLE, 128,
            L.LEARN_WINDOW_HELP_OVERVIEW, L.LEARN_WINDOW_HELP_STEPS, L.LEARN_WINDOW_HELP_ELIGIBLE)
        local learnDesc = Text(learning, L.LEARN_WINDOW_CARD_DESC, 12, -34, 628)
        local learnList = Text(learning, "", 12, 0, 628)
        if learnList.SetTextColor then learnList:SetTextColor(0.76, 0.78, 0.84) end
        local learnBtn = Button(learning, L.LEARN_WINDOW_SELECT, 12, 0, 306, function()
            Offhand.AddonWindowSelection:Toggle(true)
        end)
        local forget = Button(learning, L.LEARN_WINDOW_FORGET_SAVED, 328, 0, 310, function(button)
            local db = Offhand.db
            local records = db and db.learnedAddonWindows
            local entries = {}
            for _, name in ipairs(Offhand.LearnedAddonWindows:ListNames()) do
                entries[#entries+1] = {id = name, label = name}
            end
            OpenChoices(button, entries, nil, function(name)
                if db ~= Offhand.db or not records or not records[name] then return end
                local record = records[name]
                options:Confirm(string.format(L.LEARN_WINDOW_CONFIRM_FORGET, name), function()
                    if db == Offhand.db and db.learnedAddonWindows == records and records[name] == record then
                        if Offhand.LearnedAddonWindows:ForgetName(name) then Offhand:Print(L.LEARN_WINDOW_FORGOTTEN, name) end
                        UI:Refresh()
                    end
                end)
            end)
        end)
        forget:SetScript("OnHide", OnMenuOwnerHide)
        if Offhand.SetTooltip then
            Offhand:SetTooltip(learnBtn, L.BINDING_NAME_OFFHAND_LEARN_WINDOW, L.LEARN_WINDOW_HELP)
        end
        refreshers[#refreshers + 1] = function()
            local ready = Offhand.LearnedAddonWindows:GetSelectionMetrics() ~= nil
            local description = ready and L.LEARN_WINDOW_CARD_DESC or L.LEARN_WINDOW_UNAVAILABLE
            learnDesc:SetText(description)
            learnBtn:SetEnabled(ready)
            local names = Offhand.LearnedAddonWindows and Offhand.LearnedAddonWindows.ListNames
                and Offhand.LearnedAddonWindows:ListNames() or {}
            local listText = string.format(L.LEARN_WINDOW_LIST,
                #names > 0 and table.concat(names, ", ") or (NONE or "None"))
            learnList:SetText(listText)
            local listHeight = Controls.FitCompactParagraph(learnList, listText, 628)
            local btnTop = 42 + Controls.FitCompactParagraph(learnDesc, description, 628)
            local btnHeight = Controls.MeasureWrappedText and math.max(26,
                Controls.MeasureWrappedText(learnBtn:GetFontString(), L.LEARN_WINDOW_SELECT, 286, 14) + 8,
                Controls.MeasureWrappedText(forget:GetFontString(), L.LEARN_WINDOW_FORGET_SAVED, 290, 14) + 8) or 26
            learnBtn:ClearAllPoints()
            learnBtn:SetPoint("TOPLEFT", learning, "TOPLEFT", 12, -btnTop)
            learnBtn:SetHeight(btnHeight)
            forget:SetPoint("TOPLEFT", learning, "TOPLEFT", 328, -btnTop)
            forget:SetHeight(btnHeight)
            if #names > 0 then forget:Show() else forget:Hide() end
            learnList:ClearAllPoints()
            learnList:SetPoint("TOPLEFT", learning, "TOPLEFT", 12, -btnTop - btnHeight - 10)
            learning:SetHeight(btnTop + btnHeight + 18 + listHeight)
            if learning.onSizingChanged then learning.onSizingChanged() end
        end
    end

    local scanner = Offhand.AddonScanner and Offhand.AddonScanner:BuildOptions(tabs.panels, card, Text, Button)
    if scanner then refreshers[#refreshers + 1] = function() scanner:Refresh() end end

    local profiles=card(tabs.panels,L.WORKSPACE_PROFILES_TITLE,140,
        L.WORKSPACE_PROFILES_HELP,L.WORKSPACE_PRESETS_WORKFLOW)
    local profileHelp=Text(profiles,L.WORKSPACE_PROFILES_HELP,12,-34,628)
    local activeTop=46+Controls.FitCompactParagraph(profileHelp,L.WORKSPACE_PROFILES_HELP,628)
    local active=Text(profiles,"",12,-activeTop,628)
    local profileBody=CreateFrame("Frame",nil,profiles)
    local collapsedHeight=activeTop+68
    profileBody:SetPoint("TOPLEFT",profiles,"TOPLEFT",0,-collapsedHeight)
    local workflow=Text(profileBody,L.WORKSPACE_PRESETS_WORKFLOW,12,0,628)
    local controlsTop=Controls.FitCompactParagraph(workflow,L.WORKSPACE_PRESETS_WORKFLOW,628)+12
    local nameHelp=Text(profileBody,L.WORKSPACE_PROFILE_NAME_HELP,18,-controlsTop-119,620)
    local bodyHeight=controlsTop+133+Controls.FitCompactParagraph(nameHelp,L.WORKSPACE_PROFILE_NAME_HELP,620)
    profileBody:SetSize(662,bodyHeight)
    local expanded=false
    local disclosure
    local input
    disclosure=Button(profiles,L.ADVANCED_SHOW,12,-activeTop-28,310,function()
        expanded=not expanded
        disclosure:SetText(expanded and L.ADVANCED_HIDE or L.ADVANCED_SHOW)
        if expanded then
            profileBody:Show()
        else
            input:ClearFocus()
            profileBody:Hide()
        end
        profiles:SetHeight(collapsedHeight+(expanded and bodyHeight or 0))
        if profiles.onSizingChanged then profiles.onSizingChanged(expanded) end
    end)
    profileBody:Hide()
    profiles:SetHeight(collapsedHeight)
    local selected
    local function ProfileChoices()
        local entries = {}
        for _, entry in ipairs(Offhand.WorkspaceProfiles:List()) do
            entries[#entries + 1] = { id = entry.id, label = entry.name or entry.id }
        end
        return entries
    end
    local picker=Button(profileBody,"",12,-controlsTop,390,function(self)
        local values = ProfileChoices()
        if #values == 0 then Report(false, "WORKSPACE_PROFILE_INVALID"); return end
        if (MenuUtil and MenuUtil.CreateContextMenu)
            or (UIDropDownMenu_Initialize and UIDropDownMenu_AddButton and ToggleDropDownMenu) then
            OpenChoices(self, values, function() return selected end, function(id)
                selected = id
                UI:Refresh()
            end)
        else
            local index = 0
            for i, entry in ipairs(values) do if entry.id == selected then index = i end end
            selected = values[index % #values + 1].id
            UI:Refresh()
        end
    end)
    picker:SetScript("OnHide", OnMenuOwnerHide)
    MenuArrow(picker)
    input=CreateFrame("EditBox",nil,profileBody,"InputBoxTemplate")
    input:SetPoint("TOPLEFT",profileBody,"TOPLEFT",18,-controlsTop-40);input:SetSize(380,26);input:SetAutoFocus(false)
    input:SetMaxLetters(96);input:SetScript("OnEscapePressed",function(self)self:ClearFocus()end)
    local create=Button(profileBody,L.WORKSPACE_PROFILE_NEW,12,-controlsTop-82,122,function()
        local ok,err=Offhand.WorkspaceProfiles:Create(input:GetText())
        if ok then local _,id=Offhand.WorkspaceProfiles:List();selected=id end
        Report(ok,err);input:ClearFocus()
    end)
    local save=Button(profileBody,L.WORKSPACE_PROFILE_SAVE,140,-controlsTop-82,122,function()Report(Offhand.WorkspaceProfiles:Save())end)
    local load=Button(profileBody,L.PROFILES_BTN_LOAD or L.WORKSPACE_PROFILE_LOAD,268,-controlsTop-82,122,function()Report(Offhand.WorkspaceProfiles:Activate(selected))end)
    local rename=Button(profileBody,L.WORKSPACE_PROFILE_RENAME,396,-controlsTop-82,122,function()Report(Offhand.WorkspaceProfiles:Rename(selected,input:GetText()))end)
    local delete=Button(profileBody,L.WORKSPACE_PROFILE_DELETE,524,-controlsTop-82,122,function()
        local id=selected
        options:Confirm(L.WORKSPACE_PROFILE_DELETE_CONFIRM,function()Report(Offhand.WorkspaceProfiles:Delete(id))end)
    end)
    table.insert(refreshers,1,function()
        local list,current=Offhand.WorkspaceProfiles:List();local exists=false
        for _,entry in ipairs(list) do if entry.id==selected then exists=true end end
        if not exists then selected=current end
        local name=""
        for _,entry in ipairs(list) do if entry.id==current then name=entry.name end end
        active:SetText(string.format(L.WORKSPACE_PROFILE_ACTIVE,name))
        local selectedName
        for _, entry in ipairs(list) do if entry.id == selected then selectedName = entry.name or entry.id end end
        picker:SetText(selectedName or name or "")
        create:SetEnabled(current~=nil);save:SetEnabled(current~=nil)
        load:SetEnabled(selected~=nil and selected~=current);rename:SetEnabled(selected~=nil)
        delete:SetEnabled(selected~=nil and selected~=current and selected~="default")
    end)

    local routing=card(tabs.panels,L.WORKSPACE_ROUTING_TITLE,144,
        L.WORKSPACE_ROUTING_HELP,L.WORKSPACE_ROUTING_SCOPE,L.WORKSPACE_PLAN_EDIT,L.WORKSPACE_PLAN_STARTER)
    local routingHelp=Text(routing,L.WORKSPACE_ROUTING_HELP,12,-34,628)
    local routeBody=CreateFrame("Frame",nil,routing)
    local function Destinations()
        local values={{id="AUTO",label=L.WORKSPACE_ROUTE_AUTO},{id="MAINHAND",label=L.WORKSPACE_ROUTE_MAINHAND}}
        for index,r in ipairs(Regions()) do values[#values+1]={id=r.id,label=string.format(L.WORKSPACE_REGION_NUMBER,index)} end
        return values
    end
    local groups=Offhand.WorkspaceRouting:GetGroups()
    local panels,panelLabels={},{}
    for _,group in ipairs(groups) do
        local label=L[group.label]
        panels[#panels+1]={id=group.id,label=label}
        panelLabels[group.id]=label
    end
    local panel=panels[1] and panels[1].id
    local function Destination()
        local routes=Offhand.db and Offhand.db.workspacePanelRoutes
        return type(routes)=="table" and routes[panel] or "AUTO"
    end
    local function Dropdown(x,width,values,get,set)
        local button=Button(routeBody,"",x,0,width,function(self)
            OpenChoices(self,values(),get,set)
        end)
        button:SetScript("OnHide", OnMenuOwnerHide)
        MenuArrow(button)
        return button
    end
    local panelTitle=Text(routeBody,L.WORKSPACE_ROUTE_PANEL_TYPE,12,0,196)
    local destinationTitle=Text(routeBody,L.WORKSPACE_ROUTE_DESTINATION,218,0,260)
    local panelChoice=Dropdown(12,196,function() return panels end,function() return panel end,function(id)
        panel=id
        UI:Refresh()
    end)
    local destinationChoice=Dropdown(218,260,Destinations,Destination,function(value)
        Report(Offhand.WorkspaceRouting:SetRule(panel,value~="AUTO" and value or nil))
    end)
    local resetRoute=Button(routeBody,L.WORKSPACE_ROUTE_RESET,488,0,158,function()
        local id=panel
        options:Confirm(panelLabels[id].."\n\n"..L.WORKSPACE_ROUTE_RESET_CONFIRM,function()
            Report(Offhand.WorkspaceRouting:ResetManual(id))
        end)
    end)
    local planner
    if Offhand.WorkspaceRegions and Offhand.CanvasPersistence and Offhand.WorkspaceRouting.BeginPlan then
        planner=BuildPlacementPreview(routeBody,function() return panel end,Text,Button,Report,options)
    end
    local routingHeight
    refreshers[#refreshers+1]=function()
        local metrics=Offhand.Viewport and Offhand.Viewport:GetMetrics()
        local custom=metrics and #(metrics.workspaceRegions or {})>0
        local standard=planner and metrics and not metrics.workspaceRegions and (metrics.workspaceWidth or 0)>0
        local available=panel and metrics and metrics.isSpanned and (custom or standard)
        local description=L[available and (custom and "WORKSPACE_ROUTING_HELP" or "WORKSPACE_PLAN_STANDARD")
            or planner and "WORKSPACE_PLAN_NEEDS_SPAN" or "WORKSPACE_CUSTOM_REQUIRED"]
        if available then description = description .. " " .. L.WORKSPACE_ROUTING_SCOPE end
        routingHelp:SetText(description)
        local height=34+Controls.FitCompactParagraph(routingHelp,description,628)+14
        if available then
            local label=panelLabels[panel]
            local destination=Destination()
            local targetLabel
            for _,entry in ipairs(Destinations()) do
                if entry.id==destination then targetLabel=entry.label;break end
            end
            targetLabel=targetLabel or string.format(L.WORKSPACE_MISSING_REGION,tostring(destination))
            panelChoice:SetText(label)
            destinationChoice:SetText(targetLabel)
            local rowTop=math.max(Controls.FitCompactParagraph(panelTitle,L.WORKSPACE_ROUTE_PANEL_TYPE,196),
                Controls.FitCompactParagraph(destinationTitle,L.WORKSPACE_ROUTE_DESTINATION,260))+5
            local rowHeight=26
            for _,button in ipairs({panelChoice,destinationChoice,resetRoute}) do
                rowHeight=math.max(rowHeight,Controls.MeasureWrappedText(button:GetFontString(),button:GetText(),button:GetWidth()-28,14)+8)
            end
            panelChoice:SetPoint("TOPLEFT",routeBody,"TOPLEFT",12,-rowTop)
            destinationChoice:SetPoint("TOPLEFT",routeBody,"TOPLEFT",218,-rowTop)
            resetRoute:SetPoint("TOPLEFT",routeBody,"TOPLEFT",488,-rowTop)
            panelChoice:SetHeight(rowHeight);destinationChoice:SetHeight(rowHeight);resetRoute:SetHeight(rowHeight)
            if custom and not (planner and Offhand.WorkspaceRouting:GetPreviewMapOwner(panel)) then
                destinationTitle:Show();destinationChoice:Show();resetRoute:Show()
            else
                destinationTitle:Hide();destinationChoice:Hide();resetRoute:Hide()
            end
            local bodyHeight=rowTop+rowHeight
            if planner then bodyHeight=bodyHeight+10+planner:Layout(metrics,bodyHeight+10) end
            routeBody:SetPoint("TOPLEFT",routing,"TOPLEFT",0,-height)
            routeBody:SetSize(662,bodyHeight)
            routeBody:Show()
            height=height+bodyHeight+14
        else
            routeBody:Hide()
        end
        if height~=routingHeight then
            routingHeight=height
            routing:SetHeight(height)
            if routing.onSizingChanged then routing.onSizingChanged() end
        end
    end

    local zoneCard, openZones
    if Offhand.WorkspaceZones then
        local zones = Offhand.WorkspaceZones
        zoneCard = card(tabs.panels,L.WORKSPACE_ZONES_TITLE,350,L.WORKSPACE_ZONES_HELP)
        local help = Text(zoneCard,L.WORKSPACE_ZONES_HELP,12,-34,628)
        local draft, applied, profile, selected
        local labels = {WorldMapFrame=L.WORKSPACE_ROUTE_MAP,ContainerFrameCombinedBags=L.WORKSPACE_ZONES_BAGS,
            CharacterFrame=L.WORKSPACE_ROUTE_CHARACTER,PlayerSpellsFrame=L.WORKSPACE_ROUTE_SPELLS,
            PrimaryChatWindow=L.WORKSPACE_ZONES_CHAT}
        local function Sync()
            local current = zones:Layout()
            if not draft or current ~= applied or profile ~= Offhand.db then
                applied, profile = current, Offhand.db
                draft = zones:Copy(current) or zones:Default()
                if not selected or type(draft.nodes[selected]) == "table" or draft.nodes[selected] == nil then
                    selected = zones:Leaves(draft)[1].path
                end
            end
            return applied
        end
        local function Complete(ok, err, name)
            Report(ok, err, err and err ~= "WORKSPACE_COMBAT" and (labels[name] or L.WORKSPACE_ZONES_TITLE) or nil)
        end
        local function Divider()
            Sync()
            return selected and draft.nodes[selected:sub(1,-2)]
        end
        local slider = Controls.CreateNativeSlider(zoneCard,L.WORKSPACE_ZONES_DIVIDER,20,80,1,
            function() local node=Divider(); return node and node.percent or 50 end,
            function(value) local node=Divider(); if node then node.percent=value; UI:Refresh() end end,"%.0f")
        slider:SetWidth(270)
        slider.applyLayout = function() end
        local spacing = Controls.CreateNativeSlider(zoneCard,L.WORKSPACE_ZONES_SPACING,0,zones.maxInset,1,
            function() Sync(); return zones:GetInset(draft) end,
            function(value)
                Sync()
                if not InCombatLockdown() then draft.inset = value end
            end,"%.0f",L.WORKSPACE_ZONES_SPACING,L.WORKSPACE_ZONES_SPACING_HELP)
        spacing:SetWidth(270)
        spacing.applyLayout = function() end
        local function Action(label, x, callback)
            return Button(zoneCard,label,x,0,146,callback)
        end
        local apply = Action(L.WORKSPACE_ZONES_APPLY,12,function() Complete(zones:Apply(draft)) end)
        local disable = Action(L.WORKSPACE_ZONES_DISABLE,168,function() Complete(zones:Disable()) end)
        local showOverlay = BuildZoneOverlay(Text,Button,labels,options)
        openZones = function()
            Sync()
            showOverlay(draft)
        end
        local editOnScreen = Button(zoneCard,L.WORKSPACE_ZONES_EDIT_ON_SCREEN,12,0,300,openZones)
        local splitX = Action(L.WORKSPACE_ZONES_SPLIT_ACROSS,12,function()
            if zones:Split(draft,selected,"x") then selected=selected.."L"; UI:Refresh() end
        end)
        local splitY = Action(L.WORKSPACE_ZONES_SPLIT_DOWN,168,function()
            if zones:Split(draft,selected,"y") then selected=selected.."L"; UI:Refresh() end
        end)
        local remove = Action(L.WORKSPACE_ZONES_REMOVE,324,function()
            if zones:Remove(draft,selected) then selected=zones:Leaves(draft)[1].path; UI:Refresh() end
        end)
        local assign = Action(L.WORKSPACE_ZONES_ASSIGN,480,function(button)
            local choices={{id="EMPTY",label=L.WORKSPACE_ZONES_EMPTY}}
            for _, name in ipairs(zones.panelNames) do
                if zones:CanOffer(name) then choices[#choices+1]={id=name,label=labels[name]} end
            end
            local target, before = selected, draft
            OpenChoices(button,choices,function() return draft.nodes[target] or "EMPTY" end,function(name)
                if draft~=before or InCombatLockdown() then return end
                if name ~= "EMPTY" then
                    local other=zones:Assigned(draft,name)
                    if other then draft.nodes[other]=draft.nodes[target] end
                end
                draft.nodes[target] = name ~= "EMPTY" and name or false
                UI:Refresh()
            end)
        end)
        assign:SetScript("OnHide", OnMenuOwnerHide)
        MenuArrow(assign)
        local board=CreateFrame("Frame",nil,zoneCard)
        board:SetSize(628,144)
        local preview, dividers, dragFrom, dragDraft
        local function Cursor()
            local x,y=GetCursorPosition()
            local scale=board:GetEffectiveScale()
            return x/scale-board:GetLeft(),y/scale-board:GetBottom()
        end
        local buttons={}
        for index=1,zones.maxZones do
            local button=Button(board,"",0,0,100,function()
                local leaf=preview and preview[index]
                if leaf then selected=leaf.path; UI:Refresh() end
            end)
            button:RegisterForDrag("LeftButton")
            button:SetScript("OnDragStart",function()
                local leaf=preview and preview[index]
                if not InCombatLockdown() and leaf and leaf.panel then
                    dragFrom,dragDraft=leaf.path,draft
                end
            end)
            button:SetScript("OnDragStop",function()
                local source, sameDraft=dragFrom,dragDraft==draft
                dragFrom,dragDraft=nil,nil
                if not source or not sameDraft or type(draft.nodes[source])~="string"
                    or InCombatLockdown() then return end
                local x,y=Cursor()
                for _, leaf in ipairs(preview) do
                    if x>=leaf[1] and x<leaf[3] and y>=leaf[2] and y<leaf[4] then
                        if zones:SwapDraft(draft,source,leaf.path) then
                            selected=leaf.path
                            UI:Refresh()
                        end
                        break
                    end
                end
            end)
            buttons[index]=button
        end
        local dividersUI={}
        local function StopDivider(self) self:SetScript("OnUpdate",nil) end
        for index=1,zones.maxZones-1 do
            local handle=Button(board,"",0,0,6,function() end)
            handle:RegisterForDrag("LeftButton")
            handle:SetScript("OnDragStart",function(self)
                local divider=dividers[index]
                if not divider or InCombatLockdown() then return end
                local current=draft
                self:SetScript("OnUpdate",function()
                    if InCombatLockdown() or current~=draft then StopDivider(self); return end
                    local mouseX,mouseY=Cursor()
                    local at=divider.axis=="x" and mouseX or mouseY
                    if zones:ResizeDivider(draft,divider,at) then UI:Refresh() end
                end)
            end)
            handle:SetScript("OnDragStop",StopDivider)
            handle:SetScript("OnHide",StopDivider)
            dividersUI[index]=handle
        end
        local height
        refreshers[#refreshers+1] = function()
            local current=Sync()
            local metrics=Offhand.Viewport and Offhand.Viewport:GetMetrics()
            local available=zones:Bounds(draft,metrics) ~= nil
            local editable=available and not InCombatLockdown()
            local message=available and L.WORKSPACE_ZONES_HELP or L.WORKSPACE_ZONES_NEEDS_SPAN
            local row=34+Controls.FitCompactParagraph(help,message,628)+12
            help:SetText(message)
            editOnScreen:SetPoint("TOPLEFT",zoneCard,"TOPLEFT",12,-row)
            editOnScreen:SetEnabled(editable)
            row=row+34
            board:SetPoint("TOPLEFT",zoneCard,"TOPLEFT",12,-row)
            preview,dividers=zones:Leaves(draft,0,0,628,144)
            for index,handle in ipairs(dividersUI) do
                local node=dividers[index]
                if node then
                    if node.axis=="x" then
                        handle:SetPoint("TOPLEFT",board,"TOPLEFT",node.at-3,node.top-144)
                        handle:SetSize(6,node.top-node.bottom)
                    else
                        handle:SetPoint("TOPLEFT",board,"TOPLEFT",node.left,node.at-141)
                        handle:SetSize(node.right-node.left,6)
                    end
                    handle:SetEnabled(editable)
                    handle:Show()
                else
                    handle:Hide()
                end
            end
            for index, button in ipairs(buttons) do
                local leaf=preview[index]
                if leaf then
                    button:SetText(labels[leaf.panel] or L.WORKSPACE_ZONES_EMPTY)
                    button:SetPoint("TOPLEFT",board,"TOPLEFT",leaf[1],leaf[4]-144)
                    button:SetSize(math.max(2,leaf[3]-leaf[1]-3),math.max(2,leaf[4]-leaf[2]-3))
                    button:SetEnabled(editable)
                    if leaf.path == selected then button:LockHighlight() else button:UnlockHighlight() end
                    button:Show()
                else
                    button:Hide()
                end
            end
            for index,button in ipairs({splitX,splitY,remove,assign}) do
                button:SetPoint("TOPLEFT",zoneCard,"TOPLEFT",12+(index-1)*156,-row-152)
            end
            splitX:SetEnabled(editable and #preview<zones.maxZones)
            splitY:SetEnabled(editable and #preview<zones.maxZones)
            remove:SetEnabled(editable and selected~="A" and draft.nodes[selected]==false)
            assign:SetEnabled(editable)
            slider:SetPoint("TOPLEFT",zoneCard,"TOPLEFT",12,-row-219)
            slider:UpdateText()
            Controls.SetSliderEnabled(slider,editable and Divider() ~= nil)
            spacing:SetPoint("TOPLEFT",zoneCard,"TOPLEFT",12,-row-263)
            spacing:UpdateText()
            Controls.SetSliderEnabled(spacing,editable)
            apply:SetPoint("TOPLEFT",zoneCard,"TOPLEFT",324,-row-212)
            disable:SetPoint("TOPLEFT",zoneCard,"TOPLEFT",480,-row-212)
            apply:SetEnabled(editable)
            disable:SetEnabled(current ~= nil and not InCombatLockdown())
            if height ~= row+294 then
                height=row+294
                zoneCard:SetHeight(height)
                if zoneCard.onSizingChanged then zoneCard.onSizingChanged() end
            end
        end
        zoneCard:RegisterEvent("PLAYER_REGEN_DISABLED")
        zoneCard:RegisterEvent("PLAYER_REGEN_ENABLED")
        zoneCard:SetScript("OnEvent",function() if zoneCard:IsVisible() then UI:Refresh() end end)
        zoneCard:HookScript("OnHide",function() dragFrom,dragDraft=nil,nil end)
    end

    local sizing
    if Offhand.WorkspaceScaleControls then
        sizing=card(tabs.panels,L.REGION_SCALE_TITLE,140,L.REGION_SCALE_DETAILS)
        local control=Offhand.WorkspaceScaleControls:BuildAdvanced(sizing,628,true)
        control:SetPoint("TOPLEFT",sizing,"TOPLEFT",12,-34)
        sizing:SetHeight(control:GetHeight()+46)
        control.onResize=function(height,reveal)
            sizing:SetHeight(height+46)
            if sizing.onSizingChanged then sizing.onSizingChanged(reveal) end
        end
        refreshers[#refreshers+1]=function()control:Refresh()end
        control:Refresh()
    end

    local themeCard=card(tabs.appearance,L.WORKSPACE_THEMES_TITLE,342,
        L.WORKSPACE_THEMES_HELP,L.WORKSPACE_MEDIA_HELP)
    local themeHelp=Text(themeCard,L.WORKSPACE_THEMES_HELP,12,-34,628)
    local themeFooter=Text(themeCard,L.WORKSPACE_MEDIA_HELP,12,-286,628)
    local themeChoices={{id="INHERIT",label=L.WORKSPACE_THEME_INHERIT},
        {id="CLASSIC",label=L.THEME_CLASSIC},{id="BLIZZARD_SLATE",label=L.THEME_SLATE},
        {id="OBSIDIAN",label=L.THEME_OBSIDIAN},{id="PITCH_BLACK",label=L.THEME_PITCH_BLACK},
        {id="GNOMISH_TINKER",label=L.THEME_TINKER}}
    local regionRows={}
    local function MediaChoices()
        local choices={{id="INHERIT",label=L.WORKSPACE_MEDIA_INHERIT},
            {id="THEME",label=L.WORKSPACE_MEDIA_THEME},{id="IMAGE",label=L.WORKSPACE_MEDIA_IMAGE}}
        local assets=Offhand.UserMedia and Offhand.UserMedia:GetAssets() or {}
        if #assets>1 or assets[1] and assets[1].id~="shared" then
            for _,asset in ipairs(assets) do choices[#choices+1]={id="ASSET:"..asset.id,label=asset.name} end
        end
        return choices
    end
    local fitChoices={{id="INHERIT",label=L.WORKSPACE_MEDIA_FIT_INHERIT},
        {id="PACKAGE",label=L.USER_MEDIA_FIT_PACKAGE},{id="FILL",label=L.USER_MEDIA_FIT_FILL},
        {id="FIT",label=L.USER_MEDIA_FIT_FIT},{id="STRETCH",label=L.USER_MEDIA_FIT_STRETCH}}
    local function RegionSetting(i,key)
        local r=Regions()[i];local all=Offhand.db and Offhand.db.workspaceRegionThemes
        local settings=r and type(all)=="table" and all[r.id]
        return type(settings)=="table" and settings[key] or "INHERIT"
    end
    local maxRegions=Offhand.WorkspaceRegions and Offhand.WorkspaceRegions.MAX_WORKSPACES or 2
    for index=1,maxRegions do
        local i=index;local y=-90-(i-1)*104;local label=Text(themeCard,"",12,y-5,190)
        local button=Choice(themeCard,208,y,438,themeChoices,
            function()
                local r=Regions()[i];local all=Offhand.db and Offhand.db.workspaceRegionThemes
                local settings=r and type(all)=="table" and all[r.id]
                return type(settings)=="table" and settings.theme or "INHERIT"
            end,
            function(value)
                local r=Regions()[i];if not r then return false,"WORKSPACE_CUSTOM_REQUIRED" end
                return Offhand.Themes:SetRegionTheme(r.id,value~="INHERIT" and value or nil)
            end)
        local media=Choice(themeCard,12,y-34,310,MediaChoices,
            function()
                local mode=RegionSetting(i,"userMediaMode");local asset=RegionSetting(i,"userMediaAssetID")
                if mode=="IMAGE" and asset~="INHERIT" then
                    return type(asset)=="string" and "ASSET:"..asset or "INVALID_ASSET"
                end
                return mode
            end,
            function(value)
                local r=Regions()[i];if not r then return false,"WORKSPACE_CUSTOM_REQUIRED" end
                local assetID=value:match("^ASSET:(.+)$")
                local ok,err=Offhand.Themes:SetRegionMediaMode(r.id,assetID and "IMAGE" or value~="INHERIT" and value or nil)
                if not ok then return ok,err end
                return Offhand.Themes:SetRegionMediaAsset(r.id,assetID)
            end,L.WORKSPACE_MEDIA_MISSING)
        local fit=Choice(themeCard,332,y-34,314,fitChoices,
            function()return RegionSetting(i,"userMediaFitMode")end,
            function(value)
                local r=Regions()[i];if not r then return false,"WORKSPACE_CUSTOM_REQUIRED" end
                return Offhand.Themes:SetRegionMediaFit(r.id,value~="INHERIT" and value or nil)
            end)
        regionRows[i]={label=label,button=button,media=media,fit=fit}
    end
    local themeHeight
    refreshers[#refreshers+1]=function()
        local regions = Regions()
        local count = math.min(#regions, #regionRows)
        local help = count > 0 and L.WORKSPACE_THEMES_HELP or L.WORKSPACE_CUSTOM_REQUIRED
        themeHelp:SetText(help)
        local helpBottom = 34 + Controls.FitCompactParagraph(themeHelp, help, 628)
        local firstRowTop = math.max(90, helpBottom + 10)
        for i, row in ipairs(regionRows) do
            local visible = i <= count
            row.button:SetEnabled(visible)
            row.media:SetEnabled(visible)
            row.fit:SetEnabled(visible)
            if visible then
                local y = -(firstRowTop + (i - 1) * 104)
                row.label:SetText(string.format(L.WORKSPACE_REGION_NUMBER, i))
                row.label:SetPoint("TOPLEFT", themeCard, "TOPLEFT", 12, y - 5)
                row.button:SetPoint("TOPLEFT", themeCard, "TOPLEFT", 208, y)
                row.media:SetPoint("TOPLEFT", themeCard, "TOPLEFT", 12, y - 34)
                row.fit:SetPoint("TOPLEFT", themeCard, "TOPLEFT", 332, y - 34)
                row.label:Show()
                row.button:Show()
                row.media:Show()
                row.fit:Show()
            else
                row.label:Hide()
                row.button:Hide()
                row.media:Hide()
                row.fit:Hide()
            end
        end
        local bottom = helpBottom
        if count > 0 then
            local footerTop = firstRowTop + count * 104 - 12
            themeFooter:SetPoint("TOPLEFT", themeCard, "TOPLEFT", 12, -footerTop)
            themeFooter:Show()
            bottom = footerTop + Controls.FitCompactParagraph(themeFooter, L.WORKSPACE_MEDIA_HELP, 628)
        else
            themeFooter:Hide()
        end
        local height = bottom + 14
        if height ~= themeHeight then
            themeHeight = height
            themeCard:SetHeight(height)
            if themeCard.onSizingChanged then themeCard.onSizingChanged() end
        end
    end
    UI.refreshers=refreshers
    -- Resolve profile selection before its choice label is first rendered.
    local _,current=Offhand.WorkspaceProfiles:List();selected=current
    UI.controls={learning=learning,scanner=scanner,sizing=sizing,profiles=profiles,picker=picker,name=input,
        routing=routing,zones=zoneCard,openZones=openZones,themes=themeCard,regions=regionRows}
    UI:Refresh()
    return UI.controls
end
function UI:Refresh()
    for _,refresh in ipairs(self.refreshers or {}) do refresh() end
end
