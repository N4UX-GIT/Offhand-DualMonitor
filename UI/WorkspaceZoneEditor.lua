local _, Offhand = ...
if not Offhand.isForever then return end

local function Round(n) return math.floor(n+.5) end

local function PixelRatio(physical, units)
    return physical and units and physical > 0 and units > 0 and physical/units or 1
end

-- Work in positive distances from the left/top of the usable workspace.
-- Edges and centers take precedence over nearby grid lines.
local function Snap(layout, distance, origin, travel, pixels)
    if not layout.snapGrid or (IsShiftKeyDown and IsShiftKeyDown()) then return distance end
    if travel then
        local closest = Round(distance * 2 / math.max(.001,travel)) * travel / 2
        if math.abs(distance-closest)*pixels <= 4 then return closest end
    end
    local step = (layout.gridSize or 16)/pixels
    return Round((origin+distance)/step)*step-origin
end

function Offhand.BuildZoneOverlay(Text, Button, labels, options)
    local zones, L = Offhand.WorkspaceZones, Offhand.L
    local controls = Offhand.UIControls
    local CreateFrame = controls.CreateFrame
    local overlay = CreateFrame("Frame", "OffhandZoneEditor", UIParent)
    overlay:SetAllPoints(UIParent)
    overlay:SetFrameStrata("FULLSCREEN_DIALOG")
    overlay:EnableMouse(false)
    overlay:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, overlay:GetName()) end

    local session, drag, panelDrag, Draw
    local outlines, handles = {}, {}
    local function Fill(frame, layer, r, g, b, a)
        local texture = frame:CreateTexture(nil, layer)
        texture:SetAllPoints(frame)
        texture:SetColorTexture(r, g, b, a)
        return texture
    end
    local toolbar = CreateFrame("Frame", nil, overlay)
    toolbar:SetSize(520, 94)
    toolbar:SetFrameLevel(overlay:GetFrameLevel()+4)
    Fill(toolbar,"BACKGROUND",.06,.08,.12,.96)
    toolbar:EnableMouse(true)
    local status = Text(toolbar,L.WORKSPACE_ZONES_OVERLAY_HELP,12,-10,496)
    local actions = CreateFrame("Frame",nil,toolbar)
    local apply, cancel
    local function SetStatus(message)
        status:SetText(message)
        local start = 18 + controls.FitCompactParagraph(status, message, 496)
        actions:SetPoint("TOPLEFT",toolbar,"TOPLEFT",12,-start)
        actions:SetSize(496,160)
        apply:SetPoint("TOPLEFT", toolbar, "TOPLEFT", 144, -start-164)
        cancel:SetPoint("TOPLEFT", toolbar, "TOPLEFT", 266, -start-164)
        toolbar:SetHeight(start+200)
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
    for _, event in ipairs({"PLAYER_REGEN_DISABLED","DISPLAY_SIZE_CHANGED","UI_SCALE_CHANGED","PLAYER_LEAVING_WORLD"}) do
        overlay:RegisterEvent(event)
    end
    overlay:SetScript("OnEvent",function() overlay:Hide() end)

    apply = Button(toolbar,APPLY or L.WORKSPACE_ZONES_APPLY,112,-56,110,function()
        if not Current() then overlay:Hide(); return end
        StopDrag()
        local ok, err, panel = zones:Apply(session.draft)
        if ok then
            overlay:Hide()
            Offhand.WorkspaceOptions:Refresh()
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
    local function Redraw()
        if not Current() then overlay:Hide(); return end
        SetStatus(L.WORKSPACE_ZONES_OVERLAY_HELP)
        Draw()
    end
    local function Toggle(field)
        if not Current() then return end
        session.draft[field] = not session.draft[field]
        Redraw()
    end
    local grid = Button(actions,L.WORKSPACE_ZONES_GRID,0,0,112,function() Toggle("showGrid") end)
    local snap = Button(actions,L.WORKSPACE_ZONES_SNAP,118,0,112,function() Toggle("snapGrid") end)
    local step = Button(actions,"",236,0,76,function()
        if not Current() then return end
        local size = session.draft.gridSize or 16
        session.draft.gridSize = size == 64 and 8 or size*2
        Redraw()
    end)
    local fit = Button(actions,L.WORKSPACE_ZONES_FIT_BAGS,318,0,178,function()
        if not Current() then return end
        local ok, err, panel = zones:FitBackpack(session.draft,Offhand.Viewport:GetMetrics())
        if not ok then SetStatus(string.format(L[err],labels[panel])); return end
        session.selected = "ContainerFrameCombinedBags"
        Redraw()
    end)
    local info = Text(actions,"",0,-37,384)
    local detail = Text(actions,"",0,-61,384)
    local function Move(x, y)
        if not Current() or not session.rect then return end
        zones:Offset(session.draft,session.rect,x,y)
        Redraw()
    end
    local function Field(axis, x)
        Text(actions,axis,x,-116,18)
        local box = CreateFrame("EditBox",nil,actions,"InputBoxTemplate")
        box:SetPoint("TOPLEFT",actions,"TOPLEFT",x+25,-109)
        box:SetSize(58,24)
        box:SetAutoFocus(false)
        box:SetNumeric(true)
        box:SetMaxLetters(5)
        box:SetScript("OnEnterPressed",function(self)
            local value = tonumber(self:GetText())
            self:ClearFocus()
            if not Current() then return end
            if not value then Redraw()
            elseif axis=="X" then Move(value/session.px,nil)
            else Move(nil,value/session.py) end
        end)
        box:SetScript("OnEscapePressed",function(self) self:ClearFocus(); overlay:Hide() end)
        return box
    end
    local xBox, yBox = Field("X",0), Field("Y",186)
    local xLimit, yLimit = Text(actions,"",90,-116,94), Text(actions,"",276,-116,100)
    local pins = {}
    for i=0,8 do
        local col, row = i%3, math.floor(i/3)
        local pin = Button(actions,"o",390+col*36,-44-row*33,34,function()
            if not Current() or not session.rect then return end
            zones:Align(session.draft,session.selected,col/2,row/2)
            Redraw()
        end)
        pins[i+1] = pin
    end
    local function Highlight(button,on)
        if on then button:LockHighlight() else button:UnlockHighlight() end
    end
    local function UpdateTools()
        local draft, name, r = session.draft, session.selected, session.rect
        Highlight(grid,draft.showGrid)
        Highlight(snap,draft.snapGrid)
        step:SetText((draft.gridSize or 16).." px")
        local bagPath = zones:Assigned(draft,"ContainerFrameCombinedBags")
        fit:SetEnabled(bagPath ~= nil and #bagPath>1)
        local mark = draft.placements and draft.placements[name]
        local x,y = mark and mark.x or 0, mark and mark.y or 0
        for i,pin in ipairs(pins) do
            pin:SetEnabled(r~=nil)
            local active = r and x*2==(i-1)%3 and y*2==math.floor((i-1)/3)
            Highlight(pin,active)
            pin:SetText(active and "+" or "o")
        end
        xBox:EnableMouse(r~=nil and r.freeX*session.px>=.5)
        yBox:EnableMouse(r~=nil and r.freeY*session.py>=.5)
        xBox:SetText(r and tostring(Round(r.dx*session.px)) or "")
        yBox:SetText(r and tostring(Round(r.dy*session.py)) or "")
        xLimit:SetText(r and ("/ "..Round(r.freeX*session.px).." px") or "")
        yLimit:SetText(r and ("/ "..Round(r.freeY*session.py).." px") or "")
        info:SetText(r and string.format("%s   %d x %d px",labels[name],Round(r.width*session.px),
            Round(r.height*session.py)) or labels[name] or L.WORKSPACE_ZONES_EMPTY)
        detail:SetText(session.warning or (r and L.WORKSPACE_ZONES_OFFSETS or L.WORKSPACE_ZONES_SELECT))
    end
    if overlay.SetPropagateKeyboardInput then
        overlay:EnableKeyboard(true)
        overlay:SetScript("OnKeyDown",function(self,key)
            if InCombatLockdown() then return end
            local focused = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
            local r = Current() and session.rect
            local dx = key=="LEFT" and -1 or key=="RIGHT" and 1
            local dy = key=="UP" and -1 or key=="DOWN" and 1
            local move = r and not drag and not panelDrag and not focused and (dx or dy)
            self:SetPropagateKeyboardInput(not move)
            if move then Move(dx and r.dx+dx/session.px,dy and r.dy+dy/session.py) end
        end)
    end
    local lines = {}
    local guideX, guideY = overlay:CreateTexture(nil,"ARTWORK"), overlay:CreateTexture(nil,"ARTWORK")
    guideX:SetColorTexture(1,.78,.2,.92)
    guideY:SetColorTexture(1,.78,.2,.92)
    local function DrawGrid(left,bottom,right,top)
        local size = session.draft.gridSize or 16
        local count = 0
        local function Line(x,y,w,h)
            count = count+1
            local line = lines[count]
            if not line then
                line = overlay:CreateTexture(nil,"BACKGROUND")
                line:SetColorTexture(.76,.91,1,.25)
                lines[count]=line
            end
            line:SetPoint("BOTTOMLEFT",overlay,"BOTTOMLEFT",x,y)
            line:SetSize(w,h)
            line:Show()
        end
        if session.draft.showGrid then
            for x=left+size/session.px,right,size/session.px do Line(x,bottom,1/session.px,top-bottom) end
            for y=top-size/session.py,bottom,-size/session.py do Line(left,y,right-left,1/session.py) end
        end
        for i=count+1,#lines do lines[i]:Hide() end
    end
    Draw = function()
        local metrics = Offhand.Viewport:GetMetrics()
        local leaves, dividers = zones:Bounds(session.draft,metrics)
        if not leaves then overlay:Hide(); return end
        session.dividers, session.leaves = dividers, leaves
        session.px = PixelRatio(metrics.physicalWidth,metrics.screenWidth)
        session.py = PixelRatio(metrics.physicalHeight,metrics.screenHeight)
        local left, top, right, bottom = leaves[1][1], leaves[1][4], leaves[1][3], leaves[1][2]
        session.left, session.top = left, top
        session.rect, session.warning = nil, nil
        guideX:Hide()
        guideY:Hide()
        for index, leaf in ipairs(leaves) do
            local frame = outlines[index]
            Place(frame,leaf[1],leaf[2],leaf[3],leaf[4])
            local name = leaf.panel
            local selected = name and name==session.selected
            if name and not drag then
                local measure = zones:MeasurePanel(name)
                session.sizes[name] = measure and measure.frame:IsShown() and measure or nil
            end
            local measure = session.sizes[name]
            local rect, err, shortX, shortY
            if measure then rect,err,shortX,shortY = zones:Geometry(measure,leaf,session.draft) end
            if selected then session.rect = rect end
            if err then
                session.warning = string.format(L[err],labels[name])
                if shortX and shortY then
                    session.warning = string.format(L.WORKSPACE_ZONES_SHORT,labels[name],
                        math.ceil(shortX*session.px),math.ceil(shortY*session.py))
                end
            end
            for side,line in ipairs(frame.lines) do
                if side<=2 then line:SetHeight(1/session.py) else line:SetWidth(1/session.px) end
                if err then line:SetColorTexture(1,.24,.18,1)
                else line:SetColorTexture(.44,.79,.91,.85) end
            end
            if selected and rect then
                Place(frame.ghost,rect.left,rect.top-rect.height,rect.left+rect.width,rect.top)
                if drag and drag.rect and session.draft.snapGrid and not (IsShiftKeyDown and IsShiftKeyDown()) then
                    if rect.freeX>.001 and math.abs(rect.dx-rect.freeX/2)<.001 then
                        guideX:SetPoint("BOTTOMLEFT",overlay,"BOTTOMLEFT",(leaf[1]+leaf[3])/2,leaf[2])
                        guideX:SetSize(1/session.px,leaf[4]-leaf[2])
                        guideX:Show()
                    end
                    if rect.freeY>.001 and math.abs(rect.dy-rect.freeY/2)<.001 then
                        guideY:SetPoint("BOTTOMLEFT",overlay,"BOTTOMLEFT",leaf[1],(leaf[2]+leaf[4])/2)
                        guideY:SetSize(leaf[3]-leaf[1],1/session.py)
                        guideY:Show()
                    end
                end
            else frame.ghost:Hide() end
            Highlight(frame.panel,selected)
            local width = math.max(1, leaf[3] - leaf[1] - 16)
            frame.label:SetWidth(width)
            if leaf.panel then frame.label:Hide() else frame.label:Show() end
            frame.panel:SetWidth(math.min(210, width))
            frame.panel:SetText(labels[leaf.panel] or "")
            if leaf.panel then frame.panel:Show() else frame.panel:Hide() end
            left, top, right = math.min(left,leaf[1]), math.max(top,leaf[4]), math.max(right,leaf[3])
            bottom = math.min(bottom,leaf[2])
        end
        if not drag then DrawGrid(left,bottom,right,top) end
        UpdateTools()
        local gameLeft, gameRight = metrics.gameLeft or left, metrics.gameRight or right
        toolbar:SetPoint("TOP",overlay,"BOTTOMLEFT",(gameLeft+gameRight)/2,(metrics.gameTop or top)-8)
        for index, handle in ipairs(handles) do
            local divider = dividers[index]
            if not divider then handle:Hide()
            elseif divider.axis == "x" then
                Place(handle,divider.at-5,divider.bottom,divider.at+5,divider.top)
                handle.line:SetSize(1/session.px,divider.top-divider.bottom)
                handle.grip:SetSize(6,math.min(36,divider.top-divider.bottom))
            else
                Place(handle,divider.left,divider.at-5,divider.right,divider.at+5)
                handle.line:SetSize(divider.right-divider.left,1/session.py)
                handle.grip:SetSize(math.min(36,divider.right-divider.left),6)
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
        if drag.rect then
            local r = drag.rect
            local dx, dy = Cursor("x")-drag.x, drag.y-Cursor("y")
            local x = dx==0 and r.dx or Snap(session.draft,r.dx+dx,r.left-r.dx-session.left,r.freeX,session.px)
            local y = dy==0 and r.dy or Snap(session.draft,r.dy+dy,session.top-r.top-r.dy,r.freeY,session.py)
            if drag.lastX ~= x or drag.lastY ~= y then
                drag.lastX,drag.lastY=x,y
                zones:Offset(session.draft,r,x,y)
                Draw()
            end
            return
        end
        local divider = drag.divider
        local position = divider.at+Cursor(divider.axis)-drag.cursor
        local horizontal = divider.axis=="x"
        local direction = horizontal and 1 or -1
        local origin = horizontal and (divider.first-session.left) or (session.top-divider.first)
        local length = math.abs(divider.last-divider.first)
        local snapped = Snap(session.draft,(position-divider.first)*direction,origin,length,
            horizontal and session.px or session.py)
        if zones:ResizeDivider(session.draft,divider,divider.first+direction*snapped) then
            if status:GetText() ~= L.WORKSPACE_ZONES_OVERLAY_HELP then
                SetStatus(L.WORKSPACE_ZONES_OVERLAY_HELP)
            end
            Draw()
        end
    end
    local function Release()
        if not drag then return end
        Track()
        StopDrag()
        if Current() then Draw() end
    end
    local function Draggable(button, begin)
        button:RegisterForDrag("LeftButton")
        button:SetScript("OnMouseDown",function(self,key)
            if key~="LeftButton" or not Current() then return end
            StopDrag()
            drag=begin(self)
        end)
        button:SetScript("OnDragStart",function(self)
            if not drag or drag.handle~=self then return end
            drag.active=true
            self:SetScript("OnUpdate",Track)
            Track()
        end)
        button:SetScript("OnDragStop",Release)
        button:SetScript("OnMouseUp",function(_,key) if key=="LeftButton" then Release() end end)
    end
    for index = 1, zones.maxZones do
        local frame = CreateFrame("Frame",nil,overlay)
        frame:EnableMouse(false)
        Fill(frame,"BACKGROUND",.12,.25,.33,.14)
        frame.lines = {}
        local ghost = CreateFrame("Button",nil,frame)
        frame.ghost = ghost
        ghost:SetFrameLevel(overlay:GetFrameLevel()+1)
        Fill(ghost,"BACKGROUND",.12,.65,.49,.13)
        Draggable(ghost,function(self)
            if session.rect then return {handle=self,rect=session.rect,x=Cursor("x"),y=Cursor("y")} end
        end)
        for side, points in ipairs({{"TOPLEFT","TOPRIGHT"},{"BOTTOMLEFT","BOTTOMRIGHT"},
            {"TOPLEFT","BOTTOMLEFT"},{"TOPRIGHT","BOTTOMRIGHT"}}) do
            local line = frame:CreateTexture(nil,"ARTWORK")
            line:SetPoint(points[1],frame,points[1]); line:SetPoint(points[2],frame,points[2])
            frame.lines[side] = line
            local edge = ghost:CreateTexture(nil,"ARTWORK")
            edge:SetPoint(points[1],ghost,points[1]); edge:SetPoint(points[2],ghost,points[2])
            edge:SetColorTexture(.32,1,.65,1)
            if side<=2 then edge:SetHeight(1) else edge:SetWidth(1) end
        end
        frame.label = Text(frame,L.WORKSPACE_ZONES_EMPTY,8,-9,1)
        local panel = Button(frame,"",8,-8,152,function()
            if not Current() then return end
            session.selected = session.leaves[index].panel
            xBox:ClearFocus()
            yBox:ClearFocus()
            Redraw()
        end)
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
                        session.selected=session.draft.nodes[leaf.path]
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
            for _,key in ipairs({"line","grip"}) do
                local texture = handle:CreateTexture(nil,"ARTWORK")
                texture:SetPoint("CENTER",handle,"CENTER",0,0)
                texture:SetColorTexture(.25,.81,1,.95)
                handle[key] = texture
            end
            Fill(handle,"HIGHLIGHT",.62,.87,.96,.3)
            Draggable(handle,function(self)
                local divider=session.dividers[index]
                if divider then return {handle=self,divider=divider,cursor=Cursor(divider.axis)} end
            end)
            handles[index]=handle
        end
    end

    return function(draft)
        local db = Offhand.db
        if not db or not db.enabled or InCombatLockdown()
            or not zones:Bounds(draft,Offhand.Viewport:GetMetrics()) then return end
        overlay:Hide()
        session={draft=zones:Copy(draft),applied=zones:Layout(),db=db,sizes={},
            profile=db.workspaceProfiles and db.workspaceProfiles.active}
        if options.Close then options:Close() end
        SetStatus(L.WORKSPACE_ZONES_OVERLAY_HELP)
        if overlay.SetPropagateKeyboardInput then overlay:SetPropagateKeyboardInput(true) end
        overlay:Show()
        Draw()
    end
end
