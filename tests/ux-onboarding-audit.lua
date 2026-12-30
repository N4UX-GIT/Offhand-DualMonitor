-- Regression coverage for the UX & onboarding audit fixes (Lua 5.1).
StaticPopupDialogs, SlashCmdList, UISpecialFrames = {}, {}, {}
local frames, cvars, prints = {}, {}, {}
local metadata = {}
for line in io.lines("Offhand.toc") do
    local key, value = line:match("^## ([^:]+):%s*(.-)%s*$")
    if key then metadata[key] = value end
end

GetBuildInfo = function() return "12.1.7", "70888", "synthetic", 120107 end
GetAddOnMetadata = function(_, key) return metadata[key] end
InCombatLockdown = function() return false end
RegisterCVar = function(key, default) if cvars[key] == nil then cvars[key] = default end end
GetCVar = function(key) return cvars[key] end
SetCVar = function(key, value) cvars[key] = tostring(value) end
GetCVarInfo = function(key) return cvars[key], "0", false, false, false, false, false end
C_Timer = { After = function() end }
GetScreenWidth = function() return 4000 end
GetScreenHeight = function() return 2560 end
GetPhysicalScreenSize = function() return 4000, 2560 end
GetLocale = function() return "enUS" end
strtrim = function(s) return s:match("^%s*(.-)%s*$") end
strsplit = function(_, s) return s:match("^(%S+)%s*(.*)$") end
UnitName = function() return "Tester" end
UnitFullName = function() return "Tester", "Realm" end
GetNormalizedRealmName = function() return "Realm" end
tinsert = table.insert
wipe = function(t) for k in pairs(t) do t[k] = nil end end

