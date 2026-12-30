-- Addon-owned setup artwork. No native frames, world input or recurring work.
local _, Offhand = ...
local Controls, L = Offhand.UIControls, Offhand.L
local Visuals = {}
Offhand.SetupVisuals = Visuals
local function Surface(parent)
    local f = Controls.CreateFrame("Frame", nil, parent, not Offhand.isLegacyWrath and "BackdropTemplate" or nil)
    f:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=2})
    f:SetBackdropColor(.094,.102,.137,1)
    f:SetBackdropBorderColor(.34,.38,.45,1)
    f:EnableMouse(false)
    return f
end
local function Text(parent, width, font)
    local text = parent:CreateFontString(nil, "ARTWORK", font or "GameFontHighlightSmall")
    text:SetWidth(width)
    text:SetWordWrap(true)
    text:SetJustifyH("CENTER")
    return text
end

-- Shared with the website layout tour and the Companion screen selector.
-- Use text labels as well as colour. These are presentation roles only.
local gold, teal = { .92, .77, .45 }, { .32, .79, .78 }
-- The counter has its own row. Keep the rules clear of translated text
-- and omit them when the wizard's side buttons leave too little room.
function Visuals:SetStepHeading(parent, label, message, width)
    label:SetText(message)
    label:SetTextColor(gold[1], gold[2], gold[3])
    label:SetJustifyH("CENTER")
    label:SetWidth(0)
    local gap = math.ceil(Controls.MeasureSingleLine(label, message) / 2) + 10
    label:SetWidth(width)
    local length = math.min(60, math.floor(width / 2) - gap - 6)
    if not label.stepRules then
        label.stepRules = {}
        for i = 1, 2 do
            local line = parent:CreateTexture(nil, "ARTWORK")
            line:SetTexture("Interface\\Buttons\\WHITE8X8")
            line:SetVertexColor(.47, .39, .24)
            label.stepRules[i] = line
        end
    end
    for i, line in ipairs(label.stepRules) do
        if length >= 12 then
            line:SetSize(length, 1)
            line:ClearAllPoints()
            line:SetPoint(i == 1 and "RIGHT" or "LEFT", label, "CENTER", i == 1 and -gap or gap, 0)
            line:Show()
        else
            line:Hide()
        end
    end
end

function Visuals:GuideStages(currentTask)
    return { L.SETUP_STAGE_START, L.SETUP_STAGE_PLACE, currentTask or L.SETUP_STAGE_CALIBRATE }
end

function Visuals:CreateProgress(parent, width)
    local rail = Surface(parent)
    rail:SetSize(width, 30)
    rail.cells = {}
    for i = 1, 6 do
        local cell = Surface(rail)
        cell.text = Text(cell, 0)
        cell.text:SetWordWrap(false)
        if cell.text.SetNonSpaceWrap then cell.text:SetNonSpaceWrap(false) end
        if cell.text.SetMaxLines then cell.text:SetMaxLines(1) end
        if cell.text.SetShadowOffset then cell.text:SetShadowOffset(0,0) end
        if cell.text.SetShadowColor then cell.text:SetShadowColor(0,0,0,0) end
        cell.text:SetPoint("CENTER", cell, "CENTER", 0, 0)
        cell:Hide()
        rail.cells[i] = cell
    end
    function rail:Update(current, labels)
        local count, gap, padding = #labels, 5, 12
        local available = self:GetWidth() - (count - 1) * gap - count * padding
        local widths, total = {}, 0
        for i, label in ipairs(labels) do
            local text = self.cells[i].text
            if text.SetTextScale then text:SetTextScale(1) end
            text:SetWidth(0)
            text:SetText(label)
            widths[i] = Controls.MeasureSingleLine(text, label)
            total = total + widths[i]
        end
        local scale = math.min(1, available / math.max(1, total))
        local extra = (available - total * scale) / count
        local left = 0
        for i, cell in ipairs(self.cells) do
            if i <= count then
                cell.state = i < current and "complete" or i == current and "current" or "locked"
                local textWidth = widths[i] * scale + extra
                if cell.text.SetTextScale then cell.text:SetTextScale(scale) end
                cell.text:SetWidth(textWidth)
                cell:ClearAllPoints()
                cell:SetPoint("TOPLEFT", self, "TOPLEFT", left, 0)
                cell:SetSize(textWidth + padding, 30)
                left = left + textWidth + padding + gap
                cell:Show()
                if i == current then
                    cell:SetBackdropColor(.12, .115, .09, 1)
                    cell:SetBackdropBorderColor(gold[1], gold[2], gold[3], 1)
                    cell.text:SetTextColor(1, .94, .77, 1)
                elseif i < current then
                    cell:SetBackdropColor(.055, .14, .12, 1)
                    cell:SetBackdropBorderColor(.14, .40, .40, 1)
                    cell.text:SetTextColor(teal[1], teal[2], teal[3], 1)
                else
                    cell:SetBackdropColor(.07, .08, .11, 1)
                    cell:SetBackdropBorderColor(.17, .19, .24, 1)
                    cell.text:SetTextColor(.58, .61, .66, 1)
                end
            else cell:Hide() end
        end
    end
    return rail
