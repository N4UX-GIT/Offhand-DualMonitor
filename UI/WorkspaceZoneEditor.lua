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
    toolbar:SetSize(600, 94)
    toolbar:SetFrameLevel(overlay:GetFrameLevel()+4)
    Fill(toolbar,"BACKGROUND",.06,.08,.12,.96)
    toolbar:EnableMouse(true)
    local title = toolbar:CreateFontString(nil,"ARTWORK","GameFontNormal")
    title:SetPoint("TOPLEFT",toolbar,"TOPLEFT",14,-11)
    title:SetWidth(260)
    title:SetJustifyH("LEFT")
    title:SetText(L.WORKSPACE_ZONES_TITLE)
    local subtitle = Text(toolbar,"",14,-31,268)
    local board = CreateFrame("Frame",nil,toolbar)
    board:SetPoint("TOP",toolbar,"TOP",0,-54)
    Fill(board,"BACKGROUND",.035,.089,.155,1)
    local status = Text(toolbar,L.WORKSPACE_ZONES_OVERLAY_HELP,14,-54,572)
    local actions = CreateFrame("Frame",nil,toolbar)
    local apply, cancel
    local messageHeight, boardHeight = 0,0
    local function LayoutToolbar()
        local start = 62+boardHeight
        actions:SetPoint("TOPLEFT",toolbar,"TOPLEFT",14,-start)
        actions:SetSize(572,112)
        status:SetPoint("TOPLEFT",toolbar,"TOPLEFT",14,-start-116)
        local row = start+126+messageHeight
        apply:SetPoint("TOPLEFT",toolbar,"TOPLEFT",354,-row)
        cancel:SetPoint("TOPLEFT",toolbar,"TOPLEFT",476,-row)
        toolbar:SetHeight(row+36)
    end
    local function SetStatus(message)
        status:SetText(message)
        messageHeight=controls.FitCompactParagraph(status,message,572)
        LayoutToolbar()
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
    local snap = Button(actions,L.WORKSPACE_ZONES_SNAP,0,0,100,function() Toggle("snapGrid") end)
    local step = Button(actions,"",0,0,76,function()
        if not Current() then return end
        local size = session.draft.gridSize or 16
        session.draft.gridSize = size == 64 and 8 or size*2
        Redraw()
    end)
    for i,control in ipairs({grid,snap,step}) do
        control:ClearAllPoints()
        control:SetPoint("TOPLEFT",toolbar,"TOPLEFT",({286,404,510})[i],-12)
        if control~=step then
            local indicator=control:CreateTexture(nil,"OVERLAY")
            indicator:SetPoint("BOTTOMLEFT",control,"BOTTOMLEFT",5,2)
            indicator:SetPoint("BOTTOMRIGHT",control,"BOTTOMRIGHT",-5,2)
            indicator:SetHeight(2)
            indicator:SetColorTexture(.2,.85,1,1)
            control.indicator=indicator
        end
    end
    local fit = Button(actions,L.WORKSPACE_ZONES_FIT_BAGS,0,-126,178,function()
        if not Current() then return end
        local ok, err, panel = zones:FitBackpack(session.draft,Offhand.Viewport:GetMetrics())
        if not ok then SetStatus(string.format(L[err],labels[panel])); return end
        session.selected = "ContainerFrameCombinedBags"
        Redraw()
    end)
    fit:ClearAllPoints()
    fit:SetPoint("TOPLEFT",apply,"TOPLEFT",-340,0)
    local info = Text(actions,"",0,-6,438)
    local detail = Text(actions,"",0,-32,438)
    local function Move(x, y)
        if not Current() or not session.rect then return end
        zones:Offset(session.draft,session.rect,x,y)
        Redraw()
    end
    local function Field(axis, x)
        Text(actions,axis,x,-86,18)
        local box = CreateFrame("EditBox",nil,actions,"InputBoxTemplate")
        box:SetPoint("TOPLEFT",actions,"TOPLEFT",x+25,-79)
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
    local xLimit, yLimit = Text(actions,"",90,-86,94), Text(actions,"",276,-86,100)
    local pins = {}
    for i=0,8 do
        local col, row = i%3, math.floor(i/3)
        local pin = Button(actions,"o",464+col*36,-6-row*33,34,function()
            if not Current() or not session.rect then return end
            zones:Align(session.draft,session.selected,col/2,row/2)
            Redraw()
        end)
        pins[i+1] = pin
    end
    local function Highlight(button,on)
        if on then button:LockHighlight() else button:UnlockHighlight() end
        if button.indicator then
            if on then button.indicator:Show() else button.indicator:Hide() end
        end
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
        info:SetText(r and string.format("%s   %d x %d px",session.names[name],Round(r.width*session.px),
            Round(r.height*session.py)) or labels[name] or L.WORLD_TEXT_PREVIEW)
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
    local liveLines, previewLines = {}, {}
    local cells, miniHandles = {}, {}
    local guideX, guideY = overlay:CreateTexture(nil,"ARTWORK"), overlay:CreateTexture(nil,"ARTWORK")
    guideX:SetColorTexture(1,.78,.2,.92)
    guideY:SetColorTexture(1,.78,.2,.92)
    -- One grid origin and pixel interval for the workspace and its scaled view.
    -- Reuse lines, and omit subdivisions that would merge at thumbnail scale.
    local function DrawGrid(parent,lines,left,bottom,w,h,sx,sy)
        local size = session.draft.gridSize or 16
        local dx,dy = size*sx/session.px,size*sy/session.py
        local visible = session.draft.showGrid
        if lines.visible==visible and lines.dx==dx and lines.dy==dy and lines.left==left
            and lines.bottom==bottom and lines.w==w and lines.h==h then return end
        lines.visible,lines.dx,lines.dy,lines.left,lines.bottom,lines.w,lines.h=visible,dx,dy,left,bottom,w,h
        local count = 0
        local function Line(x,y,width,height,major)
            count = count+1
            local line = lines[count]
            if not line then
                line = parent:CreateTexture(nil,"ARTWORK")
                lines[count]=line
            end
            if major then line:SetColorTexture(.23,.79,1,.62)
            else line:SetColorTexture(.22,.67,1,.32) end
            line:SetPoint("BOTTOMLEFT",parent,"BOTTOMLEFT",x,y)
            line:SetSize(width,height)
            line:Show()
        end
        if visible then
            local nx,ny=math.max(1,math.ceil(2/(dx*session.px))),math.max(1,math.ceil(2/(dy*session.py)))
            for i=nx,math.floor((w-1/session.px)/dx),nx do
                Line(left+i*dx,bottom,1/session.px,h,i%4==0)
            end
            for i=ny,math.floor((h-1/session.py)/dy),ny do
                Line(left,bottom+h-i*dy,w,1/session.py,i%4==0)
            end
        end
        for i=count+1,#lines do lines[i]:Hide() end
    end
    local function PanelName(name,measure)
        if not measure then return labels[name] end
        if measure.mapAPI and measure.mapOwner then return measure.mapOwner end
        if name=="ContainerFrameCombinedBags" and measure.frame~=_G[name] then
            local api=Offhand.CanvasCompatibility
            local owners=api and api.GetActiveBagOwners and api.GetActiveBagOwners()
            if owners and #owners==1 then return owners[1] end
        elseif measure.chat and Offhand.Bridges and Offhand.Bridges.FirstRoleOwner then
            return Offhand.Bridges:FirstRoleOwner("chat.workspaceZone") or labels[name]
        end
        return labels[name]
    end
    local colors = {
        WorldMapFrame={.10,.65,.92}, ContainerFrameCombinedBags={.95,.62,.23},
        PrimaryChatWindow={.48,.53,1}, CharacterFrame={.21,.82,.61}, PlayerSpellsFrame={.8,.44,.98},
    }
    local function Preview(metrics,left,bottom,right,top)
        local w,h=right-left,top-bottom
        local px,py=session.px,session.py
        local available=(metrics.gameTop or top)-(metrics.gameBottom or 0)
        local maxHeight=math.max(76,math.min(322,available-246-messageHeight))
        local factor=math.min(572/(w*px),maxHeight/(h*py))
        local sx,sy=px*factor,py*factor
        session.sx,session.sy=sx,sy
        boardHeight=h*sy
        board:SetSize(w*sx,boardHeight)
        LayoutToolbar()
        if toolbar.SetScale then
            local gameWidth=(metrics.gameRight or right)-(metrics.gameLeft or left)
            toolbar:SetScale(math.max(.25,math.min(1,(gameWidth-16)/600,(available-16)/toolbar:GetHeight())))
        end
        subtitle:SetText(string.format("%d x %d px   %s %d",Round((metrics.workspaceWidth or w)*px),
            Round((metrics.workspaceHeight or h)*py),L.WORKSPACE_ZONES_SPACING,zones:GetInset(session.draft)))
        if not drag then DrawGrid(board,previewLines,0,0,w*sx,boardHeight,sx,sy) end
        for i,cell in ipairs(cells) do
            local leaf=session.leaves[i]
            if not leaf then cell:Hide()
            else
                local name,r=leaf.panel,session.rects[i]
                local selected=name and name==session.selected
                local tint=colors[name] or {.27,.44,.58}
                local x,y=(leaf[1]-left)*sx,(leaf[4]-top)*sy
                local cw,ch=(leaf[3]-leaf[1])*sx,(leaf[4]-leaf[2])*sy
                cell:SetPoint("TOPLEFT",board,"TOPLEFT",x,y)
                cell:SetSize(cw,ch)
                cell:Show()
                cell.tint:SetColorTexture(tint[1],tint[2],tint[3],r and .12 or .06)
                local mark=cell.mark
                local mw,mh=cw,ch
                if r then
                    mw,mh=r.width*sx,r.height*sy
                    mark:SetPoint("TOPLEFT",cell,"TOPLEFT",(r.left-leaf[1])*sx,(r.top-leaf[4])*sy)
                else mark:SetPoint("TOPLEFT",cell,"TOPLEFT",0,0) end
                mark:SetSize(mw,mh)
                mark.tint:SetColorTexture(tint[1],tint[2],tint[3],r and .25 or .05)
                for side,edge in ipairs(mark.edges) do
                    if selected then edge:SetColorTexture(1,.8,.32,1)
                    else edge:SetColorTexture(tint[1],tint[2],tint[3],r and .96 or .46) end
                    if side<=2 then edge:SetHeight(selected and 2 or 1) else edge:SetWidth(selected and 2 or 1) end
                end
                local caption=mark.caption
                local dimensions=r and mw>=84 and mh>=46
                if mw>=44 and mh>=20 then
                    caption:SetWidth(mw-4)
                    caption:SetText(session.names[name] or L.WORKSPACE_ZONES_EMPTY)
                    caption:Show()
                    local textWidth=caption.GetStringWidth and caption:GetStringWidth() or mw
                    mark.badge:SetSize(math.min(mw-2,math.max(textWidth+16,dimensions and 98 or 0)),dimensions and 40 or 18)
                    mark.badge:Show()
                else caption:Hide(); mark.badge:Hide() end
                if dimensions then
                    mark.value:SetWidth(mw-4)
                    mark.value:SetText(string.format("%d x %d",Round(r.width*px),Round(r.height*py)))
                    mark.value:Show()
                    caption:SetPoint("CENTER",mark,"CENTER",0,9)
                else
                    mark.value:Hide()
                    caption:SetPoint("CENTER",mark,"CENTER",0,0)
                end
            end
        end
        for i,grip in ipairs(miniHandles) do
            local d=session.dividers[i]
            if not d then grip:Hide()
            else
                local vertical=d.axis=="x"
                local x=vertical and d.at or (d.left+d.right)/2
                local y=vertical and (d.top+d.bottom)/2 or d.at
                local span=vertical and (d.top-d.bottom)*sy or (d.right-d.left)*sx
                grip:SetPoint("CENTER",board,"TOPLEFT",(x-left)*sx,(y-top)*sy)
                grip:SetSize(vertical and 9 or span,vertical and span or 9)
                grip.line:SetSize(vertical and 1 or span,vertical and span or 1)
                grip.knob:SetSize(vertical and 6 or math.min(26,span),vertical and math.min(26,span) or 6)
                grip:Show()
            end
        end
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
                session.names[name] = PanelName(name,measure)
            end
            local measure = session.sizes[name]
            local rect, err, shortX, shortY
            if measure then rect,err,shortX,shortY = zones:Geometry(measure,leaf,session.draft) end
            session.rects[index]=rect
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
        if not drag then DrawGrid(overlay,liveLines,left,bottom,right-left,top-bottom,1,1) end
        Preview(metrics,left,bottom,right,top)
        UpdateTools()
        local gameLeft, gameRight = metrics.gameLeft or left, metrics.gameRight or right
        local scale=toolbar.GetScale and toolbar:GetScale() or 1
        toolbar:SetPoint("TOP",overlay,"BOTTOMLEFT",(gameLeft+gameRight)/2/scale,((metrics.gameTop or top)-8)/scale)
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
            local dx = (Cursor("x")-drag.x)/(drag.sx or 1)
            local dy = (drag.y-Cursor("y"))/(drag.sy or 1)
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
        local position = divider.at+(Cursor(divider.axis)-drag.cursor)/(drag.scale or 1)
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
    -- The small board and the full workspace edit the same draft. Convert only
    -- the mouse delta so a grab away from the center never jumps to the cursor.
    local function CreateCell(index)
        local cell=CreateFrame("Button",nil,board)
        cell.tint=Fill(cell,"BACKGROUND",.1,.3,.4,.1)
        local mark=CreateFrame("Frame",nil,cell)
        cell.mark=mark
        mark:EnableMouse(false)
        mark.tint=Fill(mark,"BACKGROUND",.12,.3,.4,.2)
        mark.edges={}
        for side,points in ipairs({{"TOPLEFT","TOPRIGHT"},{"BOTTOMLEFT","BOTTOMRIGHT"},
            {"TOPLEFT","BOTTOMLEFT"},{"TOPRIGHT","BOTTOMRIGHT"}}) do
            local edge=mark:CreateTexture(nil,"ARTWORK")
            edge:SetPoint(points[1],mark,points[1])
            edge:SetPoint(points[2],mark,points[2])
            mark.edges[side]=edge
        end
        mark.badge=mark:CreateTexture(nil,"ARTWORK")
        mark.badge:SetPoint("CENTER",mark,"CENTER",0,0)
        mark.badge:SetColorTexture(.025,.052,.10,.84)
        mark.caption=mark:CreateFontString(nil,"OVERLAY","GameFontHighlight")
        mark.value=mark:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        mark.caption:SetWordWrap(false)
        mark.value:SetWordWrap(false)
        mark.value:SetPoint("CENTER",mark,"CENTER",0,-10)
        Draggable(cell,function(self)
            local leaf=session.leaves[index]
            if not leaf or not leaf.panel then return end
            session.selected=leaf.panel
            xBox:ClearFocus()
            yBox:ClearFocus()
            local scale=toolbar.GetScale and toolbar:GetScale() or 1
            local motion={handle=self,rect=session.rects[index],x=Cursor("x"),y=Cursor("y"),
                sx=session.sx*scale,sy=session.sy*scale}
            -- Reuse the measurements while the mouse is down. Some providers
            -- yield their windows for the duration of a button press.
            drag=motion
            Draw()
            if motion.rect then return motion end
        end)
        cell:SetScript("OnClick",function() if Current() then Redraw() end end)
        return cell
    end
    local function CreateMiniDivider(index)
        local grip=CreateFrame("Button",nil,board)
        grip:SetFrameLevel(board:GetFrameLevel()+3)
        for _,key in ipairs({"line","knob"}) do
            local texture=grip:CreateTexture(nil,"ARTWORK")
            texture:SetPoint("CENTER",grip,"CENTER",0,0)
            texture:SetColorTexture(.28,.84,1,1)
            grip[key]=texture
        end
        Fill(grip,"HIGHLIGHT",.27,.84,1,.3)
        Draggable(grip,function(self)
            local d=session.dividers[index]
            if not d then return end
            local factor=d.axis=="x" and session.sx or session.sy
            return {handle=self,divider=d,cursor=Cursor(d.axis),
                scale=factor*(toolbar.GetScale and toolbar:GetScale() or 1)}
        end)
        return grip
    end
    for index = 1, zones.maxZones do
        cells[index]=CreateCell(index)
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
            miniHandles[index]=CreateMiniDivider(index)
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
        session={draft=zones:Copy(draft),applied=zones:Layout(),db=db,sizes={},names={},rects={},
            profile=db.workspaceProfiles and db.workspaceProfiles.active}
        if session.draft.showGrid==nil then session.draft.showGrid=true end
        if options.Close then options:Close() end
        SetStatus(L.WORKSPACE_ZONES_OVERLAY_HELP)
        if overlay.SetPropagateKeyboardInput then overlay:SetPropagateKeyboardInput(true) end
        overlay:Show()
        Draw()
    end
end
