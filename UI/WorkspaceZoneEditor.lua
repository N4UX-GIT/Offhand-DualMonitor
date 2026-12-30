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
    local header = CreateFrame("Button",nil,toolbar)
    header:SetPoint("TOPLEFT",toolbar,"TOPLEFT",0,0)
    header:SetSize(234,48)
    Fill(header,"HIGHLIGHT",.28,.77,.93,.12)
    local title = header:CreateFontString(nil,"ARTWORK","GameFontNormal")
    title:SetPoint("TOPLEFT",header,"TOPLEFT",14,-9)
    title:SetWidth(218)
    title:SetWordWrap(false)
    title:SetJustifyH("LEFT")
    title:SetText(L.WORKSPACE_ZONES_PLACEMENT)
    local subtitle = Text(header,"",14,-28,218)
    subtitle:SetWordWrap(false)
    local board = CreateFrame("Frame",nil,toolbar)
    board:SetPoint("TOP",toolbar,"TOP",0,-54)
    Fill(board,"BACKGROUND",.064,.097,.132,1)
    local status = Text(toolbar,L.WORKSPACE_ZONES_OVERLAY_HELP,14,-54,572)
    local actions = CreateFrame("Frame",nil,toolbar)
    local apply, cancel, fold
    local messageHeight, boardHeight = 0,0
    local function LayoutToolbar()
        if session.collapsed then
            board:Hide()
            actions:Hide()
            status:Hide()
            fold:SetText("+")
            apply:SetPoint("TOPLEFT",toolbar,"TOPLEFT",306,-11)
            cancel:SetPoint("TOPLEFT",toolbar,"TOPLEFT",426,-11)
            toolbar:SetHeight(48)
            return
        end
        board:Show()
        actions:Show()
        status:Show()
        fold:SetText("-")
        local start = 62+boardHeight
        actions:SetPoint("TOPLEFT",toolbar,"TOPLEFT",14,-start)
        actions:SetSize(572,112)
        status:SetPoint("TOPLEFT",toolbar,"TOPLEFT",14,-start-116)
        local row = start+126+messageHeight
        apply:SetPoint("TOPLEFT",toolbar,"TOPLEFT",354,-row)
        cancel:SetPoint("TOPLEFT",toolbar,"TOPLEFT",476,-row)
        toolbar:SetHeight(row+36)
    end
    -- Keep the entire editor on Mainhand. Its position belongs to this edit
    -- session only and never becomes part of the saved panel geometry.
    local function PositionToolbar()
        local bounds=session.game
        if not bounds then return end
        local width,height=bounds.right-bounds.left,bounds.top-bounds.bottom
        local scale=math.max(.1,math.min(1,(width-16)/600,(height-16)/toolbar:GetHeight()))
        toolbar:SetScale(scale)
        local half=300*scale
        local x=session.toolX or (bounds.left+bounds.right)/2
        local y=session.toolY or bounds.top-8
        session.toolX=math.max(bounds.left+half+8,math.min(bounds.right-half-8,x))
        session.toolY=math.max(bounds.bottom+toolbar:GetHeight()*scale+8,math.min(bounds.top-8,y))
        toolbar:SetPoint("TOP",overlay,"BOTTOMLEFT",session.toolX/scale,session.toolY/scale)
    end
    local function SetStatus(message)
        status:SetText(message)
        messageHeight=controls.FitCompactParagraph(status,message,572)
        LayoutToolbar()
        PositionToolbar()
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
            session.collapsed=false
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
    local gridLabels={selected=L.WORKSPACE_ZONES_GRID,all=L.WORKSPACE_ZONES_GRID_ALL,preview=L.WORKSPACE_ZONES_GRID_PREVIEW}
    local grid = Button(actions,"",0,0,154,function()
        if not Current() then return end
        local draft=session.draft
        draft.gridMode=({selected="all",all="preview",preview="selected"})[draft.gridMode]
        draft.showGrid=draft.gridMode~="preview"
        Redraw()
    end)
    local snap = Button(actions,L.WORKSPACE_ZONES_SNAP,0,0,86,function() Toggle("snapGrid") end)
    local step = Button(actions,"",0,0,64,function()
        if not Current() then return end
        local size = session.draft.gridSize or 16
        session.draft.gridSize = size == 64 and 8 or size*2
        Redraw()
    end)
    for i,control in ipairs({grid,snap,step}) do
        control:ClearAllPoints()
        control:SetPoint("TOPLEFT",toolbar,"TOPLEFT",({236,396,488})[i],-11)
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
    fold=Button(toolbar,"-",558,-11,28,function()
        if not Current() then return end
        xBox:ClearFocus()
        yBox:ClearFocus()
        session.collapsed=not session.collapsed
        LayoutToolbar()
        PositionToolbar()
    end)
    local xLimit, yLimit = Text(actions,"",90,-86,94), Text(actions,"",276,-86,100)
    -- Build small arrow icons from solid strokes. WoW's locale-specific
    -- fonts do not need to contain the diagonal arrow glyphs.
    local function Arrow(button,x,y)
        local strokes={}
        local function Stroke(dx,dy,w,h)
            local part=button:CreateTexture(nil,"OVERLAY")
            part:SetPoint("CENTER",button,"CENTER",dx,dy)
            part:SetSize(w,h)
            strokes[#strokes+1]=part
        end
        if x==0 and y==0 then
            Stroke(0,0,5,5)
            for _,side in ipairs({-6,6}) do
                Stroke(side,0,1,13)
                Stroke(0,side,13,1)
            end
        elseif x~=0 and y~=0 then
            for d=-5,5 do Stroke(d*x,d*y,2,2) end
            Stroke(2*x,5*y,8,2)
            Stroke(5*x,2*y,2,8)
        else
            Stroke(0,0,x==0 and 2 or 14,y==0 and 2 or 14)
            for d=1,5 do
                for sign=-1,1,2 do
                    Stroke((6-d)*x+d*sign*y,(6-d)*y+d*sign*x,2,2)
                end
            end
        end
        button.strokes=strokes
    end
    local pins = {}
    for i=0,8 do
        local col, row = i%3, math.floor(i/3)
        local pin = Button(actions,"",464+col*36,-6-row*33,34,function()
            if not Current() or not session.rect then return end
            zones:Align(session.draft,session.selected,col/2,row/2)
            Redraw()
        end)
        Arrow(pin,col-1,1-row)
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
        grid:SetText(gridLabels[draft.gridMode])
        Highlight(grid,draft.gridMode~="preview")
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
            local tone=active and "gold" or (r and "white" or "disabled")
            if pin.tone~=tone then
                pin.tone=tone
                for _,part in ipairs(pin.strokes) do
                    if active then part:SetColorTexture(1,.78,.25,1)
                    else part:SetColorTexture(.84,.9,.98,r and 1 or .32) end
                end
            end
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
            local move = r and not session.collapsed and not drag and not panelDrag and not focused and (dx or dy)
            self:SetPropagateKeyboardInput(not move)
            if move then Move(dx and r.dx+dx/session.px,dy and r.dy+dy/session.py) end
        end)
    end
    local liveLines, previewLines = {}, {}
    local cells, miniHandles = {}, {}
    local guideX, guideY = overlay:CreateTexture(nil,"ARTWORK"), overlay:CreateTexture(nil,"ARTWORK")
    guideX:SetColorTexture(1,.78,.2,.92)
    guideY:SetColorTexture(1,.78,.2,.92)
    local readout=CreateFrame("Frame",nil,overlay)
    readout:SetFrameLevel(overlay:GetFrameLevel()+3)
    Fill(readout,"BACKGROUND",.028,.046,.076,.95)
    readout.text=readout:CreateFontString(nil,"OVERLAY","GameFontNormal")
    readout.text:SetPoint("CENTER",readout,"CENTER",0,0)
    readout:Hide()
    local function Readout(x,y,text,left,bottom,right,top)
        readout.text:SetText(text)
        local width=(readout.text.GetStringWidth and readout.text:GetStringWidth() or 140)+20
        readout:SetSize(width,26)
        readout:SetPoint("CENTER",overlay,"BOTTOMLEFT",
            math.max(left+width/2,math.min(x,right-width/2)),math.max(bottom+13,math.min(y,top-13)))
        readout:Show()
    end
    -- Guides use the final clamped geometry, including any edge/center
    -- preference. Distances use the same padded origin as the X/Y fields.
    local function DragFeedback(leaf,left,bottom,right,top)
        guideX:Hide()
        guideY:Hide()
        readout:Hide()
        if not drag or not drag.active or drag.header then return end
        local r,px,py=session.rect,session.px,session.py
        if drag.rect and r and leaf then
            Readout(r.left+r.width/2,r.top-r.height/2,
                string.format("X  %d px     Y  %d px",Round(r.dx*px),Round(r.dy*py)),left,bottom,right,top)
            if session.draft.snapGrid and not (IsShiftKeyDown and IsShiftKeyDown()) then
                if r.freeX>.001 then
                    local x=r.left
                    if math.abs(r.dx-r.freeX/2)<.001 then x=x+r.width/2
                    elseif math.abs(r.dx-r.freeX)<.001 then x=x+r.width end
                    guideX:SetPoint("BOTTOMLEFT",overlay,"BOTTOMLEFT",x,leaf[2])
                    guideX:SetSize(1/px,leaf[4]-leaf[2])
                    guideX:Show()
                end
                if r.freeY>.001 then
                    local y=r.top
                    if math.abs(r.dy-r.freeY/2)<.001 then y=y-r.height/2
                    elseif math.abs(r.dy-r.freeY)<.001 then y=y-r.height end
                    guideY:SetPoint("BOTTOMLEFT",overlay,"BOTTOMLEFT",leaf[1],y)
                    guideY:SetSize(leaf[3]-leaf[1],1/py)
                    guideY:Show()
                end
            end
        elseif drag.divider then
            for _,d in ipairs(session.dividers) do
                if d.path==drag.divider.path then
                    local vertical=d.axis=="x"
                    local scale=vertical and px or py
                    local x=vertical and d.at or (d.left+d.right)/2
                    local y=vertical and (d.top+d.bottom)/2 or d.at
                    Readout(x,y+38,string.format("%d px   |   %d px",Round(math.abs(d.at-d.first)*scale),
                        Round(math.abs(d.last-d.at)*scale)),left,bottom,right,top)
                    return
                end
            end
        end
    end
    -- One grid origin and pixel interval for the workspace and its scaled view.
    -- Reuse lines, and omit subdivisions that would merge at thumbnail scale.
    local function DrawGrid(parent,lines,left,bottom,w,h,sx,sy,clip)
        local size = session.draft.gridSize or 16
        local dx,dy = size*sx/session.px,size*sy/session.py
        local mini=parent==board
        local mode=session.draft.gridMode
        local visible=mini or mode=="all" or (mode=="selected" and clip~=nil)
        -- Clip in workspace coordinates. A nested zone can start between grid
        -- lines, so restarting the pattern at its edge would disagree with Snap.
        local originX,originY=left,bottom+h
        if not mini and mode=="selected" and clip then
            left,bottom,w,h=clip[1],clip[2],clip[3]-clip[1],clip[4]-clip[2]
        end
        if lines.visible==visible and lines.dx==dx and lines.dy==dy and lines.left==left
            and lines.bottom==bottom and lines.w==w and lines.h==h
            and lines.originX==originX and lines.originY==originY then return end
        lines.visible,lines.dx,lines.dy,lines.left,lines.bottom,lines.w,lines.h=visible,dx,dy,left,bottom,w,h
        lines.originX,lines.originY=originX,originY
        local count = 0
        local function Line(x,y,width,height,major)
            count = count+1
            local line = lines[count]
            if not line then
                line = parent:CreateTexture(nil,"ARTWORK")
                lines[count]=line
            end
            if major then line:SetColorTexture(.32,.77,.99,mini and .28 or .38)
            else line:SetColorTexture(.36,.72,.96,mini and .14 or .16) end
            line:SetPoint("BOTTOMLEFT",parent,"BOTTOMLEFT",x,y)
            line:SetSize(width,height)
            line:Show()
        end
        if visible then
            local nx,ny=math.max(1,math.ceil(2/(dx*session.px))),math.max(1,math.ceil(2/(dy*session.py)))
            local x0=left-originX
            local y0=originY-(bottom+h)
            for i=(math.floor(x0/(dx*nx))+1)*nx,math.floor((x0+w-1/session.px)/dx),nx do
                Line(originX+i*dx,bottom,1/session.px,h,i%4==0)
            end
            for i=(math.floor(y0/(dy*ny))+1)*ny,math.floor((y0+h-1/session.py)/dy),ny do
                Line(left,originY-i*dy,w,1/session.py,i%4==0)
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
        WorldMapFrame={.34,.69,.78}, ContainerFrameCombinedBags={.88,.62,.34},
        PrimaryChatWindow={.51,.58,.87}, CharacterFrame={.32,.77,.61}, PlayerSpellsFrame={.75,.52,.9},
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
        session.game={left=metrics.gameLeft or left,right=metrics.gameRight or right,
            top=metrics.gameTop or top,bottom=metrics.gameBottom or 0}
        PositionToolbar()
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
                cell.tint:SetColorTexture(tint[1],tint[2],tint[3],r and .045 or .025)
                local mark=cell.mark
                local mw,mh=cw,ch
                if r then
                    mw,mh=r.width*sx,r.height*sy
                    mark:SetPoint("TOPLEFT",cell,"TOPLEFT",(r.left-leaf[1])*sx,(r.top-leaf[4])*sy)
                else mark:SetPoint("TOPLEFT",cell,"TOPLEFT",0,0) end
                mark:SetSize(mw,mh)
                mark.tint:SetColorTexture(tint[1],tint[2],tint[3],r and .15 or .04)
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
                grip:SetSize(vertical and 12 or span,vertical and span or 12)
                grip.line:SetSize(vertical and 1 or span,vertical and span or 1)
                grip.knob:SetSize(vertical and 8 or math.min(30,span),vertical and math.min(30,span) or 8)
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
        local selectedLeaf
        if not drag then
            local first,open
            for _,leaf in ipairs(leaves) do
                local name=leaf.panel
                if name then
                    local measure=zones:MeasurePanel(name)
                    session.sizes[name]=measure and measure.frame:IsShown() and measure or nil
                    session.names[name]=PanelName(name,measure)
                    first=first or name
                    if session.sizes[name] then open=open or name end
                end
            end
            session.selected=session.selected or open or first
        end
        for index, leaf in ipairs(leaves) do
            local frame = outlines[index]
            Place(frame,leaf[1],leaf[2],leaf[3],leaf[4])
            local name = leaf.panel
            local selected = name and name==session.selected
            if selected then selectedLeaf=leaf end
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
                elseif selected then line:SetColorTexture(1,.78,.27,1)
                else line:SetColorTexture(.44,.79,.91,.85) end
            end
            if selected and rect then
                Place(frame.ghost,rect.left,rect.top-rect.height,rect.left+rect.width,rect.top)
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
        DrawGrid(overlay,liveLines,left,bottom,right-left,top-bottom,1,1,selectedLeaf)
        DragFeedback(selectedLeaf,left,bottom,right,top)
        Preview(metrics,left,bottom,right,top)
        UpdateTools()
        for index, handle in ipairs(handles) do
            local divider = dividers[index]
            if not divider then handle:Hide()
            elseif divider.axis == "x" then
                Place(handle,divider.at-7,divider.bottom,divider.at+7,divider.top)
                handle.line:SetSize(2/session.px,divider.top-divider.bottom)
                handle.grip:SetSize(9,math.min(48,divider.top-divider.bottom))
            else
                Place(handle,divider.left,divider.at-7,divider.right,divider.at+7)
                handle.line:SetSize(divider.right-divider.left,2/session.py)
                handle.grip:SetSize(math.min(48,divider.right-divider.left),9)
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
        if drag.header then
            session.toolX=drag.left+Cursor("x")-drag.x
            session.toolY=drag.top+Cursor("y")-drag.y
            PositionToolbar()
            return
        end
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
    Draggable(header,function(self)
        return {handle=self,header=true,x=Cursor("x"),y=Cursor("y"),left=session.toolX,top=session.toolY}
    end)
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
        Fill(ghost,"BACKGROUND",1,.74,.2,.045)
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
            edge:SetColorTexture(1,.79,.27,1)
            if side<=2 then edge:SetHeight(2) else edge:SetWidth(2) end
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
                if Offhand.WorkspaceVisuals then
                    Offhand.WorkspaceVisuals:BeginZone(overlay,panelDrag,function()
                        if panelDrag and Current() then return session.leaves,Cursor("x"),Cursor("y") end
                    end)
                end
                self:LockHighlight()
            end
        end)
        panel:SetScript("OnDragStop",function(self)
            self:UnlockHighlight()
            local visuals=Offhand.WorkspaceVisuals
            if visuals then visuals:EndZone(overlay) end
            local source = panelDrag
            panelDrag = nil
            if not source or not Current() then return end
            local x, y = Cursor("x"), Cursor("y")
            for _, leaf in ipairs(session.leaves) do
                if x >= leaf[1] and x < leaf[3] and y >= leaf[2] and y < leaf[4] then
                    if zones:SwapDraft(session.draft,source,leaf.path) then
                        if visuals then visuals:EndZone(overlay,leaf) end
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
        local layout=session.draft
        layout.gridMode=layout.gridMode or (layout.showGrid==false and "preview" or "selected")
        layout.showGrid=layout.gridMode~="preview"
        if options.Close then options:Close() end
        SetStatus(L.WORKSPACE_ZONES_OVERLAY_HELP)
        if overlay.SetPropagateKeyboardInput then overlay:SetPropagateKeyboardInput(true) end
        overlay:Show()
        Draw()
    end
end
