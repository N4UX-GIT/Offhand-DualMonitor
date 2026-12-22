-- A Beta 54 automatic choice can also be an inherited Beta 53 default.
-- Review the active profile after setup, separately from account-wide news.
local _, Offhand = ...
if not Offhand.isForever then return end

local L, Controls = Offhand.L, Offhand.UIControls
local Recovery = {}
Offhand.ScaleRecovery = Recovery
local card
local later = setmetatable({}, { __mode = "k" })
local previewSeconds = 15

local function Pending(db)
    return db and db.enabled and db.reviewBeta54Scale == true and db.hudScaleExplicit == false
        and math.abs((tonumber(db.hudScale) or 0) - 0.70) <= 0.00001 and not later[db]
end

function Recovery:IsShown()
    return card and card:IsShown()
end

function Recovery:CanOffer(m)
    if not Pending(Offhand.db) or not m or not m.isSpanned or m.manualCanvasState == "EXACT_REQUIRED"
        or Offhand._loggingOut or Offhand._displayGeometryTransitionActive
        or not Offhand.Viewport:CanUseNativeHUDScale() or Offhand:IsBlizzardInputReserved()
        or not Offhand:IsSetupComplete() or Offhand:GetOnboardingResumeStep()
        or Offhand.Wizard and Offhand.Wizard:IsOpen()
        or Offhand.Onboarding and Offhand.Onboarding:IsOpen()
        or EditModeManagerFrame and EditModeManagerFrame.IsEditModeActive and EditModeManagerFrame:IsEditModeActive()
        or Offhand.Bridges and Offhand.Bridges.IsEditModeActive and Offhand.Bridges:IsEditModeActive() then
        return false
    end
    return true
end

local function Reapply()
    if not Offhand._loggingOut then Offhand:ApplyFullLayout() end
end

local function StopPreview()
    if not Offhand.Viewport.previewHUDProfile then return end
    Offhand.Viewport.previewHUDProfile = nil
    card.remaining = nil
    -- A prior preserve-scale request may already be in the combat queue.
    -- Recompute from the current profile after combat, never a saved callback value.
    Offhand:RunOrQueueCombat(Reapply)
end

function Recovery:Interrupt()
    if self:IsShown() then card:Hide() end
end

local function Finish(choice)
    if not Recovery:IsShown() then return end
    local news = Offhand.WhatsNew
    local resume = news.afterDismiss
    news.afterDismiss = nil
    local db = card.profile
    if choice and db == Offhand.db and not InCombatLockdown()
        and Recovery:CanOffer(Offhand.Viewport:GetMetrics()) then
        if choice == "later" then
            later[db] = true
        else
            Controls.SetHUDScale(choice == "fixed" and 0.70 or nil)
            Offhand.Viewport.previewHUDProfile = nil
            Offhand.ForeverPersistence:SaveProfileSnapshot(true)
        end
    end
    card:Hide()
    if db == Offhand.db and not db.reviewBeta54Scale then
        Reapply()
        if Offhand.Options and Offhand.Options.RefreshPanel then Offhand.Options:RefreshPanel() end
    end
    if resume and not Offhand._loggingOut then C_Timer.After(0, resume) end
end

local function Render(m)
    local f = card
    local width = math.max(340, math.min(520, m.gameWidth - 32))
    local inner = width - 40
    local text = f.remaining and L.SCALE_REVIEW_TRIAL:format(math.ceil(f.remaining))
        or L.SCALE_REVIEW_BODY:format(f.name, f.percent)
    f.body:SetText(text)
    local top = Controls.FitCompactParagraph(f.title, L.SCALE_REVIEW_TITLE, inner) + 26
    f.body:SetPoint("TOPLEFT", 20, -top)
    local y = top + Controls.FitCompactParagraph(f.body, text, inner) + 14
    f.preview:SetText(f.remaining and L.REGION_SCALE_CANCEL or L.SCALE_REVIEW_PREVIEW)
    for _, button in ipairs(f.buttons) do
        button:SetSize(inner, 30)
        button:SetPoint("TOPLEFT", 20, -y)
        y = y + 35
    end
    f:SetSize(width, y + 10)
    Controls.FitDialog(f, m)
end

