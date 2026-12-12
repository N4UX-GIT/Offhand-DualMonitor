-- Click-through corner drag indicator for manual window spanning.
local _, Offhand = ...
local Controls, L = Offhand.UIControls, Offhand.L
local Guide = {}
Offhand.ManualDragGuide = Guide

local CARD_WIDTH = 336
local HINT_WIDTH = 296
local PAD = 14
local ARROW_SIZE = 36
local ARROW_GAP = 10
local HEAD_COLS = 11
local EDGE_MARGIN = 16
local HINT_MARGIN = 18

local mainFrame
local anchorHintFrame

local function SetSolid(tex, r, g, b, a)
    if tex.SetColorTexture then
        tex:SetColorTexture(r, g, b, a)
    elseif tex.SetTexture then
        tex:SetTexture(r, g, b, a)
    end
end

local function CreateSurface(name)
    local f = Controls.CreateFrame("Frame", name, UIParent,
        not Offhand.isLegacyWrath and "BackdropTemplate" or nil)
    f:Hide()
    f:SetFrameStrata("TOOLTIP")
    f:EnableMouse(false)
    if f.SetBackdrop then
        f:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 2,
        })
        f:SetBackdropColor(0.06, 0.07, 0.10, 0.94)
        f:SetBackdropBorderColor(1.0, 0.78, 0.16, 0.95)
    end
    return f
end

local function CreateText(parent, font)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
    fs:SetJustifyH("LEFT")
    if fs.SetWordWrap then fs:SetWordWrap(true) end
    return fs
end

local function BuildGoldenArrow(parent)
    local arrow = CreateFrame("Frame", nil, parent)
    arrow:SetSize(ARROW_SIZE, ARROW_SIZE)
    arrow:EnableMouse(false)

    local function BarPair()
        local shadow = arrow:CreateTexture(nil, "BACKGROUND")
        SetSolid(shadow, 0.05, 0.05, 0.07, 0.88)
        local fill = arrow:CreateTexture(nil, "ARTWORK")
        SetSolid(fill, 1.0, 0.80, 0.14, 1.0)
        return { shadow = shadow, fill = fill }
    end

    local shaft = BarPair()
    local head = {}
    for i = 1, HEAD_COLS do
        head[i] = BarPair()
    end

    local function PlacePair(pair, point, x, y, w, h)
        pair.shadow:ClearAllPoints()
        pair.shadow:SetPoint(point, arrow, point, x + (point == "RIGHT" and 1 or -1), y + (point == "TOP" and 1 or -1))
        pair.shadow:SetSize(w + 2, h + 2)
        pair.fill:ClearAllPoints()
        pair.fill:SetPoint(point, arrow, point, x, y)
        pair.fill:SetSize(w, h)
    end

    function arrow:SetTone(ready)
        local r, g, b = 1.0, 0.80, 0.14
        if ready then r, g, b = 0.24, 0.86, 0.50 end
        SetSolid(shaft.fill, r, g, b, 1.0)
        for i = 1, HEAD_COLS do
            SetSolid(head[i].fill, r, g, b, 1.0)
        end
    end

    function arrow:SetDirection(dir)
        self.direction = dir
        if dir == "RIGHT" then
            PlacePair(shaft, "LEFT", 2, 0, 16, 6)
            for i = 1, HEAD_COLS do
                PlacePair(head[i], "LEFT", 14 + (i - 1) * 2, 0, 2, 24 - (i - 1) * 2)
            end
        elseif dir == "LEFT" then
            PlacePair(shaft, "RIGHT", -2, 0, 16, 6)
            for i = 1, HEAD_COLS do
                PlacePair(head[i], "RIGHT", -(14 + (i - 1) * 2), 0, 2, 24 - (i - 1) * 2)
            end
        elseif dir == "UP" then
            PlacePair(shaft, "BOTTOM", 0, 2, 6, 16)
            for i = 1, HEAD_COLS do
                PlacePair(head[i], "BOTTOM", 0, 14 + (i - 1) * 2, 24 - (i - 1) * 2, 2)
            end
        else
            PlacePair(shaft, "TOP", 0, -2, 6, 16)
            for i = 1, HEAD_COLS do
                PlacePair(head[i], "TOP", 0, -(14 + (i - 1) * 2), 24 - (i - 1) * 2, 2)
            end
        end
    end

    return arrow