end

local function Number(value)
    if type(issecretvalue) == "function" and issecretvalue(value) then return end
    if type(value) == "number" and value == value and math.abs(value) < math.huge then return value end
end

-- Four inset tiles shared with the website and Windows preview. Every
-- example is local to this frame. Nothing here can apply a screen layout.
local function Panel(box, tile, left, right, top, bottom)
    if box:GetWidth() <= 4 or box:GetHeight() <= 4 then return end
    if not box.scene then
        local scene = box:CreateTexture(nil, "BACKGROUND", nil, 1)
        if not scene.SetTexCoord then return end
        scene:SetTexture("Interface\\AddOns\\Offhand\\Media\\SetupTour.blp")
        scene:SetPoint("TOPLEFT", box, "TOPLEFT", 2, -2)
        scene:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -2, 2)
        box.scene = scene
    end
    local u, v = (tile % 2) * 256, math.floor(tile / 2) * 128
    box.scene:SetTexCoord((u + 1 + 254 * (left or 0)) / 512, (u + 1 + 254 * (right or 1)) / 512,
        (v + 1 + 126 * (top or 0)) / 256, (v + 1 + 126 * (bottom or 1)) / 256)
    box.scene:Show()
end

-- Crop both screens out of the same scene, including any physical gap.
local function Panorama(box, rect, width)
    Panel(box, 0, rect.x/width, (rect.x+rect.w)/width,
        1-(rect.y+rect.h)/90, 1-rect.y/90)
end

local illustrations = setmetatable({}, { __mode = "k" })

function Visuals:IsMotionReduced()
    return OffhandDB and OffhandDB.onboarding and OffhandDB.onboarding.reduceMotion == true or false
end

function Visuals:SetMotionReduced(reduce)
    if not OffhandDB then return end
    OffhandDB.onboarding = OffhandDB.onboarding or {}
    OffhandDB.onboarding.reduceMotion = reduce == true
    -- The guide and Help can coexist. Update both without restarting setup.
    for art in pairs(illustrations) do art:RefreshMotion() end
    if Offhand.WorkspaceVisuals then Offhand.WorkspaceVisuals:RefreshMotion() end
end

local function CanAnimate()
    return not Visuals:IsMotionReduced() and not Offhand._displayGeometryTransitionActive
        and not (InCombatLockdown and InCombatLockdown())
        and not (Offhand.IsBlizzardInputReserved and Offhand:IsBlizzardInputReserved())
end

local function TourButton(parent, width)
    local button = Controls.CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width, 24)
    return button
end

function Visuals:AddReplayButton(art)
    local replay = Controls.CreateFrame("Button", nil, art)
    replay:SetSize(26, 26)
    replay:SetPoint("TOPRIGHT", art, "TOPRIGHT", -4, -4)
    local icon = replay:CreateTexture(nil, "ARTWORK")
    icon:SetSize(18, 18)
    icon:SetPoint("CENTER", replay, "CENTER", 0, 0)
    icon:SetTexture("Interface\\AddOns\\Offhand\\Media\\SetupReplay.blp")
    icon:SetVertexColor(gold[1], gold[2], gold[3])
    local glow = replay:CreateTexture(nil, "HIGHLIGHT")
    glow:SetAllPoints(icon)
    glow:SetTexture("Interface\\AddOns\\Offhand\\Media\\SetupReplay.blp")
    if Offhand.SetTooltip then Offhand:SetTooltip(replay, L.TOUR_REPLAY) end
    replay:Hide()
    art.replay = replay
    replay:SetScript("OnClick", function() art:Replay() end)