local function Widget(kind, name, parent, template)
    local f = {
        kind = kind, name = name, parent = parent, template = template,
        shown = true, enabled = true, scripts = {}, hooks = {}, children = {}, points = {},
        scale = 1, width = 100, height = 24, text = "", offset = 0,
    }
    function f:RegisterEvent() end
    function f:UnregisterAllEvents() end
    function f:SetScript(event, fn) self.scripts[event] = fn end
    function f:HookScript(event, fn)
        self.hooks[event] = self.hooks[event] or {}
        self.hooks[event][#self.hooks[event] + 1] = fn
    end
    function f:Fire(event, ...)
        if self.scripts[event] then self.scripts[event](self, ...) end
        for _, fn in ipairs(self.hooks[event] or {}) do fn(self, ...) end
    end
    function f:CreateFontString() return Widget("FontString", nil, self) end
    function f:CreateTexture() return Widget("Texture", nil, self) end
    function f:SetFontString(label) self.label = label end
    function f:GetFontString() return self.label or self end
    function f:SetNormalFontObject() end
    function f:SetHighlightFontObject() end
    function f:SetDisabledFontObject() end
    function f:SetWordWrap() end
    function f:SetSize(w, h) self.width, self.height = w, h end
    function f:SetWidth(w) self.width = w end
    function f:SetHeight(h) self.height = h end
    function f:GetWidth() return self.width end
    function f:GetHeight() return self.height end
    function f:GetStringWidth() return #self.text * 6 end
    function f:GetStringHeight()
        local _, lines = self.text:gsub("\n", "\n")
        return (lines + 1) * 14
    end
    function f:SetScale(scale) self.scale = scale end
    function f:GetScale() return self.scale end
    function f:GetEffectiveScale() return self.scale end
    function f:ClearAllPoints() self.points = {} end
    function f:SetPoint(point, rel, relPoint, x, y)
        self.points[point] = { point = point, rel = rel, relPoint = relPoint, x = x or 0, y = y or 0 }
    end
    function f:GetPoint()
        local _, first = next(self.points)
        if first then return first.point, first.rel, first.relPoint, first.x, first.y end
    end
    function f:SetText(text) self.text = tostring(text or "") end
    function f:GetText() return self.text end
    function f:SetEnabled(enabled) self.enabled = enabled end
    function f:IsEnabled() return self.enabled end
    function f:SetChecked(v) self.checked = v == true end
    function f:GetChecked() return self.checked == true end
    function f:Click() if self.shown and self.enabled and self.scripts.OnClick then self.scripts.OnClick(self) end end
    function f:SetScrollChild(child) self.scrollChild = child end
    function f:GetScrollChild() return self.scrollChild end
    function f:SetVerticalScroll(offset) self.offset = offset end
    function f:GetVerticalScroll() return self.offset end
    function f:SetMinMaxValues() end
    function f:SetValueStep() end
    function f:SetObeyStepOnDrag() end
    function f:SetValue(v) self.value = v end
    function f:GetValue() return self.value or 0 end
    function f:EnableMouseWheel() end
    function f:EnableKeyboard(value) self.keyboard = value end
    function f:SetPropagateKeyboardInput(value) self.propagate = value end
    function f:SetTextColor() end
    function f:SetColorTexture() end
    function f:SetTexture(path) self.texturePath = path end
    function f:SetAllPoints(target) self.cover = target end
    function f:SetVertexColor() end
    function f:SetBackdrop() end
    function f:SetBackdropColor() end
    function f:SetBackdropBorderColor() end
    function f:SetFrameStrata() end
    function f:SetToplevel() end
    function f:SetFrameLevel() end
    function f:SetClampedToScreen() end
    function f:EnableMouse() end
    function f:RegisterForDrag() end
    function f:SetMovable() end
    function f:SetResizable() end
    function f:SetResizeBounds() end
    function f:SetJustifyH() end
    function f:SetJustifyV() end
    function f:SetAutoFocus() end
    function f:SetMaxLetters() end
    function f:SetAlpha(a) self.alpha = a end
    function f:IsShown() return self.shown end
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false end
    function f:Raise() end
    function f:ClearFocus() self.focus = false end
    function f:SetFocus() self.focus = true end
    function f:HasFocus() return self.focus end
    function f:HighlightText() end
    function f:SetThumbTexture() end
    function f:GetThumbTexture() return Widget() end
    function f:IsTruncated() return false end
    for _, stub in ipairs({
        "SetOrientation", "SetHitRectInsets", "SetTextInsets", "SetNumeric",
        "SetFormattedText", "LockHighlight", "UnlockHighlight", "SetNormalTexture",
        "SetPushedTexture", "SetHighlightTexture", "SetDisabledTexture",
        "SetPushedTextOffset", "SetFontObject", "SetDrawLayer", "SetGradient",
        "SetBlendMode", "SetTexCoord", "SetRotation", "SetDrawEdge",
        "SetShown", "EnableMouseClick", "RegisterForClicks", "Disable", "Enable",
    }) do
        f[stub] = function(self, v)
            if stub == "SetShown" then self.shown = v == true
            elseif stub == "Disable" then self.enabled = false
            elseif stub == "Enable" then self.enabled = true end
        end
    end
    function f:GetChildren() return end
    function f:GetNumChildren() return #self.children end
    if name then frames[name] = f end
    frames[#frames + 1] = f
    if parent then parent.children[#parent.children + 1] = f end
    return f
end
CreateFrame = Widget
UIParent = Widget("Frame")
UIParent:SetSize(4000, 2560)

OffhandDB, OffhandCharDB = nil, nil
local addon = {}
for _, path in ipairs({
    "Core/Init", "Core/ClientRuntime", "Core/Config", "Core/TopologyDetection",
    "Core/Viewport", "Core/SetupPlacement", "Core/ManualCanvas",
    "Core/WorkspaceRegions", "Core/WorkspaceProfiles", "Core/WorkspaceRouting",
    "Core/WorkspaceBehavior", "Core/CanvasCompatibility", "Core/ZoneMap", "Core/MapScale", "Core/UserMedia",
    "Locales/enUS", "UI/Themes", "UI/Controls", "UI/SetupVisuals",
    "UI/OptionsActions", "UI/WorkspaceOptions", "UI/Options", "UI/Onboarding", "UI/WhatsNew",
}) do
    assert(loadfile(path .. ".lua"))("Offhand", addon)
end
addon:InitializeConfig()
local originalPrint = addon.Print
addon.Print = function(self, fmt, ...)
    local ok, formatted = pcall(string.format, tostring(fmt), ...)
    prints[#prints + 1] = ok and formatted or tostring(fmt)
end

-- 1. First-login chat message + /offhand help
cvars.gxWindow, cvars.gxMaximize = "1", "0"
addon.ApplyFullLayout = function() end
local ev = assert(frames.OffhandEventFrame)
ev.scripts.OnEvent(ev, "PLAYER_LOGIN")
assert(prints[1] and prints[1]:find("/offhand guide", 1, true) and prints[1]:find("/offhand help", 1, true),
    "first-run login chat must advertise /offhand guide and /offhand help; got: " .. tostring(prints[1]))
prints = {}
local openedOptions = false
local origOpen = addon.Options.Open
addon.Options.Open = function() openedOptions = true end
SlashCmdList.OFFHAND("help")
assert(not openedOptions and #prints >= 2 and prints[2]:find("/offhand guide", 1, true),
    "/offhand help must print command summary without opening Options")
prints = {}
SlashCmdList.OFFHAND("?")
assert(not openedOptions and #prints >= 2, "/offhand ? must also print command summary")
addon.Options.Open = origOpen

-- 2. Onboarding: Pause setup, Escape safety, chat hints, and already-spanned fast-path
local companionMetrics = {
    isSpanned = true, companionTopology = true, topologyStatus = "READY",
    physicalWidth = 4000, physicalHeight = 2560, screenWidth = 4000, screenHeight = 2560,
    gameLeft = 1440, gameRight = 4000, gameBottom = 0, gameTop = 1440, gameWidth = 2560, gameHeight = 1440,
    workspaceLeft = 0, workspaceRight = 1440, workspaceBottom = 0, workspaceTop = 2560, workspaceWidth = 1440, workspaceHeight = 2560,
    gamePixelLeft = 1440, gamePixelBottom = 0, gamePixelWidth = 2560, gamePixelHeight = 1440,
    workspacePixelLeft = 0, workspacePixelBottom = 0, workspacePixelWidth = 1440, workspacePixelHeight = 2560,
}
addon.Viewport.GetMetrics = function() return companionMetrics end
local backupState = "pending"
addon.Mainhand = {CaptureOriginalLayout=function() return backupState end}
addon.Onboarding:Open()
local notice = assert(frames.OffhandFirstLaunchFrame)
assert(notice.layoutNotice == "pending" and notice.nextButton:GetText() == addon.L.LAYOUT_NOTICE_RETRY)
assert(not notice.actionButton:IsShown())
backupState = "saved"
local exports=0
function addon.Mainhand:GetOriginalLayoutExport() return "code", "Modern" end
function addon:ShowHUDBackup() exports=exports+1 end
notice.nextButton.scripts.OnClick()
assert(notice.actionButton:IsShown() and notice.pageBody:GetText():find("Modern",1,true))
notice.actionButton.scripts.OnClick()
assert(exports==1)
assert(notice.layoutNotice == "saved" and not OffhandDB.onboarding.layoutNoticeAccepted and not notice.progressRail:IsShown())
notice.nextButton.scripts.OnClick()
assert(not notice.layoutNotice and OffhandDB.onboarding.layoutNoticeAccepted and notice.progressRail:IsShown())
addon.Mainhand = nil
local ob = assert(frames.OffhandFirstLaunchFrame)
assert(ob:IsShown() and ob.page == 1, "Onboarding opens at Welcome page")
for _, name in ipairs(UISpecialFrames) do
    assert(name ~= "OffhandFirstLaunchFrame", "Onboarding must stay out of UISpecialFrames")
end
assert(ob.pauseButton and ob.pauseButton:IsShown(), "Pause setup button must be visible while setup is incomplete")

-- Pressing ESCAPE hides cleanly out of combat and prints chat hint.
prints = {}
ob.scripts.OnKeyDown(ob, "ESCAPE")
assert(not ob:IsShown() and not ob.propagate and prints[#prints] == addon.L.ONBOARD_CLOSED_CHAT,
    "Escape must hide onboarding and print resume hint")

-- Reopen, verify Pause setup suppresses automatic reopen.
addon.Onboarding:Open()
assert(ob:IsShown())
prints = {}
ob.pauseButton.scripts.OnClick()
assert(not ob:IsShown() and addon.db.automaticSetupSuppressed == true
    and prints[#prints] == addon.L.ONBOARD_PAUSED_CHAT,
    "Pause setup must suppress auto-reopen and print pause hint")

-- Already-spanned Windowed Companion fast-path jumps from Page 1 directly to Page 4 Phase 3.
addon.Onboarding:Open()
assert(ob.page == 1)
ob.nextButton.scripts.OnClick()
assert(ob.page == 4 and ob.placementPhase == 3 and ob.nextButton:IsEnabled(),
    "already-spanned Companion must jump from Welcome directly to screen confirmation without a redundant reload")
ob:Hide()

-- 3. Options: Search bar Y alignment tracks multi-line topology banner, autoDetectBtn locks under Companion,
-- and panelCheck does not show Escape tooltip.
local tooltips = {}
addon.SetTooltip = function(_, widget, title, desc) tooltips[widget] = { title = title, desc = desc } end
OffhandDB.onboarding.reduceMotion = true
local cfg = addon.Options:CreateFloatingPanel()
addon.Options:RefreshPanel()
local motion = assert(cfg.reduceMotionCheck)
assert(motion:GetChecked() and motion.parent.parent == cfg.tab3 and motion.Text:GetText()==addon.L.TOUR_REDUCE)
assert(motion.parent.searchTerms:find(addon.L.TOUR_REDUCE,1,true))
assert(tooltips[motion].desc == addon.L.TOUR_REDUCE_HINT and tooltips[motion.labelButton].desc==addon.L.TOUR_REDUCE_HINT)
OffhandDB.onboarding.reduceMotion = false
addon.Options:RefreshPanel()
assert(not motion:GetChecked())
assert(cfg.autoDetectBtn and not cfg.autoDetectBtn:IsEnabled(),
    "1-Click Auto-Configure must be disabled while Companion exact topology is active")
assert(tooltips[cfg.autoDetectBtn].desc == addon.L.EXACT_TOPOLOGY_AUTOCONFIG_TIP)
local bannerHeight = math.max(24, cfg.banner:GetStringHeight())
local expectedActionTop = 94 + bannerHeight + 8
assert(cfg.autoWizardBtn.points.TOPRIGHT.y == -expectedActionTop)
assert(cfg.settingsSearchBox.points.TOPLEFT.y == -expectedActionTop,
    "settingsSearchBox must track dynamic actionTop when topology banner wraps")

local foundPanelTooltip = false
for w, tip in pairs(tooltips) do
    if tip.title == addon.L.PANELS_INDEPENDENT then
        assert(tip.desc == addon.L.PANELS_INDEPENDENT_DESC,
            "panelCheck must show PANELS_INDEPENDENT tooltip, not CHECK_ESC_PERSIST")
        foundPanelTooltip = true
    end
end
assert(foundPanelTooltip, "panelCheck tooltip assertion must run")

-- 4. UserMedia: checkbox remains clickable when package is missing and opens Background Studio popup
assert(cfg.userMediaEnableCheck and cfg.userMediaEnableCheck:IsEnabled(),
    "Use installed custom background must remain clickable so missing users are directed to Background Studio")
assert(cfg.userMediaStudioBtn and tooltips[cfg.userMediaStudioBtn]
    and tooltips[cfg.userMediaStudioBtn].title == addon.L.CARD_USER_MEDIA,
    "Get a custom background button must expose Background Studio tooltip")

local popupsShown = {}
local origShowPopup = addon.ShowPopup
addon.ShowPopup = function(self, key) popupsShown[#popupsShown + 1] = key end
local origGetStatus = addon.UserMedia.GetStatus
local origSetEnabled = addon.UserMedia.SetEnabled
addon.UserMedia.GetStatus = function() return "MISSING", "NOT_INSTALLED", nil end
addon.UserMedia.SetEnabled = function() return false end

prints, popupsShown = {}, {}
cfg.userMediaEnableCheck:SetChecked(true)
cfg.userMediaEnableCheck:Click()
assert(popupsShown[#popupsShown] == "OFFHAND_STUDIO_LINK",
    "Clicking Use installed custom background when missing must open OFFHAND_STUDIO_LINK")
assert(prints[#prints] == addon.L.USER_MEDIA_STATUS_MISSING,
    "Clicking Use installed custom background when missing must print USER_MEDIA_STATUS_MISSING")

addon.UserMedia.GetStatus = function() return "DISABLED", "DISABLED_ADDON", nil end
prints, popupsShown = {}, {}
cfg.userMediaEnableCheck:SetChecked(true)
cfg.userMediaEnableCheck:Click()
assert(#popupsShown == 0 and prints[#prints] == addon.L.USER_MEDIA_STATUS_DISABLED,
    "Disabled Offhand_UserMedia should print USER_MEDIA_STATUS_DISABLED without opening Studio popup")

addon.UserMedia.GetStatus = origGetStatus
addon.UserMedia.SetEnabled = origSetEnabled
addon.ShowPopup = origShowPopup

-- 5. Onboarding Step 4: block placement advancement while SettingsPanel is open and unblock on close
SettingsPanel = Widget("Frame", "SettingsPanel")
SettingsPanel.shown = true
addon.Onboarding:Open()
ob:SetPage(4)
assert(not ob.actionButton:IsEnabled()
    and ob.statusText:GetText() == addon.L.ONBOARD_WINDOWED_CLOSE_SETTINGS,
    "Onboarding Step 4 must disable placement button while SettingsPanel is open")
SettingsPanel:Hide()
if ob.scripts.OnUpdate then
    ob.scripts.OnUpdate(ob, 0.25)
end
assert(ob.actionButton:IsEnabled(),
    "Closing SettingsPanel must re-enable Onboarding Step 4 placement button")
SettingsPanel = nil
ob:Hide()

-- Fresh quick start uses the same method and placement state as the detailed guide.
IsWindowsClient = function() return true end
OffhandDB.onboarding = {}
OffhandCharDB = {}
addon.Viewport.GetMetrics = function() return {physicalWidth=2560,physicalHeight=1440,isSpanned=false} end
local captures = 0
addon.EditModeLibrary = {CaptureSetup=function() captures=captures+1 end}
ob:SetPage(1)
assert(ob.quickStart and ob.nextButton:GetText()==addon.L.ONBOARD_USE_COMPANION)
assert(ob.stepText:GetText()==string.format(addon.L.ONBOARD_PROGRESS,1,3))
assert(not ob.progressRail.cells[4]:IsShown())
assert(ob.modeIllustration:IsShown() and ob.secondaryActionButton:IsShown())
ob.secondaryActionButton.scripts.OnClick()
assert(ob.page==2 and ob.tertiaryActionButton:IsShown())
ob:SetPage(1)
addon.OpenCompanionDownloadDialog = function(_, onClose) addon.closeDownload=onClose; return {} end
ob.actionButton.scripts.OnClick()
assert(not ob:IsShown())
addon.closeDownload()
assert(ob:IsShown() and ob.page==1 and not addon:GetOnboardingSetupMethod())
cvars.gxMaximize="1"
ob.nextButton.scripts.OnClick()
assert(ob.page==3 and addon:GetOnboardingSetupMethod()=="COMPANION")
assert(ob.progressRail.cells[5]:IsShown() and ob.progressRail.cells[3].state=="current")
cvars.gxMaximize="0"
ob:SetPage(1)
addon._displayGeometryTransitionActive=true
ob.nextButton.scripts.OnClick()
assert(ob.page==3)
addon._displayGeometryTransitionActive=nil
ob:SetPage(1)
SettingsPanel={IsShown=function() return true end}
ob.nextButton.scripts.OnClick()
assert(ob.page==3)
SettingsPanel=nil
ob:SetPage(1)
local before=captures
ob.nextButton.scripts.OnClick()
assert(ob.page==4 and captures>before and addon:GetOnboardingResumeStep()==4)
assert(ob.stepText:GetText()==string.format(addon.L.ONBOARD_PROGRESS,2,3))
assert(ob.progressRail.cells[2].state=="current" and not ob.progressRail.cells[4]:IsShown())
assert(ob.actionButton:GetText()==addon.L.ONBOARD_RELOAD_UI)
addon:SetOnboardingSetupMethod("MANUAL")
ob:SetPage(1)
assert(not ob.quickStart)
addon:SetOnboardingSetupMethod("FANCYZONES")
ob:SetPage(1)
assert(not ob.quickStart)
addon:SetOnboardingSetupMethod("COMPANION")
ob:SetPage(1)
IsWindowsClient=function() return false end
ob.nextButton.scripts.OnClick()
assert(ob.page==1 and not ob.quickStart)
-- Animation owns just the moving example. Layout events must never loop it.
local art = addon.SetupVisuals:CreateIllustration(UIParent, 540)
local resume = addon:GetOnboardingResumeStep()
art:Update("POSITION", nil, nil, "RIGHT")
assert(art.boxes[1].scene:IsShown() and art.boxes[2].scene:IsShown())
assert(art.scripts.OnUpdate and art.moving:IsShown())
art:Fire("OnUpdate", .42)
local _,_,_,startX = art.moving:GetPoint(1)
art:Fire("OnUpdate", .16)
local _,_,_,nextX = art.moving:GetPoint(1)
assert(nextX > startX)
art:Fire("OnUpdate", .5)
art:Update("POSITION", nil, nil, "RIGHT")
assert(not art.scripts.OnUpdate and not art.moving:IsShown())
assert(not art.motion and art.replay:IsShown() and art.replay:GetText() == "")
assert(art.replay:GetWidth()==26 and art.replay:GetHeight()==26 and art.replay.points.TOPRIGHT)
local glyph = art.replay.children[1]
assert(glyph.texturePath == "Interface\\AddOns\\Offhand\\Media\\SetupReplay.blp" and glyph:GetWidth()==18)
assert(art.replay.children[2].cover==glyph and tooltips[art.replay].title==addon.L.TOUR_REPLAY)
assert(art:GetHeight()==130+art.caption:GetHeight() and art.legend.points.BOTTOM.y==10)
art.replay:Click()
assert(art.scripts.OnUpdate)
local apply = addon.ApplyFullLayout
addon.ApplyFullLayout = function() error("Changing motion must not apply a layout") end
motion:SetChecked(true)
motion:Click()
assert(not art.scripts.OnUpdate and not art.replay:IsShown() and OffhandDB.onboarding.reduceMotion)
art:Update("POSITION", nil, nil, "TOP")
art.replay:Fire("OnClick")
assert(not art.scripts.OnUpdate and art.boxes[2].scene:IsShown())
motion.labelButton:Click()
assert(art.replay:IsShown() and not art.scripts.OnUpdate and not motion:GetChecked())
addon.ApplyFullLayout = apply
art.replay:Click()
assert(art.scripts.OnUpdate)
addon._displayGeometryTransitionActive=true
art:Fire("OnUpdate", .01)
assert(not art.scripts.OnUpdate)
addon._displayGeometryTransitionActive=nil
art.replay:Fire("OnClick")
art:Fire("OnHide")
assert(not art.scripts.OnUpdate and addon:GetOnboardingResumeStep()==resume)
local geometry = {isSpanned=true, gameLeft=0,gameBottom=0,gameRight=1920,gameTop=1080,
    workspaceLeft=-1120,workspaceBottom=-200,workspaceRight=-40,workspaceTop=1720}
art:Update("PREVIEW",geometry)
assert(not art.plan.example and art.scripts.OnUpdate)
for i=1,3 do assert(art.boxes[i].scene:IsShown()) end
assert(not art.boxes[4].scene or not art.boxes[4].scene:IsShown())
art:Fire("OnUpdate", .45)
assert(art.moving.alpha>0 and art.moving.alpha<1)
geometry.workspaceLeft=-1130
art:Update("PREVIEW",geometry)
assert(not art.scripts.OnUpdate)
art:Update("HUD",geometry)
assert(art.bars[2].parent and art.moving:IsShown() and not art.moving.scene:IsShown())
art:Fire("OnUpdate", .92)
assert(not art.scripts.OnUpdate and art.bars[2]:IsShown())
art:Update("RELOAD")
assert(not art.motion and not art.replay:IsShown())
for _,kind in ipairs({"WINDOW","SCALE","SEAM","RELOAD"}) do
    art:Update(kind,geometry)
    assert(not art.replay:IsShown() and not art.scripts.OnUpdate)
end
local button=Widget("Button",nil,UIParent)
addon.UIControls.SetRecommendedButton(button,true)
button.setupCue:Fire("OnUpdate",.22)
assert(button.recommendationArrow.alpha<1)
addon.UIControls.SetRecommendedButton(button,true)
assert(button.setupCue.elapsed==.22)
button.setupCue:Fire("OnUpdate",.2)
assert(not button.setupCue:IsShown())
button.setupCue:Fire("OnHide")
assert(button.recommendationArrow.alpha==1 and not button.setupCue.scripts.OnUpdate)
OffhandDB.onboarding.reduceMotion=true
addon.UIControls.SetRecommendedButton(button,false)
addon.UIControls.SetRecommendedButton(button,true)
assert(not button.setupCue:IsShown())
OffhandDB.onboarding.reduceMotion=false
local card = Widget("Frame", nil, UIParent)
card:SetWidth(662)
card.title,card.sectionLabel = Widget("FontString",nil,card),addon.L.TOUR_TITLE
local redraws = 0
local open = addon.SetupVisuals:AttachTour(card, function() redraws=redraws+1 end)
local saved = addon:GetOnboardingResumeStep()
local method = addon:GetOnboardingSetupMethod()
local enabled = addon.db.enabled
local collapsed = card:GetHeight()
assert(not card.tour)
open:Fire("OnClick")
local tour = card.tour
assert(not tour.back.enabled and card:GetHeight()>collapsed and tour.illustration:IsShown())
local exampleHeight = tour.body:GetHeight()
assert(tour.stepText:GetText()==string.format(addon.L.STEP_PROGRESS,1,4))
assert(tour.body:GetText()==addon.L.START_WORKSPACE and tour.body.points.TOPLEFT.rel==tour.stepText)
assert(tour.body.points.TOPLEFT.relPoint=="BOTTOMLEFT" and tour.body.points.TOPLEFT.y<0)
assert(tour.stepText.stepRules[1]:IsShown() and tour.stepText.stepRules[2]:IsShown())
local heading = Widget("FontString",nil,card)
addon.SetupVisuals:SetStepHeading(card,heading,string.rep("long ",20),100)
assert(not heading.stepRules[1]:IsShown() and not heading.stepRules[2]:IsShown())
art:Update("HUD", geometry)
motion.labelButton:Click()
assert(not tour.illustration.replay:IsShown() and not art.replay:IsShown())
assert(not tour.illustration.scripts.OnUpdate and not art.scripts.OnUpdate)
motion.labelButton:Click()
assert(tour.illustration.replay:IsShown() and art.replay:IsShown())
tour.swap:Fire("OnClick")
tour.next:Fire("OnClick")
assert(tour.side=="DEMO_LEFT" and tour.step==2 and tour.illustration:IsShown())
assert(tour.illustration.plan.workspace.x < tour.illustration.plan.game.x)
assert(tour.body:GetHeight()==exampleHeight and exampleHeight>=tour.body:GetStringHeight() and exampleHeight>=42)
tour.back:Fire("OnClick")
assert(tour.step==1)
for i=2,4 do
    tour.next:Fire("OnClick")
    assert(tour.step==i and tour.illustration:IsShown() and tour.illustration.boxes[1]:IsShown())
    tour.illustration:Fire("OnUpdate", 1)
    tour.illustration.replay:Click()
    assert(tour.illustration.scripts.OnUpdate and tour.step==i)
    assert(tour.stepText:GetText()==string.format(addon.L.STEP_PROGRESS,i,4) and not tour.body:GetText():find(tour.stepText:GetText(),1,true))
end
tour.next:Fire("OnClick")
assert(not tour:IsShown() and open:IsShown() and card:GetHeight()==collapsed)
open:Fire("OnClick")
assert(tour.step==1 and tour.side=="DEMO_RIGHT" and tour.illustration.scripts.OnUpdate)
tour.close:Fire("OnClick")
assert(not tour:IsShown() and redraws==10)
assert(addon:GetOnboardingResumeStep()==saved and addon:GetOnboardingSetupMethod()==method and addon.db.enabled==enabled)
print("PASS: UX & onboarding audit regressions verified")