local function Preview()
    if not Recovery:IsShown() or InCombatLockdown() or card.profile ~= Offhand.db
        or not Recovery:CanOffer(Offhand.Viewport:GetMetrics()) then return end
    if card.remaining then
        StopPreview()
    else
        card.remaining = previewSeconds
        Offhand.Viewport.previewHUDProfile = card.profile
        Reapply()
    end
    if Recovery:IsShown() then Render(Offhand.Viewport:GetMetrics()) end
end

local function CreateCard()
    local f = CreateFrame("Frame", "OffhandScaleRecoveryFrame", UIParent, "BackdropTemplate")
    f:Hide()
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:EnableMouse(true)
    f.uiSetupSurface = true
    f.fitOnMainhand = true
    function f:ApplyDialogAnchor(m, scale)
        if not m or not m.isSpanned then return end
        self:ClearAllPoints()
        self:SetPoint("CENTER", UIParent, "BOTTOMLEFT",
            (m.gameLeft + m.gameWidth / 2) / scale, (m.gameBottom + m.gameHeight * 0.62) / scale)
        return true
    end
    Controls.RegisterDialog(f)
    f.title = f:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    f.title:SetText(L.SCALE_REVIEW_TITLE)
    f.title:SetPoint("TOPLEFT", 20, -16)
    f.title:SetJustifyH("LEFT")
    f.body = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    f.body:SetJustifyH("LEFT")
    local function Button(label, action)
        local b = Controls.CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        b:SetText(label)
        b:SetScript("OnClick", action)
        return b
    end
    f.preview = Button(L.SCALE_REVIEW_PREVIEW, Preview)
    f.fixed = Button(L.SCALE_REVIEW_FIXED, function() Finish("fixed") end)
    f.auto = Button(L.SCALE_REVIEW_AUTO, function() Finish("auto") end)
    f.later = Button(L.CHARACTER_SETUP_LATER, function() Finish("later") end)
    f.buttons = {f.preview, f.fixed, f.auto, f.later}
    f:EnableKeyboard(true)
    f:SetPropagateKeyboardInput(true)
    f:SetScript("OnKeyDown", function(self, key)
        if InCombatLockdown() then return end
        local escape = key == "ESCAPE" and not Offhand:IsBlizzardInputReserved()
            and not (GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus())
        self:SetPropagateKeyboardInput(not escape)
        if escape then Finish("later") end
    end)
    f:RegisterEvent("PLAYER_REGEN_DISABLED")
    f:RegisterEvent("DISPLAY_SIZE_CHANGED")
    f:SetScript("OnEvent", function(self, event)
        if self:IsShown() then Finish() end
    end)
    f:SetScript("OnHide", function(self)
        self.profile, self.remaining = nil, nil
        StopPreview()
    end)
    f:SetScript("OnUpdate", function(self, elapsed)
        if not self.remaining then return end
        local last = math.ceil(self.remaining)
        self.remaining = self.remaining - elapsed
        if self.remaining <= 0 then StopPreview() end
        if self:IsShown() and (not self.remaining or last ~= math.ceil(self.remaining)) then
            Render(Offhand.Viewport:GetMetrics())
        end
    end)
    return f
end

function Recovery:Show(metrics)
    if self:IsShown() then return end
    card = card or CreateCard()
    Controls.StyleSurface(card, "window")
    card.profile = Offhand.db
    card.name = OffhandCharDB.activeProfile or "Default"
    card.percent = math.floor(Offhand.Viewport:GetHUDScale() * 100 + 0.5)
    card:SetPropagateKeyboardInput(true)
    Render(metrics)
    card:Show()
end

-- A player can sign in on one display and span later, or switch profiles
-- after the account's release guide has already been acknowledged.
function Recovery:Refresh(metrics)
    if self:IsShown() then
        if card.profile ~= Offhand.db or not self:CanOffer(metrics or Offhand.Viewport:GetMetrics()) then
            Finish()
        end
        return
    end
    if not self.entry or self.queued or not Pending(Offhand.db) or Offhand.WhatsNew:IsShown() then return end
    self.queued = true
    C_Timer.After(0, function()
        self.queued = nil
        if not Offhand.WhatsNew:IsShown() and self:CanOffer(Offhand.Viewport:GetMetrics()) then
            self.entry()
        end
    end)
end