end

local function AddPlayback(art)
    Visuals:AddReplayButton(art)
    illustrations[art] = true
    art.moving = Surface(art)
    if art.moving.SetFrameLevel and art.GetFrameLevel then art.moving:SetFrameLevel(art:GetFrameLevel()+3) end
    art.moving:Hide()

    function art:Stop()
        self:SetScript("OnUpdate", nil)
        self.moving:Hide()
    end
    function art:RefreshMotion()
        if self.playable and not Visuals:IsMotionReduced() then
            self.replay:Show()
        else
            self.replay:Hide()
            self:Stop()
        end
    end
    function art:Replay()
        self:Stop()
        if not self.playable or not CanAnimate() then return end
        local hud, split = self.kind == "HUD", self.kind == "PREVIEW"
        local main, work, ghost = self.boxes[1], self.boxes[2], self.moving
        if hud or split then main, work = self.boxes[3], self.boxes[4] end
        local _, _, _, x, y = main:GetPoint(1)
        local _, _, _, tx, ty = work:GetPoint(1)
        local size = math.min(main:GetWidth(), main:GetHeight(), work:GetWidth(), work:GetHeight()) * .86
        if size < 8 then return end
        local w, h = size, size * .6
        x, y = x + main:GetWidth()/2, y + main:GetHeight()/2
        tx, ty = tx + work:GetWidth()/2, ty + work:GetHeight()/2
        if ghost.scene then ghost.scene:Hide() end
        ghost:SetAlpha(1)
        if split then
            -- Fade the original, stretched view from the workspace only.
            x, y = tx, ty
            ghost:SetSize(work:GetWidth(), work:GetHeight())
            Panorama(ghost, self.plan.workspace, (self:GetWidth()-36)/2)
            ghost:SetBackdropBorderColor(.57,.63,.71,1)
        elseif hud then
            tx, ty = x, y - main:GetHeight()/2 + 7
            x = self:GetWidth() - 12 - (self:GetWidth()-36)/4
            y = self.hudBase + 7
            ghost:SetSize(math.max(1, main:GetWidth()*.6), 6)
            ghost:SetBackdropColor(.92,.77,.45,1)
            ghost:SetBackdropBorderColor(.92,.77,.45,1)
        else
            ghost:SetSize(w, h)
            Panel(ghost, 2)
            ghost:SetBackdropBorderColor(.92,.77,.45,1)
        end
        local elapsed = 0
        local function Move(self, dt)
            elapsed = elapsed + dt
            if elapsed >= .9 or not CanAnimate() then self:Stop(); return end
            local t = math.max(0, math.min(1, (elapsed - .10) / .62))
            t = t*t*(3-2*t)
            if split then ghost:SetAlpha(1-t) end
            ghost:ClearAllPoints()
            ghost:SetPoint("CENTER", self, "BOTTOMLEFT", x+(tx-x)*t, y+(ty-y)*t)
        end
        ghost:Show()
        Move(self, 0)
        self:SetScript("OnUpdate", Move)
    end
    art:SetScript("OnHide", function(self) self:Stop() end)
    art:SetScript("OnShow", function(self) self:RefreshMotion() end)
end

-- Animate the existing marker only when the recommendation changes.
-- Never retarget focus, hook a native button or delay a click.
function Visuals:CueAction(button, active)
    local arrow = button.recommendationArrow
    if not arrow or not arrow.SetAlpha then return end
    local cue = button.setupCue
    if not active or not CanAnimate() then
        if cue then cue:Hide() end
        return
    end
    if not cue then
        cue = Controls.CreateFrame("Frame", nil, button)
        cue:EnableMouse(false)
        cue:SetScript("OnHide", function(self)
            self:SetScript("OnUpdate", nil)
            arrow:SetAlpha(1)
        end)
        button.setupCue = cue
    end
    cue.elapsed = 0
    cue:SetScript("OnUpdate", function(self, dt)
        self.elapsed = self.elapsed + dt
        if self.elapsed >= .36 or not CanAnimate() then self:Hide(); return end
        arrow:SetAlpha(.4 + self.elapsed / .6)
    end)
    cue:Show()