end

local function EnsureFrames()
    if not mainFrame then
        mainFrame = CreateSurface("OffhandManualDragGuideFrame")
        mainFrame.arrow = BuildGoldenArrow(mainFrame)
        mainFrame.title = CreateText(mainFrame, "GameFontNormalLarge")
        mainFrame.body = CreateText(mainFrame, "GameFontHighlight")
        mainFrame.sizeText = CreateText(mainFrame, "GameFontHighlightSmall")
        mainFrame.tipText = CreateText(mainFrame, "GameFontHighlightSmall")
        if mainFrame.tipText.SetTextColor then
            mainFrame.tipText:SetTextColor(0.76, 0.78, 0.84, 1)
        end
        mainFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
        mainFrame:RegisterEvent("PLAYER_LEAVING_WORLD")
        mainFrame:SetScript("OnEvent", function() Guide:Hide() end)
        mainFrame:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
    end
    if not anchorHintFrame then
        anchorHintFrame = CreateSurface("OffhandManualAnchorHintFrame")
        if anchorHintFrame.SetBackdropBorderColor then
            anchorHintFrame:SetBackdropBorderColor(0.78, 0.65, 0.24, 0.85)
        end
        anchorHintFrame.arrow = BuildGoldenArrow(anchorHintFrame)
        anchorHintFrame.text = CreateText(anchorHintFrame, "GameFontHighlightSmall")
        if anchorHintFrame.text.SetTextColor then
            anchorHintFrame.text:SetTextColor(0.95, 0.90, 0.72, 1)
        end
    end
    return mainFrame, anchorHintFrame
end

local VALID_SIDES = {
    LEFT = { dir = "LEFT", anchor = "BOTTOMLEFT", x = EDGE_MARGIN, y = EDGE_MARGIN, dx = -1, dy = 0 },
    RIGHT = { dir = "RIGHT", anchor = "BOTTOMRIGHT", x = -EDGE_MARGIN, y = EDGE_MARGIN, dx = 1, dy = 0 },
    TOP = { dir = "UP", anchor = "TOP", x = 0, y = -EDGE_MARGIN, dx = 0, dy = 1 },
    BOTTOM = { dir = "DOWN", anchor = "BOTTOM", x = 0, y = EDGE_MARGIN, dx = 0, dy = -1 },
}

local function IsDragReady(offhandSide, width, height, guessWidth, guessHeight, startWidth, startHeight)
    if not width or not height then return false end
    if guessWidth and guessHeight then
        return math.abs(width - guessWidth) <= guessWidth * 0.03
            and math.abs(height - guessHeight) <= math.max(guessHeight * 0.03, 96)
    end
    if startWidth and startHeight then
        if offhandSide == "LEFT" or offhandSide == "RIGHT" then
            return width >= startWidth * 1.15
        end
        return height >= startHeight * 1.15
    end
    return false
end

local function PlaceParagraph(fs, parent, text, x, y, width)
    if not text or text == "" then
        fs:SetText("")
        fs:Hide()
        return 0
    end
    fs:Show()
    fs:SetText(text)
    local h = Controls.FitCompactParagraph(fs, text, width)
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    fs:SetWidth(width)
    return h
end

function Guide:ResetSession()
    self.sessionOwner = nil
    self.startWidth = nil
    self.startHeight = nil
end

function Guide:Hide()
    self.shown = false
    self.offhandSide = nil
    if mainFrame then
        mainFrame:SetScript("OnUpdate", nil)
        mainFrame:Hide()
    end
    if anchorHintFrame then
        anchorHintFrame:Hide()
    end
end

