-- Exercise the real entry dispatcher, Config and release dialog with mock UI.
StaticPopupDialogs, SlashCmdList = {}, {}
local frames, timers, cvars = {}, {}, {}
local combat, gamepad, cinematic = false, false, false
local metadata = {}
for line in io.lines("Offhand.toc") do
    local key, value = line:match("^## ([^:]+):%s*(.-)%s*$")
    if key then metadata[key] = value end
end

GetBuildInfo = function() return "1.60.1", "70888", "synthetic", 16001 end
GetAddOnMetadata = function(_, key) return metadata[key] end
InCombatLockdown = function() return combat end
RegisterCVar = function(key, default) if cvars[key] == nil then cvars[key] = default end end
GetCVar = function(key) return cvars[key] end
SetCVar = function(key, value) cvars[key] = tostring(value) end
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
GetScreenWidth = function() return 1920 end
strtrim = function(s) return s:match("^%s*(.-)%s*$") end
strsplit = function(_, s) return s:match("^(%S+)%s*(.*)$") end

local function Widget(_, name, parent)
    local f = { shown = true, enabled = true, scripts = {}, children = {}, scale = 1, offset = 0 }
    function f:RegisterEvent() end
    function f:SetScript(event, fn) self.scripts[event] = fn end
    function f:CreateFontString() return Widget() end
    function f:SetFontString(label) self.label = label end
    function f:GetFontString() return self.label end
    function f:SetNormalFontObject(font) self.normalFont = font end
    function f:SetHighlightFontObject(font) self.highlightFont = font end
    function f:SetDisabledFontObject(font) self.disabledFont = font end
    function f:SetWordWrap() end
    function f:SetSize(w, h) self.width, self.height = w, h end
    function f:SetWidth(w) self.width = w end
    function f:SetHeight(h) self.height = h end
    function f:GetWidth() return self.width end
    function f:GetHeight() return self.height end
    function f:SetScale(scale) self.scale = scale end
    function f:GetScale() return self.scale end
    function f:GetEffectiveScale() return self.scale end
    function f:ClearAllPoints() self.point = nil end
    function f:SetPoint(...) self.point = {...} end
    function f:SetText(text) self.text = text end
    function f:GetText() return self.text end
    function f:SetEnabled(enabled) self.enabled = enabled end
    function f:IsEnabled() return self.enabled end
    function f:Click() if self.shown and self.enabled then self.scripts.OnClick(self) end end
    function f:SetScrollChild(child) self.scrollChild = child end
    function f:GetScrollChild() return self.scrollChild end
    function f:SetVerticalScroll(offset) self.offset = offset end
    function f:GetVerticalScroll() return self.offset end
    function f:EnableMouseWheel() end
    function f:EnableKeyboard(value) self.keyboard = value end
    function f:EnableGamePadButton(value) self.gamepad = value end
    function f:SetPropagateKeyboardInput(value) self.propagate = value end
    function f:SetTextColor() end
    function f:SetFrameStrata() end
    function f:SetClampedToScreen() end
    function f:EnableMouse() end
    function f:SetJustifyH() end
    function f:SetJustifyV() end
    function f:SetAutoFocus() end
    function f:IsShown() return self.shown end
    function f:Show() self.shown = true end
    function f:Hide()
        if not self.shown then return end
        self.shown = false
        if self.scripts.OnHide then self.scripts.OnHide(self) end
    end
    function f:ClearFocus() self.focus = false end
    function f:SetFocus() self.focus = true end
    function f:HasFocus() return self.focus end
    function f:HighlightText() self.highlight = true end
    if name then frames[name] = f end
    if parent then parent.children[#parent.children + 1] = f end
    return f
end
CreateFrame = Widget
UIParent = Widget()
UIParent:SetSize(1920, 1080)

local metrics = { isSpanned = true, gameLeft = 1200, gameRight = 1920,
    gameBottom = 0, gameTop = 900, gameWidth = 720, gameHeight = 900 }
local function Load(account)
    frames, timers = {}, {}
    OffhandDB, OffhandCharDB = account, {}
    local addon = {}
    for _, path in ipairs({"Core/Init", "Core/ClientRuntime", "Core/Config", "Core/Viewport",
        "Locales/enUS", "UI/Controls", "UI/WhatsNew", "UI/ScaleRecovery"}) do
        assert(loadfile(path .. ".lua"))("Offhand", addon)
    end
    addon:InitializeConfig()
    addon.guideOpened = 0
    addon.Onboarding = { Open = function() addon.guideOpened = addon.guideOpened + 1 end,
        IsOpen = function() return addon.guideOpened > 0 end }
    addon.ApplyFullLayout = function() end
    addon.IsBlizzardInputReserved = function() return cinematic end
    addon.IsGamepadUIEnabled = function() return gamepad end
    addon.Viewport.GetMetrics = function() return metrics end
    return addon
end

local function Event(name)
    local eventFrame = assert(frames.OffhandEventFrame)
    eventFrame.scripts.OnEvent(eventFrame, name)
end

local function Flush()
    local count = 0
    while #timers > 0 do
        count = count + 1
        assert(count < 20, "unexpected entry loop")
        table.remove(timers, 1)()
    end
end

local function Login()
    Event("PLAYER_LOGIN")
    Event("PLAYER_ENTERING_WORLD")
    Flush()
end

-- Brand-new installs must land straight in Onboarding without an unsolicited What's New dialog,
-- while still allowing manual /offhand whatsnew at any time.
do
    cvars = {}
    local fresh = Load()
    Login()
    assert(OffhandDB.lastSeenRelease == fresh.fullVersion,
        "fresh installs must seed lastSeenRelease to the installed version")
    assert(fresh.guideOpened == 1 and not frames.OffhandWhatsNewFrame,
        "brand-new installs must open first-run onboarding without blocking on release notes")
    SlashCmdList.OFFHAND("whatsnew")
    local manualNotice = assert(frames.OffhandWhatsNewFrame)
    assert(manualNotice:IsShown(), "manual /offhand whatsnew must still open on fresh installs")
    fresh.WhatsNew:Dismiss()
end

local normalMetrics = metrics
-- Beta 56 shows client-specific pages and only recommends an update for an older Windows span.
for _, client in ipairs({"Forever", "Retail", "Other"}) do
  for _, writer in ipairs({"current", "older", "absent", "linux"}) do
    if writer ~= "absent" then
        OffhandCompanionTopology = {
            companionPlatform = writer == "linux" and "Linux" or "Windows",
            companionVersion = writer == "current" and "2.1.9-beta.11" or "2.1.9-beta.9",
        }
    end
    local account = {lastSeenRelease="2.1.5-beta.55", onboarding={welcomeDismissed=true, setupComplete=true}}
    local current = Load(account)
    assert(current.fullVersion=="2.1.5-beta.56")
    current.isForever, current.isRetail = client == "Forever", client == "Retail"
    Login()
    local notice = assert(frames.OffhandWhatsNewFrame)
    local expected = client == "Forever" and "MAP,HELP,FOREVER,COMPANION"
        or client == "Retail" and "SETUP,HELP,RETAIL,COMPANION" or "SETUP,HELP,COMPANION"
    if writer == "older" then expected = "SPAN_VERSION," .. expected end
    assert(notice:IsShown() and table.concat(notice.pages, ",") == expected, client .. " " .. writer)
    assert((not not notice.updateButton.uiPrimary) == (writer == "older"))
    if writer == "older" then
        assert(notice.body.text == current.L.WHATS_NEW_SPAN_VERSION:format(
            "2.1.9-beta.9", current.companionFullVersion, current.L.WHATS_NEW_UPDATES))
    end
    notice.notesButton:Click()
    assert(notice.link.text=="https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v2.1.5-beta.56")
    for page = 1, #notice.pages do
        assert(notice.page == page and notice.body.text ~= current.L.WHATS_NEW_FALLBACK)
        notice.next:Click()
    end
    assert(not notice:IsShown() and account.lastSeenRelease==current.fullVersion)
    local again = Load(account)
    again.isForever, again.isRetail = current.isForever, current.isRetail
    Login()
    assert(not frames.OffhandWhatsNewFrame)
    SlashCmdList.OFFHAND("whatsnew")
    notice = assert(frames.OffhandWhatsNewFrame)
    assert(notice:IsShown() and notice.page == 1 and table.concat(notice.pages, ",") == expected)
    again.WhatsNew:Dismiss()
    OffhandCompanionTopology = nil
  end
end

-- A display change can run CharacterSetup before the delayed login notice,
-- or while it is visible. Neither order should stack two automatic prompts.
for _, early in ipairs({true, false}) do
    local a = Load({lastSeenRelease="2.1.5-beta.55",
        onboarding={welcomeDismissed=true, setupComplete=true}})
    a.db.enabled = true
    OffhandCharDB.hudSetupReminder = true
    a.HasBlizzardEditMode = function() return true end
    a.Mainhand = {
        GetGeometrySignature = function() return "dual" end,
        GetCharacterSetupLayoutStatus = function() return {available=false} end,
    }
    local popup
    a.ShowPopup = function(_, key) popup = key; return true end
    a.HidePopup = function(_, key) if popup == key then popup = nil end end
    assert(loadfile("Core/CharacterSetup.lua"))("Offhand", a)
    if early then
        assert(a.CharacterSetup:Refresh() and popup == "OFFHAND_CHARACTER_SETUP")
    end
    Login()
    assert(a.WhatsNew:IsShown() and not popup, "release notice must have the screen to itself")
    assert(a.CharacterSetup:Refresh() and not popup, "resize must wait for release notice dismissal")
    assert(a:RefreshMainhandLayoutAttention() and not popup, "fallback reminder must wait too")
    a.WhatsNew:Dismiss()
    Flush()
    assert(not a.WhatsNew:IsShown() and popup == "OFFHAND_CHARACTER_SETUP"
        and OffhandCharDB.hudSetupReminder, "dismissal must resume the pending HUD choice")
end

-- Keep the five-page Beta 55 guide and scale recovery fixtures on their release.
metadata["X-Offhand-Release"] = "beta.55"
metadata["X-Offhand-Addon-Release"] = "beta.55"
do
    local account = {lastSeenRelease="2.1.5-beta.54", onboarding={welcomeDismissed=true, setupComplete=true}}
    local current = Load(account)
    assert(current.fullVersion=="2.1.5-beta.55")
    Login()
    local notice = assert(frames.OffhandWhatsNewFrame)
    assert(notice:IsShown() and table.concat(notice.pages,",")=="HUD,SCALE,ADDONS,WINDOWS,PLACEMENT")
    assert(notice.body.text==current.L.WHATS_NEW_54_HUD_BODY)
    notice.next:Click()
    assert(notice.body.text==current.L.WHATS_NEW_55_RECOVERY_BODY)
    notice.notesButton:Click()
    assert(notice.link.text:find("v2.1.5-beta.55",1,true))
    current.WhatsNew:Dismiss()
    assert(account.lastSeenRelease==current.fullVersion)
    assert(not frames.OffhandScaleRecoveryFrame)
end

-- Beta 54 stored automatic for both inherited and intentional 70% settings.
-- Every test uses a real Config/Viewport/Controls/WhatsNew with a fake UI.
local function Automatic()
    return {enabled=true, hudScale=.7, hudScaleExplicit=false, savedWorkspacePositions={Test={x=123}}}
end
local function ReviewAccount(seen)
    return {lastSeenRelease=seen or "2.1.5-beta.55", onboarding={welcomeDismissed=true,setupComplete=true},
        profiles={Default=Automatic(), Alt=Automatic(), Fixed={enabled=true,hudScale=.7,hudScaleExplicit=true}}}
end
local function LoadReview(account)
    cvars = {}
    UIParent:SetScale(.64)
    local a = Load(account)
    a.MainhandCompatibility = {IsControllerMode=function() return gamepad end}
    a.ApplyFullLayout = function()
        assert(not combat, "must not rescale during combat")
        a.lastScale = a.Viewport:GetHUDScale()
        a.ScaleRecovery:Refresh()
    end
    Login()
    return a, frames.OffhandScaleRecoveryFrame
end
do
    local account=ReviewAccount("2.1.5-beta.54")
    local a, f=LoadReview(account)
    assert(f and f:IsShown() and not frames.OffhandWhatsNewFrame)
    assert(f.body.text:find("64%%") and f.body.text:find("Default"))
    f.preview:Click()
    assert(a.lastScale==.7 and f.remaining and a.db.hudScaleExplicit==false and a.db.reviewBeta54Scale)
    a.ForeverPersistence:SaveProfileSnapshot(true)
    f.scripts.OnUpdate(f, 16)
    assert(a.lastScale==.64 and not f.remaining and f:IsShown())
    f.preview:Click()
    f.preview:Click()
    assert(a.lastScale==.64 and not f.remaining)
    f.preview:Click()
    f.fixed:Click()
    Flush()
    assert(not f:IsShown() and a.lastScale==.7 and a.db.hudScaleExplicit and not a.db.reviewBeta54Scale)
    assert(a.db.savedWorkspacePositions.Test.x==123 and account.profiles.Alt.reviewBeta54Scale)
    local notice=assert(frames.OffhandWhatsNewFrame)
    assert(notice:IsShown() and notice.page==1 and notice.pages[1]=="HUD")
    a.WhatsNew:Dismiss()
    Flush()
    a,f=LoadReview(account)
    assert(not f and not a.WhatsNew:IsShown() and a.Viewport:GetHUDScale()==.7)
    a:SetProfile("Alt")
    Flush()
    f=assert(frames.OffhandScaleRecoveryFrame)
    assert(f:IsShown() and f.body.text:find("Alt"))
    f.preview:Click()
    f.auto:Click()
    Flush()
    assert(a.lastScale==.64 and not a.db.hudScaleExplicit and not a.db.reviewBeta54Scale)
    a:SetProfile("Default")
    a:SetProfile("Alt")
    Flush()
    assert(not f:IsShown() and account.profiles.Default.hudScaleExplicit)
    a,f=LoadReview(account)
    assert(not f and account.profiles.Alt.reviewBeta54Scale==false)
end
do
    local account=ReviewAccount()
    local a,f=LoadReview(account)
    f.preview:Click()
    f.scripts.OnKeyDown(f,"ESCAPE")
    Flush()
    assert(not f:IsShown() and a.db.reviewBeta54Scale and a.lastScale==.64)
    a.ScaleRecovery:Refresh()
    Flush()
    assert(not f:IsShown(), "Later lasts until next login/reload")
    a,f=LoadReview(account)
    assert(f:IsShown())
    -- A linked-layout offer can interrupt an active trial. It must
    -- get the screen to itself and leave the profile choice undecided.
    f.preview:Click()
    local linked = Widget()
    a.WhatsNew:DisplayOfferChanged(linked, true)
    Flush()
    assert(not f:IsShown() and a.lastScale==.64 and not a.Viewport.previewHUDProfile)
    assert(a.db.reviewBeta54Scale and not a.db.hudScaleExplicit)
    linked:Hide()
    a.WhatsNew:DisplayOfferChanged(linked, false)
    Flush()
    assert(f:IsShown() and not f.remaining)
    f.preview:Click()
    combat=true
    f.scripts.OnEvent(f,"PLAYER_REGEN_DISABLED")
    Flush()
    assert(not f:IsShown() and not a.Viewport.previewHUDProfile and a.db.reviewBeta54Scale)
    combat=false
    Event("PLAYER_REGEN_ENABLED")
    Flush()
    assert(f:IsShown() and a.lastScale==.64 and not f.remaining)
    f.preview:Click()
    a:SetProfile("Fixed")
    Flush()
    assert(not f:IsShown() and not a.Viewport.previewHUDProfile and a.db.hudScaleExplicit)
    assert(account.profiles.Default.reviewBeta54Scale)
    a:SetProfile("Default")
    Flush()
    assert(f:IsShown())
    f.preview:Click()
    assert(a:CopyProfile("Fixed"))
    Flush()
    assert(not f:IsShown() and a.lastScale==.7 and not a.db.reviewBeta54Scale)
    a:ResetConfig()
    assert(not a.db.reviewBeta54Scale and not a.db.hudScaleExplicit)
end
do
    local account=ReviewAccount()
    metrics={isSpanned=false}
    local a,f=LoadReview(account)
    assert(not f and a.db.reviewBeta54Scale)
    metrics=normalMetrics
    gamepad=true
    a.ScaleRecovery:Refresh()
    Flush()
    assert(not frames.OffhandScaleRecoveryFrame)
    gamepad=false
    a.ScaleRecovery:Refresh()
    Flush()
    f=assert(frames.OffhandScaleRecoveryFrame)
    assert(f:IsShown())
    f.preview:Click()
    metrics={isSpanned=false}
    f.scripts.OnEvent(f,"DISPLAY_SIZE_CHANGED")
    Flush()
    assert(not f:IsShown() and not a.Viewport.previewHUDProfile and a.db.reviewBeta54Scale)
    metrics=normalMetrics
    a.ScaleRecovery:Refresh()
    Flush()
    assert(f:IsShown())
    f.preview:Click()
    a.UIControls.SetHUDScale(.85)
    a:ApplyFullLayout()
    Flush()
    assert(not f:IsShown() and not a.Viewport.previewHUDProfile and a.lastScale==.85)
    UIParent:SetScale(1)
    cvars={}
end
-- Archived guide remains readable in version-pinned tests.
metadata["X-Offhand-Release"] = "beta.54"
metadata["X-Offhand-Addon-Release"] = "beta.54"
do
    local account = {lastSeenRelease="2.1.5-beta.53", onboarding={welcomeDismissed=true, setupComplete=true}}
    local current = Load(account)
    assert(current.fullVersion=="2.1.5-beta.54")
    current.isForever = true
    Login()
    local notice = assert(frames.OffhandWhatsNewFrame)
    assert(notice:IsShown() and table.concat(notice.pages,",")=="HUD,SCALE,ADDONS,WINDOWS")
    assert(notice.body.text==current.L.WHATS_NEW_54_HUD_BODY)
    notice.next:Click()
    assert(notice.body.text==current.L.WHATS_NEW_54_SCALE_BODY)
    notice.previous:Click()
    assert(notice.page==1 and not notice.previous:IsEnabled())
    for i = 2, 4 do notice.next:Click() end
    assert(notice.body.text==current.L.WHATS_NEW_54_WINDOWS_BODY)
    assert(notice.next.text==current.L.WHATS_NEW_DONE)
    notice.next:Click()
    assert(not notice:IsShown() and account.lastSeenRelease==current.fullVersion)
    current = Load(account)
    Login()
    assert(not current.WhatsNew:IsShown() and not current.WhatsNew:HasUnseenRelease())
    current.isForever, current.isRetail = false, true
    SlashCmdList.OFFHAND("whatsnew")
    notice = assert(frames.OffhandWhatsNewFrame)
    assert(notice.page==1 and table.concat(notice.pages,",")=="SUMMARY")
    assert(notice.body.text==current.L.WHATS_NEW_54_SUMMARY_BODY)
    notice.notesButton:Click()
    assert(notice.link.text=="https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v2.1.5-beta.54")
    current.WhatsNew:Dismiss()
    current.isForever, current.isRetail = true, false
    gamepad = true
    OffhandCompanionTopology = {companionVersion="2.1.9-beta.7"}
    SlashCmdList.OFFHAND("whatsnew")
    assert(table.concat(notice.pages,",")=="SPAN_VERSION,HUD,SCALE,ADDONS,WINDOWS")
    assert(notice.page==1 and notice.updateButton.uiPrimary)
    local function pad(key) notice.scripts.OnGamePadButtonDown(notice,key) end
    pad("PADRSHOULDER")
    assert(notice.page==2 and not notice.updateButton.uiPrimary)
    pad("PADRSHOULDER")
    pad("PADLSHOULDER")
    assert(notice.page==2)
    pad("PAD2")
    assert(not notice:IsShown())
    OffhandCompanionTopology = {companionVersion=current.companionFullVersion}
    SlashCmdList.OFFHAND("whatsnew")
    assert(notice.page==1 and #notice.pages==4 and notice.pages[1]=="HUD")
    current.WhatsNew:Dismiss()
    gamepad, OffhandCompanionTopology = false, nil
end
metadata["X-Offhand-Release"] = "beta.53"
metadata["X-Offhand-Addon-Release"] = "beta.53"
do
    local current = Load({lastSeenRelease="2.1.5-beta.52", onboarding={welcomeDismissed=true, setupComplete=true}})
    assert(current.fullVersion=="2.1.5-beta.53")
    current.isForever = true
    Login()
    local notice = assert(frames.OffhandWhatsNewFrame)
    assert(notice:IsShown() and table.concat(notice.pages,",")=="REGIONS,DPP")
    notice.next:Click()
    assert(notice.body.text:find("/oh dpp",1,true))
    notice.next:Click()
    assert(not notice:IsShown() and not current.WhatsNew:HasUnseenRelease())
end
metadata["X-Offhand-Release"] = "beta.52"
metadata["X-Offhand-Addon-Release"] = "beta.52"
do
    local current = Load({lastSeenRelease="2.1.5-beta.51", onboarding={welcomeDismissed=true, setupComplete=true}})
    assert(current.fullVersion=="2.1.5-beta.52")
    current.isForever = true
    Login()
    local notice = assert(frames.OffhandWhatsNewFrame)
    assert(notice:IsShown() and table.concat(notice.pages,",")=="FOREVER,PAIR,SWITCH,DPP,FIXES,COMPANION")
    assert(notice.body.text:find(current.L.BTN_APPLY_SHORT,1,true))
    for _, term in ipairs({current.L.MAINHAND_LAYOUT_CREATE, current.L.LAYOUT_LIBRARY_TITLE, current.L.HUD_PROFILE_TITLE, "log out", "13"}) do
        notice.next:Click()
        assert(notice.body.text:find(term,1,true), term)
    end
    notice.previous:Click()
    assert(notice.heading.text==current.L.WHATS_NEW_52_FIXES_TITLE)
    notice.next:Click()
    notice.next:Click()
    assert(not notice:IsShown() and not current.WhatsNew:HasUnseenRelease())
    current.isForever, current.isRetail = false, true
    SlashCmdList.OFFHAND("whatsnew")
    assert(notice.page==1 and table.concat(notice.pages,",")=="RETAIL,PAIR,SWITCH,COMPANION")
    current.WhatsNew:Dismiss()
    current.isRetail = false
    current.WhatsNew:Open(metrics)
    assert(#notice.pages==1 and notice.pages[1]=="COMPANION")
    notice.notesButton:Click()
    assert(notice.link.text=="https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v2.1.5-beta.52")
    current.WhatsNew:Dismiss()
end

-- The handoff is read at login even when there is no release dialog. Updating
-- the addon may replace it with the empty packaged file before the next login.
do
    local old, paired = "2.1.9-beta.9", "2.1.9-beta.11"
    local account = {lastSeenRelease="2.1.5-beta.52", onboarding={welcomeDismissed=true, setupComplete=true}}
    OffhandCompanionTopology = {companionVersion=old}
    local current = Load(account)
    Login()
    assert(not frames.OffhandWhatsNewFrame and account.lastWindowsSpanVersion==old)
    account.lastSeenRelease = "2.1.5-beta.51"
    OffhandCompanionTopology = nil
    current = Load(account)
    current.isForever = true
    Login()
    local notice = assert(frames.OffhandWhatsNewFrame)
    local hint = current.L.WHATS_NEW_SPAN_VERSION:format(old,paired,current.L.WHATS_NEW_UPDATES)
    assert(table.concat(notice.pages,",")=="SPAN_VERSION,FOREVER,PAIR,SWITCH,DPP,FIXES,COMPANION")
    assert(notice.heading.text==current.L.WHATS_NEW_SPAN_VERSION_TITLE and notice.body.text==hint)
    assert(notice.updateButton.uiPrimary and notice.progress.text==current.L.WHATS_NEW_PAGE_COUNT:format(1,7))
    notice.updateButton:Click()
    notice.chooser.back:Click()
    assert(notice.page==1 and notice.body.text==hint)
    notice.next:Click()
    assert(notice.body.text==current.L.WHATS_NEW_52_FOREVER_BODY and not notice.updateButton.uiPrimary)
    notice.previous:Click()
    assert(notice.updateButton.uiPrimary and notice.body.text==hint)
    for page=2,#notice.pages do
        notice.next:Click()
        assert(notice.progress.text==current.L.WHATS_NEW_PAGE_COUNT:format(page,7))
        assert(not notice.body.text:find(old,1,true))
        assert(not notice.body.text:find(current.L.WHATS_NEW_COMPANION_CHECK,1,true))
    end
    current.WhatsNew:Dismiss()
    assert(not current.WhatsNew:HasUnseenRelease())
    SlashCmdList.OFFHAND("whatsnew")
    assert(notice.page==1 and #notice.pages==7 and notice.body.text==hint)
    current.WhatsNew:Dismiss()
    current.isForever, current.isRetail = false, true
    SlashCmdList.OFFHAND("whatsnew")
    assert(table.concat(notice.pages,",")=="SPAN_VERSION,RETAIL,PAIR,SWITCH,COMPANION")
    notice.next:Click()
    assert(notice.body.text==current.L.WHATS_NEW_52_RETAIL_BODY)
    current.WhatsNew:Dismiss()
    OffhandCompanionTopology = {companionVersion=paired}
    SlashCmdList.OFFHAND("whatsnew")
    assert(#notice.pages==4 and notice.body.text==current.L.WHATS_NEW_52_RETAIL_BODY)
    assert(not notice.updateButton.uiPrimary)
    current.WhatsNew:Dismiss()

    for _, case in ipairs({
        {paired,false}, {"2.1.9-beta.10",true}, {"2.1.9-beta.12",false}, {"2.1.9",false}, {"2.2.0",false},
        {"2.1.8",true}, {"v2.1.9-beta.6",true}, {"2.1.9-beta.4",false,"Linux"},
        {"macOS helper 0.1.0",false}, {"2.1.8.1",false}, {"bad",false}, {42,false}, {nil,false},
    }) do
        account.lastWindowsSpanVersion = old
        OffhandCompanionTopology = {companionVersion=case[1], companionPlatform=case[3]}
        current = Load(account)
        current.isForever, current.isRetail = false, false
        Login()
        assert(not frames.OffhandWhatsNewFrame, "changing the writer must not open another popup")
        SlashCmdList.OFFHAND("whatsnew")
        notice = assert(frames.OffhandWhatsNewFrame)
        assert(#notice.pages==(case[2] and 2 or 1) and (not not notice.updateButton.uiPrimary)==case[2], tostring(case[1]))
        assert((notice.body.text:find(paired,1,true)~=nil)==case[2])
        if case[2] then notice.next:Click() end
        assert(notice.body.text==current.L.WHATS_NEW_52_COMPANION_BODY and notice.next.text==current.L.WHATS_NEW_DONE)
        assert(not notice.body.text:find(current.L.WHATS_NEW_COMPANION_CHECK,1,true))
        current.WhatsNew:Dismiss()
        assert(account.lastWindowsSpanVersion~=old, "new evidence must supersede the saved version")
    end
    OffhandCompanionTopology = nil
    assert(account.lastWindowsSpanVersion==nil)
end

-- Keep the Beta 51 Forever guide available for earlier builds.
do
    metadata["X-Offhand-Release"] = "beta.51"
    metadata["X-Offhand-Addon-Release"] = "beta.51"
    local current = Load({lastSeenRelease="2.1.5-beta.50", onboarding={welcomeDismissed=true, setupComplete=true}})
    assert(current.fullVersion=="2.1.5-beta.51")
    current.isForever = true
    Login()
    local notice = assert(frames.OffhandWhatsNewFrame)
    assert(notice:IsShown() and notice.heading.text==current.L.WHATS_NEW_51_LAYOUTS_TITLE)
    assert(notice.body.text:find("Import Blizzard layouts",1,true) and notice.body.text:find("one free character slot",1,true))
    assert(table.concat(notice.pages,",")=="LAYOUTS,DISPLAYS,HUD,PROFILES,ADDONS,FOREVER,BAGS")
    notice.next:Click()
    assert(notice.heading.text==current.L.WHATS_NEW_51_DISPLAYS_TITLE)
    assert(notice.body.text:find("panel preset",1,true) and notice.body.text:find("Span WoW Now",1,true))
    notice.previous:Click()
    assert(notice.page==1 and notice.heading.text==current.L.WHATS_NEW_51_LAYOUTS_TITLE)
    notice.next:Click()
    for _, term in ipairs({"ElvUI", "Kintrok", "/offhand diag addons", "OpenMap", "/offhand diag merchant capture"}) do
        notice.next:Click()
        assert(notice.body.text:find(term,1,true), term)
    end
    notice.previous:Click()
    assert(notice.page==6 and notice.heading.text==current.L.WHATS_NEW_51_FOREVER_TITLE)
    notice.next:Click()
    notice.next:Click()
    assert(not notice:IsShown() and OffhandDB.lastSeenRelease==current.fullVersion)
    current.isForever = false
    current.WhatsNew:Open(metrics)
    assert(#notice.pages==1 and notice.pages[1]=="ADDONS")
    assert(notice.heading.text==current.L.WHATS_NEW_51_ADDONS_TITLE)
    notice.next:Click()
    assert(not notice:IsShown())
    current.isForever = true
    SlashCmdList.OFFHAND("whatsnew")
    assert(notice:IsShown() and notice.page==1 and #notice.pages==7)
    current.WhatsNew:Dismiss()
end

-- Preserve the Beta 50 guide and its paired Companion handoff.
do
    metadata["X-Offhand-Release"] = "beta.50"
    metadata["X-Offhand-Addon-Release"] = "beta.50"
    local current = Load({lastSeenRelease = "2.1.5-beta.49", onboarding = {welcomeDismissed = true, setupComplete = true}})
    assert(current.fullVersion == "2.1.5-beta.50")
    Login()
    local notice = assert(frames.OffhandWhatsNewFrame)
    assert(notice:IsShown() and notice.heading.text == current.L.WHATS_NEW_50_SETUP_TITLE)
    local topics = {"SETUP", "ADDONS", "GAMEPAD", "HUD", "COMPANION"}
    local samples = {"Display setup", "Kintrok", "Baganator", "Warmane", "Align Gamepad Aim"}
    assert(#notice.pages == #topics)
    for i, topic in ipairs(topics) do
        local prefix = "WHATS_NEW_50_" .. topic
        assert(notice.heading.text == current.L[prefix .. "_TITLE"])
        assert(notice.body.text:find(current.L[prefix .. "_BODY"], 1, true))
        assert(notice.body.text:find(samples[i], 1, true))
        assert(OffhandDB.lastSeenRelease == "2.1.5-beta.49")
        if i < #topics then notice.next:Click() end
    end
    assert(notice.next.text == current.L.WHATS_NEW_DONE)
    notice.previous:Click()
    assert(notice.heading.text == current.L.WHATS_NEW_50_HUD_TITLE)
    notice.next:Click()
    notice.next:Click()
    assert(not notice:IsShown() and OffhandDB.lastSeenRelease == current.fullVersion)
    SlashCmdList.OFFHAND("whatsnew")
    assert(notice:IsShown() and notice.page == 1)
    notice.notesButton:Click()
    assert(notice.link.text == "https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v" .. current.fullVersion)
    current.WhatsNew:Dismiss()
end

-- Preserve the Beta 49 release coverage for upgrades from Beta 48.
do
    metadata["X-Offhand-Release"] = "beta.49"
    metadata["X-Offhand-Addon-Release"] = "beta.49"
    local current = Load({lastSeenRelease = "2.1.5-beta.48", onboarding = {welcomeDismissed = true, setupComplete = true}})
    assert(current.fullVersion == "2.1.5-beta.49")
    Login()
    local notice = assert(frames.OffhandWhatsNewFrame)
    assert(notice:IsShown() and notice.title.text:find(current.fullVersion, 1, true))
    assert(notice.heading.text == current.L.WHATS_NEW_49_FOREVER_TITLE)
    assert(notice.body.text == current.L.WHATS_NEW_49_FOREVER_BODY
        and notice.body.text:find("Forever Dungeon Routes", 1, true)
        and notice.body.text:find("DaylightUI 2.8.1", 1, true)
        and notice.body.text:find("OpenMap", 1, true)
        and notice.body.text:find("Kintrok", 1, true) and not notice.body.text:find("David", 1, true))
    assert(#notice.pages == 3, "Beta 49 release guide must cover Forever addons, HUD/alerts, and Gamepad/fallback changes")
    notice.notesButton:Click()
    assert(notice.link.text == "https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v" .. current.fullVersion)
    notice.next:Click()
    assert(notice.heading.text == current.L.WHATS_NEW_49_HUD_TITLE)
    assert(notice.body.text == current.L.WHATS_NEW_49_HUD_BODY
        and notice.body.text:find("blank target frames", 1, true)
        and notice.body.text:find("Repair HUD", 1, true))
    notice.next:Click()
    assert(notice.heading.text == current.L.WHATS_NEW_49_GAMEPAD_TITLE)
    notice.next:Click()
    assert(not notice:IsShown() and OffhandDB.lastSeenRelease == current.fullVersion)
end

-- Keep the Beta 48 release notice coverage for an account upgrading from Beta 47.
do
    metadata["X-Offhand-Release"] = "beta.48"
    metadata["X-Offhand-Addon-Release"] = "beta.48"
    local current = Load({lastSeenRelease = "2.1.5-beta.47", onboarding = {welcomeDismissed = true, setupComplete = true}})
    assert(current.fullVersion == "2.1.5-beta.48")
    Login()
    local notice = assert(frames.OffhandWhatsNewFrame)
    assert(notice:IsShown() and notice.title.text:find(current.fullVersion, 1, true))
    assert(notice.heading.text == current.L.WHATS_NEW_48_FOREVER_TITLE)
    assert(notice.body.text == current.L.WHATS_NEW_48_FOREVER_BODY
        and notice.body.text:find("OpenMap", 1, true) and notice.body.text:find("DaylightUI", 1, true)
        and notice.body.text:find("Kintrok", 1, true) and not notice.body.text:find("David", 1, true))
    assert(#notice.pages == 3, "Beta 48 release guide must cover Forever, Manual/HUD, and Settings changes")
    notice.notesButton:Click()
    assert(notice.link.text == "https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v" .. current.fullVersion)
    notice.next:Click()
    assert(notice.heading.text == current.L.WHATS_NEW_48_MANUAL_TITLE)
    notice.next:Click()
    assert(notice.heading.text == current.L.WHATS_NEW_48_SETTINGS_TITLE)
    notice.next:Click()
    assert(not notice:IsShown() and OffhandDB.lastSeenRelease == current.fullVersion)
end

-- Keep the multi-page Beta 47 controller, scrolling and client-specific coverage.
cvars = {}
metadata["X-Offhand-Release"] = "beta.47"
metadata["X-Offhand-Addon-Release"] = "beta.47"
local addon = Load({profiles = {Default = {enabled = true}}, onboarding = {welcomeDismissed = true, setupComplete = true}})
local firstRelease = addon.fullVersion
assert(not frames.OffhandWhatsNewFrame, "login dialog must be created lazily")
OffhandCompanionTopology = { companionVersion = "2.1.7-beta.9" }
Login()
local dialog = assert(frames.OffhandWhatsNewFrame)
assert(dialog:IsShown() and addon.guideOpened == 0 and OffhandDB.lastSeenRelease == nil)
assert(dialog.title.text:find(firstRelease, 1, true) and dialog.point[4] == 1560)
assert(not dialog.body.text:find(addon.L.WHATS_NEW_FALLBACK, 1, true),
    "publish concise in-game highlights for the version in the TOC")
assert(dialog.updateButton.uiPrimary, "an earlier Companion beta should highlight the updates button")
assert(dialog.updateButton:GetWidth() == dialog.notesButton:GetWidth()
    and dialog.updateButton:GetHeight() == dialog.notesButton:GetHeight(),
    "What's New action buttons must stay symmetric")
for _, button in ipairs({dialog.updateButton, dialog.notesButton, dialog.next, dialog.previous}) do
    assert(button.normalFont == "GameFontHighlightSmall" and button.highlightFont == button.normalFont
        and button.disabledFont == "GameFontDisableSmall", "release actions must use consistent typography")
end
assert(not dialog.link:IsShown() and not dialog.link.focus, "login must not take keyboard focus")
local readerHeight = dialog:GetHeight()
local footerY = dialog.point[5] * dialog:GetScale()
assert(dialog.scroll:GetHeight() == dialog.body:GetHeight() and readerHeight < 400)
assert(dialog.updateButton:GetWidth() == dialog.notesButton:GetWidth() and dialog.updateButton:GetWidth() < 200)
dialog.updateButton.scripts.OnClick()
local chooser = dialog.chooser
assert(chooser:IsShown() and dialog.title.text == addon.L.WHATS_NEW_UPDATES)
assert(chooser.hint.text == addon.L.WHATS_NEW_PLATFORM_HINT and not chooser.link:IsShown())
assert(#chooser.platforms == 2 and chooser.platforms[1].text == "Windows · Microsoft Store"
    and chooser.platforms[2].text == "Linux · GitHub")
local chooserHeight = dialog:GetHeight()
assert(chooserHeight < readerHeight and not dialog.reader:IsShown())
for i, url in ipairs({addon.companionStoreUrl, "https://github.com/N4UX-GIT/Offhand-DualMonitor/tree/main/Companion/Linux#install"}) do
    chooser.platforms[i]:Click()
    assert(dialog:GetHeight() == chooserHeight + chooser.link:GetHeight() + 6)
    assert(chooser.link.text == url and chooser.link.focus and chooser.link.highlight)
end
chooser.back:Click()
assert(dialog.reader:IsShown() and dialog:GetHeight() == readerHeight and dialog.title.text:find(firstRelease, 1, true))
assert(not chooser:IsShown() and not chooser.link.focus and dialog.page == 1 and not OffhandDB.lastSeenRelease)
dialog.notesButton:Click()
local notesOverrides = {
    ["2.1.5-beta.44"] = "https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v2.1.5-beta.44-r2",
}
local releaseNotes = notesOverrides[firstRelease] or "https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v" .. firstRelease
assert(dialog.link.text == releaseNotes,
    "the current beta must link to its matching release notes")
local pageIds = {"ADDONS", "ALERTS", "FIXES", "COMPANION"}
assert(firstRelease == "2.1.5-beta.47")
local function CheckPage(i)
    local key = "WHATS_NEW_47_" .. pageIds[i]
    assert(dialog.heading.text == assert(addon.L[key.."_TITLE"]) and dialog.body.text:find(assert(addon.L[key.."_BODY"]), 1, true))
    assert(dialog.page == i and dialog.progress.text == addon.L.WHATS_NEW_PAGE_COUNT:format(i, #pageIds))
    assert(dialog.previous:IsEnabled() == (i > 1))
end
CheckPage(1)
local nextAnchor = table.concat({dialog.next.point[1], dialog.next.point[3], dialog.next.point[4], dialog.next.point[5]}, "/")
assert(not dialog.body.text:find("2.1.7-beta.9", 1, true), "span history is not release news")
for i = 2, #pageIds do
    dialog.next:Click()
    CheckPage(i)
    assert(dialog.point[5] * dialog:GetScale() == footerY and nextAnchor == table.concat({dialog.next.point[1], dialog.next.point[3], dialog.next.point[4], dialog.next.point[5]}, "/"),
        "successive clicks on Next must hit the same place on every page and after dismissing a copy field")
    assert(not dialog.link:IsShown() and not dialog.link:HasFocus())
    assert(OffhandDB.lastSeenRelease == nil, "reading a page must not acknowledge the release")
end
assert(dialog.next.text == addon.L.WHATS_NEW_DONE)
for i = #pageIds - 1, 1, -1 do
    dialog.previous:Click()
    CheckPage(i)
end
assert(not dialog.body.text:find(addon.L.WHATS_NEW_COMPANION_CHECK, 1, true))

cinematic = true
Event("PLAYER_CONTROL_LOST")
assert(not dialog:IsShown() and not dialog.link.focus and OffhandDB.lastSeenRelease == nil)
cinematic = false
Event("PLAYER_CONTROL_GAINED")
Flush()
assert(dialog:IsShown() and not dialog.link:IsShown(), "interrupted notice must return unread")
CheckPage(1)
dialog.children[1].scripts.OnClick() -- Title-bar close button.
Flush()
assert(addon.guideOpened == 0 and OffhandDB.lastSeenRelease == firstRelease,
    "dismissal on a completed account should save the account-wide release without reopening setup")
Event("PLAYER_ENTERING_WORLD")
Flush()
assert(not dialog:IsShown() and addon.guideOpened == 0)

addon = Load(OffhandDB)
addon:MarkSetupComplete()
OffhandCompanionTopology = { companionVersion = "2.2.0" }
Login()
assert(not frames.OffhandWhatsNewFrame, "reload/character swap must not repeat the notice")
gamepad = true
SlashCmdList.OFFHAND("whatsnew")
dialog = assert(frames.OffhandWhatsNewFrame)
chooser = dialog.chooser
assert(dialog:IsShown() and not dialog.updateButton.uiPrimary, "newer Companion must not get an update prompt")
CheckPage(1)
-- Dynamic key propagation leaves chat, gameplay keys and hidden dialogs alone.
local function key(k) dialog.scripts.OnKeyDown(dialog,k) end
local function pad(k) dialog.scripts.OnGamePadButtonDown(dialog,k) end
key("W"); assert(dialog.propagate and not dialog.focused)
GetCurrentKeyBoardFocus = function() return {} end
key("TAB"); assert(dialog.propagate and not dialog.focused)
GetCurrentKeyBoardFocus = nil
key("TAB"); assert(not dialog.propagate and dialog.focused == dialog.next)
key("ENTER"); CheckPage(2)
pad("PADRSHOULDER"); CheckPage(3)
pad("PADLSHOULDER"); CheckPage(2)
pad("PADDLEFT"); assert(dialog.focused == dialog.previous)
pad("PAD1"); CheckPage(1)
pad("PADDRIGHT"); assert(dialog.focused == dialog.updateButton)
dialog.updateButton.scripts.OnClick()
pad("PADRSHOULDER"); assert(dialog.page == 1)
pad("PADDDOWN"); pad("PAD1")
assert(chooser.link.text == "https://github.com/N4UX-GIT/Offhand-DualMonitor/tree/main/Companion/Linux#install" and not chooser.link.focus,
    "controller mode should not force keyboard focus")
pad("PAD2")
assert(not chooser:IsShown() and dialog.focused == dialog.updateButton and dialog:IsShown())
addon.WhatsNew:Dismiss()
gamepad = false
metrics = { isSpanned = true, gameLeft = 0, gameRight = 560,
    gameBottom = 0, gameTop = 340, gameWidth = 560, gameHeight = 340 }
-- The Beta 45 guide includes the dedicated Companion update page.
addon.fullVersion = "2.1.5-beta.45"
for _,version in ipairs({"2.1.9-beta.1", "2.1.9-beta.2", "2.1.9-beta.3", "2.1.9-beta.4", "2.1.9-beta.5", "invalid"}) do
    OffhandCompanionTopology = { companionVersion = version }
    SlashCmdList.OFFHAND("whatsnew")
    local shouldSuggest = version:match("beta%.[123]$") ~= nil
    assert(not not dialog.updateButton.uiPrimary == shouldSuggest)
    for _ = 2, 5 do dialog.next:Click() end
    assert((dialog.body.text:find(addon.L.WHATS_NEW_COMPANION_CHECK, 1, true) ~= nil) == shouldSuggest)
    dialog.notesButton:Click()
    assert(dialog:GetHeight() * dialog:GetScale() <= metrics.gameHeight - 31,
        "wrapped highlights and the copyable release link must fit on a short Mainhand")
    addon.WhatsNew:Dismiss()
end
metrics = normalMetrics
addon.fullVersion = firstRelease

-- Read every line on a short Mainhand even with a long translation or a copy field open.
local savedBody = addon.L.WHATS_NEW_47_ALERTS_BODY
addon.L.WHATS_NEW_47_ALERTS_BODY = string.rep("Long localized paragraph about choosing the display. ", 80)
metrics = {isSpanned=true, gameLeft=20, gameRight=400, gameBottom=0, gameTop=304, gameWidth=380, gameHeight=304}
SlashCmdList.OFFHAND("whatsnew")
dialog.next:Click()
local shortPageHeight = dialog:GetHeight()
assert(dialog.updateButton:GetWidth() == dialog.notesButton:GetWidth()
    and dialog.updateButton:GetHeight() == dialog.notesButton:GetHeight(),
    "narrow What's New action buttons must stay symmetric")
dialog.updateButton:Click()
assert(chooser:IsShown() and not chooser.link:IsShown() and dialog:GetHeight()*dialog:GetScale() <= metrics.gameHeight - 31)
dialog.scripts.OnKeyDown(dialog,"ESCAPE")
assert(dialog.page == 2 and not chooser:IsShown() and dialog:GetHeight() == shortPageHeight)
dialog.notesButton:Click()
assert(dialog.scroll:GetHeight() >= 60, "a copy field must leave readable body space")
assert(dialog.body:GetHeight() > dialog.scroll:GetHeight() and dialog.link:IsShown())
assert(dialog:GetWidth()*dialog:GetScale() <= metrics.gameWidth-31 and dialog:GetHeight()*dialog:GetScale() <= metrics.gameHeight-31)
key("PAGEDOWN"); assert(dialog.propagate and dialog.scroll:GetVerticalScroll()==0, "copy box owns keyboard focus")
dialog.link:ClearFocus()
for _=1,200 do key("PAGEDOWN") end
assert(dialog.scroll:GetVerticalScroll() == dialog.body:GetHeight()-dialog.scroll:GetHeight(), "last line reachable")
dialog.scripts.OnKeyDown(dialog,"PAGEUP")
assert(dialog.scroll:GetVerticalScroll()<dialog.body:GetHeight()-dialog.scroll:GetHeight())
dialog.next:Click()
assert(dialog.scroll:GetVerticalScroll()==0 and not dialog.link:IsShown())
for _=4,#pageIds do dialog.next:Click() end
dialog.next:Click()
assert(not dialog:IsShown() and OffhandDB.lastSeenRelease==firstRelease)
addon.L.WHATS_NEW_47_ALERTS_BODY = savedBody
metrics=normalMetrics

for _, release in ipairs({
    {version="2.1.5-beta.44", text=addon.L.WHATS_NEW_BETA44},
    {version="2.1.5-beta.42", text=addon.L.WHATS_NEW_COMPANION_PAIRED:format("2.1.9-beta.4")},
    {version="2.1.5-beta.43", text=addon.L.WHATS_NEW_COMPANION_UNCHANGED},
}) do
    addon.fullVersion = release.version
    addon.WhatsNew:Open(metrics)
    assert(dialog.body.text:find(release.text, 1, true), "Companion announcement mismatch for " .. release.version)
    assert(not dialog.next:IsShown() and dialog.close:IsShown() and not dialog.gamepad)
    addon.WhatsNew:Interrupt()
end
addon.fullVersion = firstRelease

-- An account can have dismissed the published guide before the CoA page existed.
do
    local coa = true
    addon.API = {IsCoAClient = function() return coa end}
    assert(OffhandDB.lastSeenRelease == firstRelease and addon.WhatsNew:HasUnseenRelease())
    assert(addon.WhatsNew:MaybeShow(metrics, function() end))
    assert(dialog.heading.text == addon.L.WHATS_NEW_47_COA_TITLE
        and dialog.body.text == addon.L.WHATS_NEW_47_COA_BODY
        and dialog.progress.text == addon.L.WHATS_NEW_PAGE_COUNT:format(1, #pageIds + 1))
    addon.WhatsNew:Interrupt()
    assert(addon.WhatsNew:HasUnseenRelease() and not OffhandDB.lastSeenCoARelease)
    SlashCmdList.OFFHAND("whatsnew")
    for i, id in ipairs(pageIds) do
        dialog.next:Click()
        assert(dialog.heading.text == addon.L["WHATS_NEW_47_" .. id .. "_TITLE"]
            and dialog.progress.text == addon.L.WHATS_NEW_PAGE_COUNT:format(i + 1, #pageIds + 1))
    end
    assert(dialog.next.text == addon.L.WHATS_NEW_DONE)
    dialog.next:Click()
    assert(OffhandDB.lastSeenCoARelease == firstRelease and not addon.WhatsNew:HasUnseenRelease())
    SlashCmdList.OFFHAND("whatsnew")
    assert(dialog.heading.text == addon.L.WHATS_NEW_47_COA_TITLE)
    addon.WhatsNew:Dismiss()
    coa = false
    SlashCmdList.OFFHAND("whatsnew")
    CheckPage(1)
    addon.WhatsNew:Dismiss()
    assert(not addon.WhatsNew:HasUnseenRelease())
end

local account = OffhandDB
metadata["X-Offhand-Release"] = ""
metadata["X-Offhand-Addon-Release"] = ""
addon = Load(account)
OffhandCompanionTopology = nil
combat = true
Login()
assert(not frames.OffhandWhatsNewFrame and OffhandDB.lastSeenRelease == firstRelease)
combat = false
Event("PLAYER_REGEN_ENABLED")
Flush()
dialog = assert(frames.OffhandWhatsNewFrame)
assert(dialog:IsShown() and dialog.body.text:find(addon.L.WHATS_NEW_FALLBACK, 1, true)
    and not dialog.updateButton.uiPrimary and not dialog.body.text:find("last used", 1, true),
    "a new stable release should show a link and avoid guessing an absent Companion version")
addon.WhatsNew:Dismiss()
Flush()
assert(account.lastSeenRelease == addon.fullVersion)

metadata["X-Offhand-Release"] = firstRelease:match("-(.+)$")
addon = Load(account)
Login()
assert(not frames.OffhandWhatsNewFrame, "rolling back to a beta must not replace newer acknowledgement")
assert(addon.ForeverPersistence:SaveProfileSnapshot(true))
addon = Load({ foreverPersistenceRevision = 0 })
assert(OffhandDB.lastSeenRelease == account.lastSeenRelease and not addon.WhatsNew:HasUnseenRelease(),
    "the account-wide acknowledgement must survive the Forever fallback")
cvars = {}
addon = Load({profiles = {Default = {enabled = true}}})
addon:SetOnboardingResumeStep(4)
Login()
assert(addon.guideOpened == 1 and not frames.OffhandWhatsNewFrame and OffhandDB.lastSeenRelease == nil,
    "a saved setup handoff should take priority without consuming the release")

local function MissingCompanionMetrics()
    return { isSpanned = false, topologyStatus = "ABSENT", manualCanvasState = "EXACT_REQUIRED" }
end

local lastPopup
StaticPopup_Show = function(key) lastPopup = key end
cvars = {}
addon = Load({profiles = {Default = {enabled = true}}})
addon:SetEnabled(true)
addon:MarkSetupComplete()
addon:SetOnboardingSetupMethod("COMPANION")
metrics = MissingCompanionMetrics()
Login()
assert(lastPopup == "OFFHAND_COMPANION_HANDOFF_NOTICE" and addon.guideOpened == 0
    and not frames.OffhandWhatsNewFrame and addon.WhatsNew:HasUnseenRelease(),
    "a finished setup must show Companion recovery before opening or acknowledging release notes")

local savedAccount = OffhandDB
addon = Load(savedAccount)
metrics = normalMetrics
Login()
dialog = assert(frames.OffhandWhatsNewFrame)
assert(dialog:IsShown() and OffhandDB.lastSeenRelease == nil, "repair reload should show the unread release")
metrics = MissingCompanionMetrics()
addon:RefreshCompanionNoticeState(metrics)
assert(not dialog:IsShown() and addon.WhatsNew:HasUnseenRelease(),
    "display recovery must interrupt an open release notice without marking it as seen")

cvars = {}
addon = Load({profiles = {Default = {enabled = true}}})
addon:SetEnabled(true)
addon:MarkSetupComplete()
addon:SetOnboardingSetupMethod("COMPANION")
addon:SetOnboardingResumeStep(4)
lastPopup = nil
Login()
assert(addon.guideOpened == 1 and not lastPopup
    and not frames.OffhandWhatsNewFrame and addon.WhatsNew:HasUnseenRelease(),
    "setup restart must take priority over both exact handoff recovery and the unread release")

cvars = {}
addon = Load({profiles = {Default = {enabled = true}}})
addon:SetOnboardingSetupMethod("COMPANION")
Login()
assert(addon.guideOpened == 1 and not frames.OffhandWhatsNewFrame
    and addon.WhatsNew:HasUnseenRelease(), "unfinished Companion setup must wait for placement before release notes")
-- A learned Forever layout gets an eight-second chance to return. A prepared
-- Companion handoff is not required for this recovery to own the next click.
do
    local mismatch = {topologyStatus = "MISMATCH", isSpanned = false}
    local ready = {topologyStatus = "READY", companionTopology = true, isSpanned = true}
    local fallback, restore = "OFFHAND_FOREVER_SINGLE_SCREEN_LAYOUT", "OFFHAND_FOREVER_RESTORE_LAYOUT"
    local function Setup()
        cvars, metrics = {}, mismatch
        addon = Load({profiles = {Default = {enabled = true}}})
        addon.isForever = true
        addon:SetEnabled(true)
        addon:MarkSetupComplete()
        addon.HUD = {}
        for _, name in ipairs({"MainhandCompatibility","HUDCompatibility","HUDRecovery"}) do
            assert(loadfile("Core/" .. name .. ".lua"))("Offhand", addon)
        end
        addon.HUDRecovery.Install(addon.HUD)
        OffhandCharDB.foreverEditModeLayoutID = 4
        OffhandCharDB.foreverEditModeLayoutName = "Saved Offhand"
        local layout = {activeLayout = 4, layouts = {{layoutName = "Saved Offhand"}}}
        C_EditMode = {GetLayouts = function() return layout end,
            SetActiveLayout = function(id) layout.activeLayout = id end}
        local visible, native = {}, Widget()
        StaticPopup_Show = function(key)
            if key ~= fallback and key ~= restore then return end
            native:Show()
            visible[key] = native
            StaticPopupDialogs[key].OnShow(native)
        end
        StaticPopup_Hide = function(key)
            if visible[key] then
                native:Hide()
                visible[key] = nil
                StaticPopupDialogs[key].OnHide(native)
            end
        end
        return visible
    end
    local evaluations = 0
    local function Entry()
        evaluations = evaluations + 1
        return addon.WhatsNew:MaybeShow(metrics, Entry)
    end
    local function Update() addon.HUD:UpdateForeverRecoveryLayout(metrics) end

    local visible = Setup()
    assert(Entry() and addon.WhatsNew:IsShown())
    Update()
    assert(addon.HUD.foreverMismatchConfirmationPending and not addon.WhatsNew:IsShown())
    assert(Entry() and #timers == 1, "repeated entry must wait on the existing recovery timer")
    Flush()
    assert(visible[fallback] and not addon.WhatsNew:Open(metrics) and #timers == 0,
        "the real fallback choice blocks manual and automatic news without polling")
    StaticPopup_Hide(fallback)
    StaticPopupDialogs[fallback].OnCancel()
    Flush()
    assert(evaluations == 3 and addon.WhatsNew:IsShown() and addon.WhatsNew:HasUnseenRelease(),
        "declining fallback must resume the interrupted unread guide once")

    visible = Setup()
    evaluations = 0
    Update()
    assert(Entry() and not addon.WhatsNew:IsShown())
    metrics = ready
    Flush()
    assert(evaluations == 2 and not visible[fallback] and addon.WhatsNew:IsShown(),
        "a span returning during confirmation must resume the guide without a popup")

    visible = Setup()
    Update()
    assert(addon.WhatsNew:Open(metrics), "a manual reader may start during the grace period")
    Flush()
    assert(visible[fallback] and not addon.WhatsNew:IsShown() and addon.WhatsNew:HasUnseenRelease(),
        "a late fallback must interrupt manual reading without acknowledging it")
    StaticPopup_Hide(fallback)
    StaticPopupDialogs[fallback].OnAccept()
    Flush()
    assert(not addon.WhatsNew:IsShown() and addon.WhatsNew:Open(metrics),
        "manual readers can reopen after choosing a layout")
    metrics = ready
    Update()
    local restoreCard = assert(addon._gamepadSafePopup)
    assert(restoreCard:IsShown() and restoreCard.popupKey == restore and not visible[restore]
        and not addon.WhatsNew:IsShown() and not addon.WhatsNew:Open(metrics))
    assert(Entry())
    restoreCard.accept:Click()
    Flush()
    assert(addon.WhatsNew:IsShown() and addon.WhatsNew:HasUnseenRelease(),
        "restoring the custom layout must release the waiting automatic guide")

    -- The addon-owned pooled card invokes its definition's OnHide after
    -- clearing popupKey. It does not invoke Blizzard's native OnShow.
    local card = Widget()
    addon._gamepadSafePopup = card
    card.popupKey = fallback
    addon.WhatsNew:RefreshForeverRecovery()
    assert(not addon.WhatsNew:IsShown() and not addon.WhatsNew:Open(metrics))
    card:Hide()
    card.popupKey = nil
    StaticPopupDialogs[fallback].OnHide(card)
    Flush()
    assert(addon.WhatsNew:IsShown() and addon.WhatsNew:HasUnseenRelease())

    local guide = addon.WhatsNew
    card.popupKey = "OFFHAND_DISPLAY_SWITCH"
    card:Show()
    guide:DisplayOfferChanged(card, true)
    assert(not guide:IsShown() and guide:HasUnseenRelease() and not guide:Open(metrics))
    card:Hide()
    guide:DisplayOfferChanged(card, false)
    card.popupKey = "OFFHAND_MAINHAND_LAYOUT_RELOAD"
    card:Show()
    Flush()
    assert(not guide:IsShown(), "Apply must leave the follow-up reload prompt clear")
    card:Hide()
    card.popupKey = nil
    guide:RefreshForeverRecovery()
    Flush()
    assert(guide:IsShown() and guide:HasUnseenRelease())
    guide:Interrupt()
    local nativeOffer = Widget()
    guide:DisplayOfferChanged(nativeOffer, true)
    assert(Entry() and not guide:IsShown(), "an existing offer takes priority at login")
    nativeOffer:Hide()
    guide:DisplayOfferChanged(nativeOffer, false)
    Flush()
    assert(guide:IsShown() and guide:HasUnseenRelease(), "Cancel must resume the unread guide")
end
-- Exercise the actual translations in the narrow layout, including the copy row.
local function CheckTranslation(locale, client)
    GetLocale = function() return locale end
    addon = Load()
    assert(loadfile("Locales/" .. locale .. ".lua"))("Offhand", addon)
    metrics = {isSpanned = true, gameLeft = 20, gameBottom = 100, gameWidth = 380, gameHeight = 340}
    if addon.fullVersion == "2.1.5-beta.51" or addon.fullVersion == "2.1.5-beta.52"
        or addon.fullVersion == "2.1.5-beta.53" or addon.fullVersion == "2.1.5-beta.54"
        or addon.fullVersion == "2.1.5-beta.55" then addon.isForever = true end
    if addon.fullVersion == "2.1.5-beta.52" then OffhandCompanionTopology = {companionVersion="2.1.9-beta.7"} end
    if client then addon.isForever, addon.isRetail = client == "Forever", client == "Retail" end
    addon.WhatsNew:Open(metrics)
    OffhandCompanionTopology = nil
    dialog = assert(frames.OffhandWhatsNewFrame)
    local function CheckBounds()
        local bottom = dialog.point[5] * dialog:GetScale()
        assert(bottom >= metrics.gameBottom + 15 and
            bottom + dialog:GetHeight() * dialog:GetScale() <= metrics.gameBottom + metrics.gameHeight - 15, locale)
    end
    for page = 1, #dialog.pages do
        if page > 1 then dialog.next:Click() end
        if addon.fullVersion == "2.1.5-beta.56" then
            local L, topic = addon.L, dialog.pages[page]
            local key = "WHATS_NEW_56_" .. topic
            assert(dialog.heading.text == L[key .. "_TITLE"] and dialog.body.text == L[key .. "_BODY"], locale)
            if topic == "SETUP" or topic == "MAP" then
                assert(dialog.body.text:match("^[^\n]+\n[^\n]*/offhand guide[^\n]*\n"), locale)
            end
            local labels = {
                SETUP = {"/offhand guide", L.TAB_THEMES, L.TOUR_REDUCE},
                MAP = {L.WHATS_NEW_56_SETUP_BODY, L.START_MAP_CONFIRM, L.START_FULL},
                HELP = {"/offhand", L.TAB_HELP, L.RECOVERY_MISSING, L.DIAG_RUN, L.DIAG_SELECT, "Discord"},
                FOREVER = {"/reload", "EllesmereUI", "DefaultUI++", "Titan Panel"},
                RETAIL = {"WoW"},
                COMPANION = {L.WHATS_NEW_UPDATES, "GitHub", "Microsoft Store", "20"},
            }
            for _, term in ipairs(labels[topic]) do
                assert(dialog.body.text:find(term, 1, true), locale .. " " .. topic .. " " .. term)
            end
            dialog.notesButton:Click()
            assert(dialog.link:IsShown())
        elseif addon.fullVersion == "2.1.5-beta.55" then
            local keys = {"WHATS_NEW_54_HUD", "WHATS_NEW_55_RECOVERY", "WHATS_NEW_54_ADDONS",
                "WHATS_NEW_54_WINDOWS", "WHATS_NEW_55_PLACEMENT"}
            local key = keys[page]
            assert(#dialog.pages == #keys and dialog.heading.text == addon.L[key .. "_TITLE"], locale)
            assert(dialog.body.text == addon.L[key .. "_BODY"], locale)
            if page == 2 then
                for _, term in ipairs({addon.L.TAB_DISPLAY, "70%", "WoW", "15", "53", "54"}) do
                    assert(dialog.body.text:find(term,1,true),locale .. " " .. term)
                end
            elseif page == 5 then
                for _, term in ipairs({"EllesmereUI", "DefaultUI++", "Chattynator"}) do
                    assert(dialog.body.text:find(term,1,true),locale .. " " .. term)
                end
            end
        elseif addon.fullVersion == "2.1.5-beta.54" then
            local key = "WHATS_NEW_54_" .. dialog.pages[page]
            assert(#dialog.pages == 4 and dialog.heading.text == addon.L[key .. "_TITLE"], locale)
            assert(dialog.body.text == addon.L[key .. "_BODY"], locale)
            local terms = {
                {addon.L.FOREVER_RESTORE_REFRESH, addon.L.FOREVER_RESTORE_SAVED_LAYOUT},
                {addon.L.TAB_DISPLAY, addon.L.CARD_SCALE_ALIGNMENT, "70%", "/offhand"},
                {"DefaultUI++", "DaylightUI", "EllesmereUI"},
                {addon.L.TAB_GAME_HUD, addon.L.CARD_POPUPS_ALERTS, "OpenMap"},
            }
            for _, term in ipairs(terms[page]) do
                assert(dialog.body.text:gsub("70 %%", "70%%"):find(term, 1, true), locale .. " " .. term)
            end
        elseif addon.fullVersion == "2.1.5-beta.53" then
            local key = "WHATS_NEW_53_" .. dialog.pages[page]
            assert(#dialog.pages == 2 and dialog.heading.text == addon.L[key .. "_TITLE"], locale)
            assert(dialog.body.text == addon.L[key .. "_BODY"], locale)
        elseif addon.fullVersion == "2.1.5-beta.52" then
            assert(#dialog.pages == 7, locale)
            if page == 1 then
                assert(dialog.heading.text == addon.L.WHATS_NEW_SPAN_VERSION_TITLE, locale)
                assert(dialog.body.text == addon.L.WHATS_NEW_SPAN_VERSION:format(
                    "2.1.9-beta.7", addon.companionFullVersion, addon.L.WHATS_NEW_UPDATES), locale)
            else
                local key = "WHATS_NEW_52_" .. dialog.pages[page]
                assert(dialog.heading.text == addon.L[key .. "_TITLE"], locale)
                assert(dialog.body.text == addon.L[key .. "_BODY"], locale)
            end
        elseif addon.fullVersion == "2.1.5-beta.51" then
            local key = "WHATS_NEW_51_" .. dialog.pages[page]
            assert(#dialog.pages == 7 and dialog.heading.text == addon.L[key .. "_TITLE"], locale)
            assert(dialog.body.text:find(addon.L[key .. "_BODY"],1,true), locale)
        elseif addon.fullVersion == "2.1.5-beta.50" then
            local key = "WHATS_NEW_50_" .. dialog.pages[page]
            assert(#dialog.pages == 5 and dialog.heading.text == addon.L[key .. "_TITLE"], locale)
            assert(dialog.body.text:find(addon.L[key .. "_BODY"], 1, true), locale)
        end
        CheckBounds()
    end
    dialog.updateButton:Click()
    CheckBounds()
    dialog.chooser.platforms[1]:Click()
    CheckBounds()
    dialog.chooser.back:Click()
    assert(dialog.page == #dialog.pages and dialog.reader:IsShown())
    if addon.fullVersion == "2.1.5-beta.55" then
        addon.WhatsNew:Dismiss()
        addon.db.hudScale, addon.db.hudScaleExplicit, addon.db.reviewBeta54Scale = .70, false, true
        UIParent:SetScale(.64)
        addon.ScaleRecovery:Show(metrics)
        local card = assert(frames.OffhandScaleRecoveryFrame)
        local function CheckCard()
            local scale = card:GetScale()
            local cx, cy = card.point[4]*scale, card.point[5]*scale
            local w, h = card:GetWidth()*scale/2, card:GetHeight()*scale/2
            assert(cx-w >= metrics.gameLeft and cx+w <= metrics.gameLeft+metrics.gameWidth, locale)
            assert(cy-h >= metrics.gameBottom and cy+h <= metrics.gameBottom+metrics.gameHeight, locale)
            assert(card.title.text == addon.L.SCALE_REVIEW_TITLE and card.fixed.text == addon.L.SCALE_REVIEW_FIXED, locale)
        end
        assert(card.body.text:find("Default",1,true) and card.body.text:find("64",1,true),locale)
        CheckCard()
        card.remaining = 15
        card.scripts.OnUpdate(card, 1)
        assert(card.body.text:find("14",1,true) and card.preview.text == addon.L.REGION_SCALE_CANCEL,locale)
        CheckCard()
        addon.ScaleRecovery:Interrupt()
    elseif addon.fullVersion == "2.1.5-beta.54" then
        local L = addon.L
        assert(L.DAYLIGHT_WIZARD_HELP:find(L.DAYLIGHT_WIZARD_FINISH, 1, true), locale)
        assert(L.FOREVER_RESTORE_REFRESH_TEXT:find(L.FOREVER_KEEP_MODERN, 1, true), locale)
        assert(L.FOREVER_PROTECTED_HUD_RECOVERY_TEXT:find(L.PROTECTED_HUD_RECOVERY_REPAIR, 1, true), locale)
        assert(L.WORKSPACE_CHARACTER_TOO_LARGE:format("tab","scale",85):find("85 ?%%"), locale)
        addon.WhatsNew:Dismiss()
        addon.isForever = false
        addon.WhatsNew:Open(metrics)
        assert(#dialog.pages == 1 and dialog.body.text == L.WHATS_NEW_54_SUMMARY_BODY, locale)
        CheckBounds()
    end
end
local function CheckTranslations(client)
    for _, locale in ipairs({"enUS", "deDE", "esES", "esMX", "frFR", "itIT", "koKR", "ptBR", "ruRU", "zhCN", "zhTW"}) do
        CheckTranslation(locale, client)
    end
end
CheckTranslations()
metadata["X-Offhand-Release"] = "beta.50"
metadata["X-Offhand-Addon-Release"] = "beta.50"
CheckTranslations()
assert(addon.fullVersion == "2.1.5-beta.50")
metadata["X-Offhand-Release"] = "beta.51"
metadata["X-Offhand-Addon-Release"] = "beta.51"
CheckTranslations()
assert(addon.fullVersion == "2.1.5-beta.51")
metadata["X-Offhand-Release"] = "beta.52"
metadata["X-Offhand-Addon-Release"] = "beta.52"
CheckTranslations()
assert(addon.fullVersion == "2.1.5-beta.52")
metadata["X-Offhand-Release"] = "beta.53"
metadata["X-Offhand-Addon-Release"] = "beta.53"
CheckTranslations()
assert(addon.fullVersion == "2.1.5-beta.53")
metadata["X-Offhand-Release"] = "beta.54"
metadata["X-Offhand-Addon-Release"] = "beta.54"
CheckTranslations()
assert(addon.fullVersion == "2.1.5-beta.54")
metadata["X-Offhand-Release"] = "beta.55"
metadata["X-Offhand-Addon-Release"] = "beta.55"
CheckTranslations()
assert(addon.fullVersion == "2.1.5-beta.55")
metadata["X-Offhand-Release"] = "beta.56"
metadata["X-Offhand-Addon-Release"] = "beta.56"
for _, client in ipairs({"Forever", "Retail", "Other"}) do
    CheckTranslations(client)
end
assert(addon.fullVersion == "2.1.5-beta.56")
print("PASS: release login, acknowledgement, replay, Store handoff and deferrals")