end

local readyCue
function Visuals:HideWorkspaceReady()
    if readyCue then readyCue:Hide() end
end

function Visuals:ShowWorkspaceReady(metrics)
    if not metrics or not metrics.isSpanned then return end
    if not readyCue then
        readyCue = Controls.CreateFrame("Frame", nil, UIParent)
        readyCue:SetAllPoints(UIParent)
        readyCue:SetFrameStrata("HIGH")
        readyCue:EnableMouse(false)
        readyCue.regions = {}
        readyCue:SetScript("OnUpdate", function(self, elapsed)
            self.elapsed = self.elapsed + elapsed
            if self.elapsed >= 6 or Offhand._displayGeometryTransitionActive or not (Offhand.db and Offhand.db.enabled)
                or (Offhand.IsBlizzardInputReserved and Offhand:IsBlizzardInputReserved()) then
                self:Hide()
                return
            end
            self:SetAlpha(Visuals:IsMotionReduced() and 1 or math.min(1, self.elapsed / .25, 6 - self.elapsed))
        end)
    end
    for _, frame in pairs(readyCue.regions) do frame:Hide() end
    local regions = metrics.workspaceRegions or {{
        x = metrics.workspaceLeft, y = metrics.workspaceBottom,
        width = metrics.workspaceWidth, height = metrics.workspaceHeight,
    }}
    local text = L.WORKSPACE_READY_TITLE .. "\n" .. L.WORKSPACE_READY_HINT
    local shown = false
    for i, region in ipairs(regions) do
        local x, y, width, height = Number(region.x), Number(region.y), Number(region.width), Number(region.height)
        if x and y and width and height and width > 0 and height > 0 then
            local frame = readyCue.regions[i]
            if not frame then
                frame = Surface(readyCue)
                frame:SetBackdropColor(.08, .61, .58, .06)
                frame:SetBackdropBorderColor(teal[1], teal[2], teal[3], .85)
                frame.label = Text(frame, 1, "GameFontHighlightLarge")
                frame.label:SetPoint("CENTER", frame, "CENTER", 0, 0)
                frame.label:SetTextColor(.74, 1, .95, 1)
                readyCue.regions[i] = frame
            end
            frame:ClearAllPoints()
            frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y)
            frame:SetSize(width, height)
            frame.label:SetText(text)
            local textHeight = Controls.FitCompactParagraph(frame.label, text, math.max(1, math.min(width - 24, 420)))
            if textHeight <= height - 12 then frame.label:Show() else frame.label:Hide() end
            frame:Show()
            shown = true
        end
    end
    if shown then
        readyCue.elapsed = 0
        readyCue:SetAlpha(Visuals:IsMotionReduced() and 1 or 0)
        readyCue:Show()
    else
        readyCue:Hide()
    end
end

-- One coordinate space, including negative origins and the physical void.
function Visuals:Plan(metrics, width, height, manualSide)
    local m = metrics or {}
    local function Rect(prefix)
        local x, y = Number(m[prefix .. "Left"]), Number(m[prefix .. "Bottom"])
        local right, top = Number(m[prefix .. "Right"]), Number(m[prefix .. "Top"])
        if x and y and right and top and right > x and top > y then return {x=x,y=y,w=right-x,h=top-y} end
    end
    local game, work
    if m.isSpanned and not Offhand._displayGeometryTransitionActive
        and (m.topologyStatus ~= "MISMATCH" or m.manualCanvas) then
        game, work = Rect("game"), Rect("workspace")
    end
    local example = not game or not work
    if not example then
        -- Converting the same physical edge to UI units on each axis can
        -- leave a fractional difference on a valid mixed-height span.
        local overlapX = math.min(game.x + game.w, work.x + work.w) - math.max(game.x, work.x)
        local overlapY = math.min(game.y + game.h, work.y + work.h) - math.max(game.y, work.y)
        example = overlapX > 0.001 and overlapY > 0.001
    end
    if example then
        if manualSide == "DEMO_RIGHT" or manualSide == "DEMO_LEFT" then
            local left = manualSide == "DEMO_LEFT"
            game = {x=left and 1600 or 0,y=0,w=1600,h=900}
            work = {x=left and 0 or 1600,y=0,w=1600,h=900}
        elseif manualSide == "RIGHT" then
            game, work = {x=0,y=0,w=1600,h=900}, {x=1600,y=0,w=700,h=1200}
        elseif manualSide == "TOP" then
            game, work = {x=0,y=0,w=1600,h=900}, {x=0,y=900,w=1600,h=900}
        elseif manualSide == "BOTTOM" then
            game, work = {x=0,y=900,w=1600,h=900}, {x=0,y=0,w=1600,h=900}
        elseif manualSide == "ULTRAWIDE" then
            game, work = {x=0,y=0,w=1600,h=900}, {x=1600,y=0,w=900,h=900}
        else
            game, work = {x=700,y=0,w=1600,h=900}, {x=0,y=0,w=700,h=1200}
        end
    end
    local left, bottom = math.min(game.x,work.x), math.min(game.y,work.y)
    local right, top = math.max(game.x+game.w,work.x+work.w), math.max(game.y+game.h,work.y+work.h)
    local factor = math.min(width/(right-left), height/(top-bottom))
    local dx,dy=(width-(right-left)*factor)/2,(height-(top-bottom)*factor)/2
    local function Fit(r)
        return {x=dx+(r.x-left)*factor,y=dy+(r.y-bottom)*factor,w=r.w*factor,h=r.h*factor}
    end
    return {game=Fit(game),workspace=Fit(work),example=example}
