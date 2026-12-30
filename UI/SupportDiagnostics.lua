-- Local checks only. Keep support text independent of localized UI and user data.
local _, Offhand = ...
local L, Controls = Offhand.L, Offhand.UIControls
local Support = {}
Offhand.SupportDiagnostics = Support

local function Sorted(t)
    local list = {}
    for key in pairs(t) do list[#list+1] = key end
    table.sort(list)
    return list
end

local function Token(v)
    if issecretvalue and issecretvalue(v) then return "?" end
    if type(v) ~= "string" and type(v) ~= "number" then return "?" end
    v = tostring(v)
    return v:match("^[%w_.%-]+$") and v:sub(1,48) or "?"
end

local function Metadata(key)
    local getter = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    if not getter then return "?" end
    local ok, value = pcall(getter, "Offhand", key)
    if ok then return Token(value) end
    return "?"
end

local function Display()
    local rect, metrics = Offhand.MainhandGeometry.GetCurrentRect()
    if metrics and metrics.isSpanned and Offhand.db and Offhand.db.enabled and not rect.isSpanned then return end
    local workspaces = Offhand.API.GetWorkspaceRects()
    local function Good(r)
        for _, key in ipairs({"left","bottom","right","top"}) do
            local n = r[key]
            if (issecretvalue and issecretvalue(n)) or type(n) ~= "number" or not (math.abs(n)<1e6) then return false end
        end
        return r.right>r.left and r.top>r.bottom and r.left>=-1 and r.bottom>=-1
            and r.right<=rect.screenWidth+1 and r.top<=rect.screenHeight+1
    end
    if not Good(rect) or rect.isSpanned ~= (#workspaces>0) then return end
    for _, w in ipairs(workspaces) do
        if not Good(w) or (math.min(w.right,rect.right)-math.max(w.left,rect.left)>1
            and math.min(w.top,rect.top)-math.max(w.bottom,rect.bottom)>1) then return end
    end
    local setup = ""
    local mismatch = false
    if metrics then
        local status = Token(metrics.topologyStatus)
        mismatch = status=="MISMATCH" and not rect.isSpanned and Offhand.db and Offhand.db.enabled
        setup = string.format("\nWindow %sx%s px | Companion %s | scale %.3f",
            Token(metrics.physicalWidth),Token(metrics.physicalHeight),status,UIParent:GetEffectiveScale())
        if metrics.gamePixelLeft and metrics.gamePixelWidth then
            setup = setup..string.format(" | game x=%.0f width=%.0f",metrics.gamePixelLeft,metrics.gamePixelWidth)
        end
        if metrics.companionVersion then setup=setup.." | writer "..Token(metrics.companionVersion) end
    end
    return string.format("%s | UI %.0fx%.0f | Mainhand %.0f,%.0f %.0fx%.0f | workspaces %d",
        rect.isSpanned and "span" or "single",rect.screenWidth,rect.screenHeight,
        rect.left,rect.bottom,rect.right-rect.left,rect.top-rect.bottom,#workspaces)..setup, mismatch
end

-- The snapshot is rebuilt on demand. Keep the Discord block below one
-- message even for a heavily modified UI. Prioritize current problems.
function Support.Run(advanced)
    local s = Offhand.AddonResilience:Inspect()
    local ok, display, mismatch = pcall(Display)
    if not ok or not display then
        display = "Check display bounds"
        s.issues = s.issues + 1
    elseif mismatch then
        s.issues = s.issues + 1
    end
    local extra, measured = {}, 0
    if Offhand.SupportChecks and ok and not mismatch and display~="Check display bounds" then
        local success, lines, warnings, count = pcall(Offhand.SupportChecks.Run,advanced)
        if success then
            extra, measured = lines, count
            s.issues = s.issues + warnings
        else
            s.issues = s.issues + 1
            extra[1] = "Frame checks unavailable"
        end
    end
    local version, build = GetBuildInfo()
    local modeOK, pad = pcall(Offhand.API.IsGamepadUIEnabled)
    local mode = modeOK and (pad and "gamepad" or "keyboard") or "input unknown"
    local candidate = Metadata("X-Offhand-Candidate")
    local rows = {
        "Offhand "..Metadata("Version").." "..Metadata("X-Offhand-Release")
            ..(candidate ~= "?" and " "..candidate or ""),
        "WoW "..Token(version).."."..Token(build).." | "..mode
            ..(Offhand.db and Offhand.db.enabled and " | enabled" or " | inactive")
            ..(InCombatLockdown and InCombatLockdown() and " | combat" or ""),
        display,
        string.format("Registered %d (callbacks %d) | saved %d (waiting %d) | measured %d | findings %d",
            s.registered,s.callbacks,s.rules,s.waiting,measured,s.issues),
    }
    local function Append(label, items, limit)
        if #items == 0 then return end
        local line = label
        for i, item in ipairs(items) do
            if #line+#item+2 > limit then
                line = line.." (+"..(#items-i+1)..")"
                break
            end
            line = line..(i==1 and " " or ", ")..item
        end
        rows[#rows+1] = line
    end
    local issues, modules = {}, {}
    for _, finding in ipairs(Sorted(s.findings)) do
        issues[#issues+1] = finding.." x"..s.findings[finding]
    end
    for _, name in ipairs(Sorted(s.loaded)) do
        modules[#modules+1] = name.." "..s.loaded[name]
    end
    Append("Check", issues, 360)
    local used=#table.concat(rows,"\n")
    local limit=1870-math.min(#table.concat(modules,", ")+10,advanced and 140 or 360)
    for i,line in ipairs(extra) do
        if used+#line+1>limit then
            rows[#rows+1]="(+"..(#extra-i+1).." more)"
            break
        end
        rows[#rows+1]=line
        used=used+#line+1
    end
    Append("Loaded", modules, 1870-#table.concat(rows,"\n"))
    return table.concat(rows,"\n"), s.issues, #modules, s.waiting, mismatch
end

function Support.Print(mode)
    if mode=="capture" then
        if Offhand.SupportChecks.Start(function() Support.Print("") end) or Offhand.SupportChecks.Running() then
            Offhand:Print(L.DIAG_RUNNING)
        else Offhand:Print(L.DIAG_FAIL) end
        return
    end
    local ok,report=pcall(Support.Run,mode=="advanced")
    if not ok then Offhand:Print(L.DIAG_FAIL); return end
    for line in report:gmatch("[^\n]+") do Offhand:Print("%s",line) end
    Offhand:Print(L.DIAG_MORE)
end

function Support.Create(parent, createCard, resize)
    local card = createCard(parent, L.DIAG_TITLE, 100)
    local top = Controls.GetCardContentTop(card, 32)
    local text = card:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    text:SetPoint("TOPLEFT", 14, -top)
    text:SetWidth(634)
    text:SetJustifyH("LEFT")
    if text.SetWordWrap then text:SetWordWrap(true) end
    local function Button(label)
        local b = Controls.CreateFrame("Button",nil,card,"UIPanelButtonTemplate")
        b:SetSize(210,26)
        b:SetText(label)
        return b
    end
    local run, selectReport = Button(L.DIAG_RUN), Button(L.DIAG_SELECT)
    run:SetPoint("BOTTOMLEFT",14,12)
    selectReport:SetPoint("LEFT",run,"RIGHT",10,0)
    selectReport:Hide()
    local box, report, measure
    local function Select()
        if not box or not report then return end
        box:SetFocus()
        box:HighlightText()
    end
    local function SetStatus(message)
        text:SetText(message)
        return top + Controls.MeasureWrappedText(text,message,634) + 10
    end
    card:SetHeight(SetStatus(L.DIAG_INTRO)+44)
    selectReport:SetScript("OnClick", Select)
    local checks=Offhand.SupportChecks
    local details, capture, advanced
    local function Draw()
        local ok, result, issues, loaded, waiting, mismatch = pcall(Support.Run,advanced)
        if not ok then
            if box then box:ClearFocus(); box:Hide() end
            report = nil
            selectReport:Hide()
            card:SetHeight(SetStatus(L.DIAG_FAIL)+(checks and 76 or 44))
            resize(card)
            return
        end
        local status = issues==0 and "|cff72dd92"..L.DIAG_CLEAR or "|cffffc45c"..string.format(L.DIAG_WARN,issues)
        local hint = mismatch and ("\n"..L.TOPOLOGY_MISMATCH) or ""
        local running=checks and checks.Running()
        local y = SetStatus(status.."|r  "..string.format(L.DIAG_RESULT,loaded,waiting)..hint.."\n"..
            (running and L.DIAG_RUNNING or L.DIAG_COPY))
        if checks then
            details:SetText(advanced and L.DIAG_SUMMARY or L.DIAG_DETAILS)
            capture:SetText(running and L.DIAG_BUSY or L.DIAG_CAPTURE)
            y=y+66
        end
        if not box then
            box = Controls.CreateFrame("EditBox",nil,card)
            box:SetAutoFocus(false)
            box:SetMultiLine(true)
            box:SetFontObject(GameFontHighlight)
            measure = card:CreateFontString(nil,"ARTWORK","GameFontHighlight")
            measure:SetWidth(630)
            if measure.SetWordWrap then measure:SetWordWrap(true) end
            measure:Hide()
            box:SetWidth(630)
            box:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
            box:SetScript("OnHide",function(self) self:ClearFocus() end)
            box:SetScript("OnTextChanged",function(self)
                if report and self:GetText() ~= report then self:SetText(report); Select() end
            end)
        end
        report = result
        box:ClearAllPoints()
        box:SetPoint("TOPLEFT",16,-y)
        box:SetText(report)
        box:Show()
        measure:SetText(report)
        local height = Controls.MeasureWrappedText(measure,report,630,15)+20
        box:SetHeight(height)
        selectReport:Show()
        card:SetHeight(y+height+(checks and 14 or 48))
        resize(card)
    end
    run:SetScript("OnClick",function() advanced=false; Draw() end)
    if not checks then return card end
    details,capture=Button(L.DIAG_DETAILS),Button(L.DIAG_CAPTURE)
    local function Position(y)
        for i,b in ipairs({run,selectReport,details,capture}) do
            b:ClearAllPoints()
            b:SetWidth(311)
            b:SetPoint("TOPLEFT",14+((i-1)%2)*320,-y-math.floor((i-1)/2)*31)
        end
        return y
    end
    local original=SetStatus
    SetStatus=function(message) return Position(original(message)) end
    card:SetHeight(SetStatus(L.DIAG_INTRO)+76)
    details:SetScript("OnClick",function() advanced=not advanced; Draw() end)
    capture:SetScript("OnClick",function()
        if checks.Start(function()
            if card:IsVisible() then Draw() else capture:SetText(L.DIAG_CAPTURE) end
        end) or checks.Running() then Draw() else Offhand:Print(L.DIAG_FAIL) end
    end)
    return card
end