function Guide:Show(owner, offhandSide, estimate)
    local spec = VALID_SIDES[offhandSide]
    if not spec or (InCombatLockdown and InCombatLockdown()) then
        self:Hide()
        return false
    end

    if self.sessionOwner ~= owner then
        self.sessionOwner = owner
        self.startWidth = nil
        self.startHeight = nil
    end

    local width = estimate and estimate.width
    local height = estimate and estimate.height
    local guessWidth = estimate and estimate.guessWidth
    local guessHeight = estimate and estimate.guessHeight
    if not self.startWidth and width and height then
        self.startWidth, self.startHeight = width, height
    end

    local ready = IsDragReady(offhandSide, width, height, guessWidth, guessHeight, self.startWidth, self.startHeight)
    local frame, hint = EnsureFrames()
    self.frame, self.hintFrame = frame, hint
    self.shown = true
    self.offhandSide = offhandSide
    self.ready = ready

    if frame.SetBackdropBorderColor then
        if ready then
            frame:SetBackdropBorderColor(0.24, 0.86, 0.50, 0.95)
        else
            frame:SetBackdropBorderColor(1.0, 0.78, 0.16, 0.95)
        end
    end
    if frame.title.SetTextColor then
        if ready then
            frame.title:SetTextColor(0.35, 0.92, 0.58, 1)
        else
            frame.title:SetTextColor(1.0, 0.82, 0.18, 1)
        end
    end

    frame.arrow:SetDirection(spec.dir)
    frame.arrow:SetTone(ready)

    local horizontal = offhandSide == "LEFT" or offhandSide == "RIGHT"
    local textX = offhandSide == "LEFT" and (PAD + ARROW_SIZE + ARROW_GAP) or PAD
    local textWidth = horizontal and (CARD_WIDTH - 2 * PAD - ARROW_SIZE - ARROW_GAP) or (CARD_WIDTH - 2 * PAD)
    local y = offhandSide == "TOP" and (PAD + ARROW_SIZE + 8) or PAD

    local titleStr = ready and L.MANUAL_DRAG_READY_TITLE or L["MANUAL_DRAG_TITLE_" .. offhandSide]
    local bodyStr = ready and L.MANUAL_DRAG_READY_BODY or L["MANUAL_DRAG_BODY_" .. offhandSide]
    local sizeStr = ""
    if width and height then
        sizeStr = (guessWidth and guessHeight)
            and string.format(L.MANUAL_DRAG_SIZE_PROGRESS, width, height, guessWidth, guessHeight)
            or string.format(L.MANUAL_DRAG_SIZE_ONLY, width, height)
    end
    local tipStr = not ready and L.MANUAL_DRAG_MAXIMIZED_TIP or nil

    y = y + PlaceParagraph(frame.title, frame, titleStr, textX, y, textWidth) + 6
    y = y + PlaceParagraph(frame.body, frame, bodyStr, textX, y, textWidth)
    if sizeStr ~= "" then
        y = y + 6 + PlaceParagraph(frame.sizeText, frame, sizeStr, textX, y + 6, textWidth)
    else
        frame.sizeText:SetText("")
        frame.sizeText:Hide()
    end
    if tipStr then
        y = y + 6 + PlaceParagraph(frame.tipText, frame, tipStr, textX, y + 6, textWidth)
    else
        frame.tipText:SetText("")
        frame.tipText:Hide()
    end

    local cardHeight = y + (offhandSide == "BOTTOM" and (ARROW_SIZE + 8) or 0) + PAD
    frame:SetSize(CARD_WIDTH, cardHeight)

    local sw = UIParent and UIParent.GetWidth and UIParent:GetWidth() or 1920
    local sh = UIParent and UIParent.GetHeight and UIParent:GetHeight() or 1080
    local scale = 1
    if sw > 0 and sh > 0 then
        scale = math.max(0.5, math.min(1, (sw * 0.42) / CARD_WIDTH, (sh * 0.35) / cardHeight))
    end
    local bounds = owner and owner.GetDialogBounds and Offhand.Viewport and Offhand.Viewport.GetMetrics
        and owner:GetDialogBounds(Offhand.Viewport:GetMetrics()) or nil
    local topClipped = bounds and bounds.isSpanned and bounds.gameWidth and bounds.gameWidth > 0
        and bounds.gameTop and bounds.gameTop < sh - 4
    frame:SetScale(scale)
    frame:ClearAllPoints()
    if offhandSide == "TOP" and topClipped then
        frame:SetPoint("TOP", UIParent, "BOTTOMLEFT",
            (bounds.gameLeft + bounds.gameRight) / (2 * scale), (bounds.gameTop - EDGE_MARGIN) / scale)
    else
        frame:SetPoint(spec.anchor, UIParent, spec.anchor, spec.x / scale, spec.y / scale)
    end

    local arrow = frame.arrow
    arrow.dx, arrow.dy = spec.dx, spec.dy
    if offhandSide == "RIGHT" then
        arrow.baseAnchor, arrow.baseX, arrow.baseY = "RIGHT", -10, 0
    elseif offhandSide == "LEFT" then
        arrow.baseAnchor, arrow.baseX, arrow.baseY = "LEFT", 10, 0
    elseif offhandSide == "TOP" then
        arrow.baseAnchor, arrow.baseX, arrow.baseY = "TOP", 0, -10
    else
        arrow.baseAnchor, arrow.baseX, arrow.baseY = "BOTTOM", 0, 10
    end
    arrow:ClearAllPoints()
    arrow:SetPoint(arrow.baseAnchor, frame, arrow.baseAnchor, arrow.baseX, arrow.baseY)

    if not ready and horizontal then
        local hintDir = (offhandSide == "LEFT") and "RIGHT" or "LEFT"
        local hintDx = (offhandSide == "LEFT") and 1 or -1
        hint.arrow:SetDirection(hintDir)
        hint.arrow:SetTone(false)

        local hintText = L.MANUAL_DRAG_ANCHOR_HINT
        hint.text:SetText(hintText)
        local hintTextX = (offhandSide == "RIGHT") and (12 + ARROW_SIZE + ARROW_GAP) or 12
        local hintTextWidth = HINT_WIDTH - 24 - ARROW_SIZE - ARROW_GAP
        local hintTextHeight = Controls.FitCompactParagraph(hint.text, hintText, hintTextWidth)
        local hintHeight = math.max(hintTextHeight + 20, ARROW_SIZE + 16)
        local hintTextY = math.floor((hintHeight - hintTextHeight) / 2)
        hint.text:ClearAllPoints()
        hint.text:SetPoint("TOPLEFT", hint, "TOPLEFT", hintTextX, -hintTextY)
        hint.text:SetWidth(hintTextWidth)
        hint:SetSize(HINT_WIDTH, hintHeight)

        hint.arrow.dx, hint.arrow.dy = hintDx, 0
        hint.arrow.baseAnchor = (offhandSide == "LEFT") and "RIGHT" or "LEFT"
        hint.arrow.baseX = (offhandSide == "LEFT") and -10 or 10
        hint.arrow.baseY = 0
        hint.arrow:ClearAllPoints()
        hint.arrow:SetPoint(hint.arrow.baseAnchor, hint, hint.arrow.baseAnchor, hint.arrow.baseX, hint.arrow.baseY)

        local hintScale = 1
        if sw > 0 and sh > 0 then
            hintScale = math.max(0.5, math.min(1, (sw * 0.36) / HINT_WIDTH, (sh * 0.22) / hintHeight))
        end
        hint:SetScale(hintScale)
        hint:ClearAllPoints()
        if topClipped then
            if offhandSide == "RIGHT" then
                hint:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT",
                    (bounds.gameLeft + HINT_MARGIN) / hintScale, (bounds.gameTop - HINT_MARGIN) / hintScale)
            else
                hint:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT",
                    (bounds.gameRight - HINT_MARGIN) / hintScale, (bounds.gameTop - HINT_MARGIN) / hintScale)
            end
        elseif offhandSide == "RIGHT" then
            hint:SetPoint("TOPLEFT", UIParent, "TOPLEFT", HINT_MARGIN / hintScale, -HINT_MARGIN / hintScale)
        else
            hint:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -HINT_MARGIN / hintScale, -HINT_MARGIN / hintScale)
        end
        hint:Show()
    else
        hint:Hide()
    end

    if ready then
        frame:SetScript("OnUpdate", nil)
    else
        local phase = 0
        local hintArrow = horizontal and hint.arrow or nil
        frame:SetScript("OnUpdate", function(_, elapsed)
            phase = (phase + (elapsed or 0)) % 0.9
            local offset = (math.sin(phase * (math.pi * 2 / 0.9)) * 0.5 + 0.5) * 6
            arrow:ClearAllPoints()
            arrow:SetPoint(arrow.baseAnchor, frame, arrow.baseAnchor,
                arrow.baseX + arrow.dx * offset, arrow.baseY + arrow.dy * offset)
            if hintArrow then
                hintArrow:ClearAllPoints()
                hintArrow:SetPoint(hintArrow.baseAnchor, hint, hintArrow.baseAnchor,
                    hintArrow.baseX + hintArrow.dx * offset, hintArrow.baseY)
            end
        end)
    end
    frame:Show()

    return true
end