end

function Visuals:CreateIllustration(parent, width)
    local art = Surface(parent)
    art:SetSize(width, 150)
    art.caption = Text(art, width - 24)
    art.caption:SetPoint("TOP", art, "TOP", 0, -10)
    local half = (width - 36) / 2
    art.before = Text(art, half)
    art.before:SetPoint("TOPLEFT", art, "TOPLEFT", 12, -10)
    art.legend = Text(art, width - 24)
    art.legend:SetPoint("BOTTOM", art, "BOTTOM", 0, 10)
    art.boxes, art.bars = {}, {}
    for i = 1, 4 do
        local box = Surface(art)
        box.label = Text(box, 200)
        box.label:SetPoint("TOP", box, "TOP", 0, -8)
        box.chrome = Text(box, 20)
        box.chrome:SetPoint("TOPRIGHT",box,"TOPRIGHT",-4,-3)
        box.chrome:SetText("")
        if box.chrome.SetDrawLayer then box.chrome:SetDrawLayer("OVERLAY") end
        box:Hide()
        art.boxes[i] = box
    end
    for i = 1, 7 do art.bars[i] = Surface(art);art.bars[i]:Hide() end
    art.placement = Visuals:CreateProgress(art, width - 24)
    art.placement:SetPoint("CENTER", art, "CENTER", 0, -2)
    art.placement:Hide()
    AddPlayback(art)
    art:Hide()
    function art:Update(kind, metrics, phase, manualSide)
        local playable = kind == "POSITION" or kind == "PREVIEW" or kind == "HUD"
        local changed = self.kind ~= kind or self.side ~= manualSide
        self.playable, self.side = playable, manualSide
        if changed or not CanAnimate() then self:Stop() end
        self:RefreshMotion()
        self.kind = kind
        for _, f in ipairs(self.boxes) do
            f:Hide()
            f.chrome:SetText("")
            if f.scene then f.scene:Hide() end
        end
        for _, f in ipairs(self.bars) do f:Hide() end
        self.placement:Hide()
        local caption = L["SETUP_VISUAL_" .. kind]
        local compare = kind == "PREVIEW"
        -- Keep the caption centered and clear of the corner hit target,
        -- including when the translated text wraps to a second line.
        local captionWidth = (compare and half or self:GetWidth()-24) - (playable and 44 or 0)
        self.caption:ClearAllPoints()
        self.caption:SetWidth(captionWidth)
        if compare then
            self.caption:SetPoint("TOPRIGHT", self, "TOPRIGHT", -34, -10)
            self.before:SetText(L.SETUP_VISUAL_NOW)
            self.before:Show()
        else
            self.caption:SetPoint("TOP", self, "TOP", 0, -10)
            self.before:Hide()
        end
        self.caption:SetHeight(0)
        self.before:SetHeight(0)
        self.legend:SetHeight(0)
        self.caption:SetText(caption)
        local captionHeight = Controls.MeasureWrappedText(self.caption, caption, captionWidth)
        if compare then
            captionHeight = math.max(captionHeight, Controls.MeasureWrappedText(self.before, L.SETUP_VISUAL_NOW, half))
            self.before:SetHeight(captionHeight)
        end
        self.caption:SetHeight(captionHeight)
        self.legend:SetText("")
        local baseY = 30
        self:SetHeight(100 + baseY + captionHeight)
        local function Box(i,x,y,w,h,r,g,b)
            local box=self.boxes[i]
            box:ClearAllPoints();box:SetPoint("BOTTOMLEFT",self,"BOTTOMLEFT",x,y)
            box:SetSize(math.max(1,w),math.max(1,h))
            box:SetBackdropColor(.055,.065,.085,1);box:SetBackdropBorderColor(r,g,b,1)
            box.label:ClearAllPoints();box.label:SetPoint("TOP",box,"TOP",0,-8)
            box.label:SetText("");box:Show()
            return box
        end
        local function Bar(i,parent,x,y,w,h,r,g,b)
            local bar=self.bars[i]
            bar:ClearAllPoints();bar:SetPoint("BOTTOMLEFT",parent,"BOTTOMLEFT",x,y)
            bar:SetSize(math.max(1,w),math.max(1,h))
            bar:SetBackdropColor(r,g,b,1);bar:SetBackdropBorderColor(r,g,b,1);bar:Show()
        end
        if compare then
            -- Use identical geometry on both sides. No mock HUD or panel
            -- positions, since those are chosen separately after confirmation.
            local plan = Visuals:Plan(metrics, half, 90, manualSide)
            self.plan = plan
            for i, rect in ipairs({plan.game, plan.workspace}) do
                local x, y = rect.x + 12, rect.y + baseY
                Box(i, x, y, rect.w, rect.h, .57, .63, .71):SetBackdropColor(.19, .24, .31, 1)
                Panorama(self.boxes[i], rect, half)
                local nextX = x + half + 12
                if i == 1 then
                    Box(3, nextX, y, rect.w, rect.h, 1, .741, .04):SetBackdropColor(.31, .22, .06, 1)
                    Panel(self.boxes[3], 0)
                else
                    Box(4, nextX, y, rect.w, rect.h, .15, .66, .77):SetBackdropColor(.05, .24, .30, 1)
                end
            end
            self.legend:SetText((plan.example and L.SETUP_VISUAL_EXAMPLE .. "  " or "")
                .. "|cffffbd0a" .. L.IDENTIFY_MAINHAND .. "|r  |cff26a8c4" .. L.IDENTIFY_OFFHAND .. "|r")
        elseif kind == "RELOAD" then
            self.placement:Update(phase or 2,{L.SETUP_STAGE_PLACE,L.ONBOARD_RELOAD_UI,L.ONBOARD_CONFIRM_PLACEMENT})
            self.placement:Show()
            self:SetHeight(math.max(self:GetHeight(),captionHeight+self.placement:GetHeight()+54))
        elseif kind == "WINDOW" then
            local cell=(self:GetWidth()-48)/2
            local before=Box(1,12,baseY,cell,78,.3,.33,.38)
            local after=Box(2,24+cell,baseY,cell,78,.45,.55,.65)
            before.label:SetWidth(cell-16);before.label:SetText(L.ONBOARD_MODE_BEFORE)
            after.label:SetWidth(cell-16);after.label:SetText(L.ONBOARD_MODE_AFTER)
            before.label:ClearAllPoints();before.label:SetPoint("TOP",before,"TOP",0,-12)
            after.label:ClearAllPoints();after.label:SetPoint("TOP",after,"TOP",0,-24)
            Bar(1,after,2,60,cell-4,16,.22,.29,.37)
            after.chrome:SetText("x")
            -- Decorative window contents, visually distinct from action controls.
            for i=2,4 do Bar(i,before,12,14+(i-2)*10,cell-24,2,.24,.29,.35) end
            for i=5,7 do Bar(i,after,12,14+(i-5)*10,cell-24,2,.24,.29,.35) end
        elseif kind == "SCALE" then
            local sample=Box(1,12,baseY,self:GetWidth()-24,78,.4,.45,.55)
            sample.label:SetWidth(self:GetWidth()-56)
            sample.label:SetText(L.SETUP_VISUAL_SAMPLE)
            if sample.label.SetFontObject then sample.label:SetFontObject("GameFontHighlight") end
            sample.label:ClearAllPoints();sample.label:SetPoint("CENTER",sample,"CENTER",0,0)
            -- This inherits the actual UI scale, just like the controls being adjusted.
            self.legend:SetText(L.WIZARD_LABEL_UI_SCALE .. " " .. string.format("%.0f%%", Controls.GetHUDScale()*100))
        elseif kind == "HUD" then
            local half=(self:GetWidth()-36)/2
            local plan=Visuals:Plan(metrics,half,60,manualSide)
            self.plan=plan
            for side=1,2 do
                local dx=12+(side-1)*(half+12)
                local g,w=plan.game,plan.workspace
                local main=Box((side-1)*2+1,dx+g.x,baseY+g.y,g.w,g.h,1,.741,.04)
                Box((side-1)*2+2,dx+w.x,baseY+w.y,w.w,w.h,.15,.66,.77)
                Panel(main, 0)
                main.label:SetWidth(math.max(1,g.w-4))
                main.label:SetText(g.w>=100 and g.h>=38 and (side==1 and L.SETUP_VISUAL_EXAMPLE or L.SETUP_STAGE_HUD) or "")
                if side==1 then Bar(1,self,dx+(half-80)/2,baseY+4,80,6,.85,.18,.15)
                else Bar(2,main,g.w*.2,4,g.w*.6,6,1,.741,.04) end
            end
            self.legend:SetText(L.SETUP_VISUAL_EXAMPLE .. "  >  " .. L.SETUP_VISUAL_HUD)
        else
            local plan=Visuals:Plan(metrics,self:GetWidth()-24,90,manualSide)
            self.plan=plan
            local g,w=plan.game,plan.workspace
            local main=Box(1,g.x+12,g.y+baseY,g.w,g.h,1,.741,.04)
            local off=Box(2,w.x+12,w.y+baseY,w.w,w.h,.15,.66,.77)
            Panel(main, 1)
            Panel(off, 3)
            if kind == "SEAM" then
                local vertical=math.abs(g.x-(w.x+w.w))<2 or math.abs(w.x-(g.x+g.w))<2
                if vertical then
                    local x=g.x>w.x and g.x or w.x
                    local low,high=math.max(g.y,w.y),math.min(g.y+g.h,w.y+w.h)
                    if high>low then Bar(5,self,x+11,low+baseY,2,high-low,1,.18,.15) end
                elseif math.abs(g.y-(w.y+w.h))<2 or math.abs(w.y-(g.y+g.h))<2 then
                    local y=g.y>w.y and g.y or w.y
                    local low,high=math.max(g.x,w.x),math.min(g.x+g.w,w.x+w.w)
                    if high>low then Bar(5,self,low+12,y+baseY-1,high-low,2,1,.18,.15) end
                end
            end
            self.legend:SetText((plan.example and L.SETUP_VISUAL_EXAMPLE or L.SETUP_VISUAL_CONFIGURED)
                .. "  |cffffbd0a" .. L.IDENTIFY_MAINHAND .. "|r  |cff26a8c4" .. L.IDENTIFY_OFFHAND .. "|r")
        end
        local legendHeight=Controls.MeasureWrappedText(self.legend,self.legend:GetText(),self:GetWidth()-24)
        self.legend:SetHeight(legendHeight)
        -- Reserve translated legends below the artwork instead of drawing over it.
        if legendHeight>15 then
            local extra=legendHeight-15
            for _,box in ipairs(self.boxes) do
                if box:IsShown() then
                    local _,_,_,x,y=box:GetPoint(1)
                    box:ClearAllPoints();box:SetPoint("BOTTOMLEFT",self,"BOTTOMLEFT",x,y+extra)
                end
            end
            local index = kind == "HUD" and 1 or 5
            if self.bars[index]:IsShown() then
                local bar=self.bars[index]
                local _,_,_,x,y=bar:GetPoint(1)
                bar:ClearAllPoints();bar:SetPoint("BOTTOMLEFT",self,"BOTTOMLEFT",x,y+extra)
            end
            self:SetHeight(self:GetHeight()+extra)
        end
        self.hudBase = baseY + math.max(0,legendHeight-15)
        if playable then
            local g, w = self.plan.game, self.plan.workspace
            local geometry = table.concat({g.x,g.y,g.w,g.h,w.x,w.y,w.w,w.h}, "/")
            if changed then self:Replay()
            elseif self.geometry ~= geometry then self:Stop() end
            self.geometry = geometry
        end
    end
    return art
end

-- Optional Help exercise. Use only synthetic rectangles. This card has no
-- reference to a placement, calibration, HUD owner or map action.
function Visuals:AttachTour(card, onResize)
    local width = card:GetWidth() - 28
    local top = Controls.GetCardContentTop(card, 32)
    local open = TourButton(card, width)
    open:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -top)
    open:SetText(L.TOUR_BEGIN)
    card:SetHeight(top + 38)
    open:SetScript("OnClick", function()
        if not card.tour then
            local tour = Controls.CreateFrame("Frame", nil, card)
            card.tour = tour
            tour:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -top)
            local art = Visuals:CreateIllustration(tour, width)
            tour.illustration = art
            local heading = Text(tour, width, "GameFontNormal")
            heading:SetPoint("TOPLEFT", tour, "TOPLEFT", 0, 0)
            tour.stepText = heading
            local body = Text(tour, width, "GameFontHighlight")
            body:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -8)
            art:SetPoint("TOPLEFT", body, "BOTTOMLEFT", 0, -10)
            local function Nav(i, label)
                local size = (width-24)/4
                local button = TourButton(tour, size)
                button:SetPoint("BOTTOMLEFT", tour, "BOTTOMLEFT", (i-1)*(size+8), 0)
                button:SetText(label)
                return button
            end
            tour.back = Nav(1, L.BTN_BACK)
            tour.swap = Nav(2, L.TOUR_SWAP)
            tour.next = Nav(3, L.BTN_NEXT)
            tour.close = Nav(4, L.BTN_CLOSE)
            local stages = { "POSITION", "PREVIEW", "HUD", "POSITION" }
            local copy = { L.START_WORKSPACE,
                string.format(L.QUICK_PENDING_BODY, L.IDENTIFY_MAINHAND, L.IDENTIFY_OFFHAND),
                L.TOUR_HUD, L.TOUR_MAP }
            -- WoW reports only the visible lines once a FontString has a fixed
            -- height. Fit every translation unconstrained and keep Next still.
            local bodyHeight, headingHeight = 0, 0
            for step, message in ipairs(copy) do
                local count = string.format(L.STEP_PROGRESS, step, #stages)
                heading:SetText(count)
                headingHeight = math.max(headingHeight, Controls.FitCompactParagraph(heading, count, width))
                body:SetText(message)
                bodyHeight = math.max(bodyHeight, Controls.FitCompactParagraph(body, message, width))
            end
            heading:SetHeight(headingHeight)
            body:SetHeight(bodyHeight)
            tour.body = body
            function tour:Go(step)
                if step < 1 or step > #stages then return end
                self.step = step
                self.back:SetEnabled(step > 1)
                self.next:SetText(step == #stages and L.WHATS_NEW_DONE or L.BTN_NEXT)
                Visuals:SetStepHeading(self, heading, string.format(L.STEP_PROGRESS, step, #stages), width)
                body:SetText(copy[step])
                art:Update(stages[step], nil, nil, self.side)
                art:Show()
                self:SetSize(width, headingHeight + 8 + bodyHeight + art:GetHeight() + 46)
                card:SetHeight(top + self:GetHeight() + 14)
                onResize(card)
            end
            local function Close()
                art:Stop()
                art.kind = nil
                tour:Hide()
                open:Show()
                card:SetHeight(top + 38)
                onResize(card)
            end
            tour.back:SetScript("OnClick", function() tour:Go(tour.step-1) end)
            tour.swap:SetScript("OnClick", function()
                tour.side = tour.side == "DEMO_RIGHT" and "DEMO_LEFT" or "DEMO_RIGHT"
                tour:Go(tour.step)
            end)
            tour.next:SetScript("OnClick", function()
                if tour.step == #stages then Close() else tour:Go(tour.step+1) end
            end)
            tour.close:SetScript("OnClick", Close)
        end
        open:Hide()
        card.tour.side = "DEMO_RIGHT"
        card.tour:Show()
        card.tour:Go(1)
    end)
    return open
end
