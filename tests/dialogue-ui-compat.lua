-- Dialogue UI confinement must translate only its UIParent-relative anchors.
-- The handling is the built-in bridge Bridges/DialogueUI/Bridge.lua, loaded
-- through the real Core/MainhandGeometry.lua and Core/Bridges.lua.
local function NewFrame(name)
    local frame = {name = name, points = {}, children = {}, scale = 1, width = 100, height = 100, scripts = {}}
    function frame:GetName() return self.name end
    function frame:GetParent() return self.parent end
    function frame:GetNumPoints() return #self.points end
    function frame:GetPoint(index)
        local point = self.points[index]
        if point then return unpack(point, 1, point.n) end
    end
    function frame:ClearAllPoints() self.points = {} end
    function frame:SetPoint(...) self.points[#self.points + 1] = {n = select("#", ...), ...} end
    function frame:GetChildren() return unpack(self.children) end
    function frame:GetScale() return self.scale end
    function frame:SetScale(value) self.scale = value end
    function frame:GetWidth() return self.width end
    function frame:GetHeight() return self.height end
    function frame:SetHeight(value) self.height = value end
    function frame:SetWidth(value) self.width = value end
    function frame:SetSize(width, height) self.width, self.height = width, height end
    function frame:HookScript(script, callback) self.scripts[script] = callback end
    function frame:IsForbidden() return self.forbidden == true end
    function frame:IsProtected() return self.protected == true end
    function frame:IsVisible() return self.visible == true end
    return frame
end

local function ReadSource(path)
    local handle = assert(io.open(path, "rb"), "missing " .. path)
    local text = handle:read("*a")
    handle:close()
    return text
end

UIParent = NewFrame("UIParent")
UIParent.width = 1366
UIParent.height = 768
WorldFrame = NewFrame("WorldFrame")
WorldFrame.height = 432
DialogueUI_DB = {FrameSize = 3}
local metrics = {isSpanned = true, physicalHeight = 2560, gamePixelHeight = 1440,
    gameLeft = 0, gameBottom = 0, gameRight = 1366, gameTop = 432}
local addon = {
    db = {enabled = true, seamRedirect = true},
    Viewport = {GetMetrics = function() return metrics end},
    PopupBounds = {Queue = function(self, frame, getAttachedFrame, fitScale)
        self.queued = frame
        self.getAttachedFrame = getAttachedFrame
        self.fitScale = fitScale
        self.queueCount = (self.queueCount or 0) + 1
    end},
}

local loader
local createdFrames = 0
CreateFrame = function(_, name)
    createdFrames = createdFrames + 1
    if name == "OffhandMainhandFrame" then
        local anchor = NewFrame(name)
        function anchor:SetFrameStrata() end
        function anchor:SetFrameLevel() end
        function anchor:SetAllPoints() end
        return anchor
    end
    loader = {
        RegisterEvent = function() end,
        SetScript = function(self, _, callback) self.callback = callback end,
    }
    return loader
end
local loaded = false
C_AddOns = {IsAddOnLoaded = function(name) return loaded and name == "DialogueUI" end}

local hookCount = 0
hooksecurefunc = function(target, method, callback)
    hookCount = hookCount + 1
    local original = target[method]
    target[method] = function(self, ...)
        local results = {original(self, ...)}
        callback(self, ...)
        return unpack(results)
    end
end

assert(loadfile("Core/MainhandGeometry.lua"))("Offhand", addon)
assert(loadfile("Core/AddonResilience.lua"))("Offhand", addon)
assert(loadfile("Core/Bridges.lua"))("Offhand", addon)

-- Without the bridge contract the file does nothing.
assert(loadfile("Bridges/DialogueUI/Bridge.lua"))("Offhand", {})

-- Dialogue UI absent at load: the bridge registers and only waits for it, as
-- the core module did (its loader always existed, so a vendor that loads
-- after Offhand is still attached). It hooks nothing until then.
do
    local early = {}
    assert(loadfile("Core/AddonResilience.lua"))("Offhand", early)
    assert(loadfile("Core/Bridges.lua"))("Offhand", early)
    early.API.GetMainhandFrame = function() end
    assert(loadfile("Bridges/DialogueUI/Bridge.lua"))("Offhand", early)
    assert(early.Bridges:Get("DialogueUI") ~= nil and createdFrames == 1 and loader ~= nil and hookCount == 0,
        "without Dialogue UI the bridge must only register and wait for it to load")
    assert(early.Bridges:GetDiagnostics() == nil, "a waiting bridge adds nothing to compact diagnostics")
    loader = nil
end

loaded = true
DUIQuestFrame = NewFrame("DUIQuestFrame")
DUIQuestFrame.visible = true
DUIQuestFrame.frameWidth = 504
DUIQuestFrame.frameHeight = 593
DUIQuestFrame:SetSize(504, 593)
function DUIQuestFrame:UpdateFrameSize()
    self.updateFrameSizeCalls = (self.updateFrameSizeCalls or 0) + 1
    self.frameWidth = 257
    self.frameHeight = 303
    self.halfFrameWidth = 100
    self.quarterFrameWidth = 50
    self:SetSize(self.frameWidth, self.frameHeight)
end
function DUIQuestFrame:OnSettingsChanged()
    self.settingsChangedCalls = (self.settingsChangedCalls or 0) + 1
end
local banner = NewFrame()
local internal = NewFrame()
local protected = NewFrame()
protected.protected = true
DUIQuestFrame.children = {banner, internal, protected}
DUIQuestFrame:SetPoint("CENTER", UIParent, "CENTER", 192, 0)
banner:SetPoint("TOP", UIParent, "TOP", 0, -76)
internal:SetPoint("TOPLEFT", DUIQuestFrame, "TOPLEFT", 12, -12)
protected:SetPoint("CENTER", UIParent, "CENTER", 0, 0)

DUIBookFrame = NewFrame("DUIBookFrame")
DUIBookFrame:SetPoint("LEFT", UIParent, "CENTER", -336, 0)
DUIDialogSettings = NewFrame("DUIDialogSettings")
DUIDialogSettings:SetPoint("CENTER", UIParent, "CENTER", -240, 0)

local function NewDialogueTooltip()
    local tooltip = NewFrame()
    tooltip.ProcessInfo = function() end
    tooltip.ProcessItemExternal = function() end
    tooltip.ToggleAlternateInfo = function() end
    tooltip.ReprocessInfo = function() end
    tooltip.Layout = function() end
    return tooltip
end
local dialogueTooltip = NewDialogueTooltip()
UIParent.children = {dialogueTooltip}

assert(loadfile("Bridges/DialogueUI/Bridge.lua"))("Offhand", addon)
local ids = addon.Bridges:List()
assert(#ids == 1 and ids[1] == "DialogueUI" and addon.Bridges:Get("DialogueUI") ~= nil,
    "the bridge must register as DialogueUI")
assert(addon.Bridges:GetDiagnostics() == nil,
    "the bridge must not add to the compact diagnostics line")
local compat = addon.API.GetBridgeNamespace("DialogueUI").Compat
local mainhand = addon.API.GetMainhandFrame()
assert(compat and mainhand, "the bridge must expose its handler and use the Mainhand frame")
assert(DUIQuestFrame:GetPoint(1) == "CENTER"
        and select(2, DUIQuestFrame:GetPoint(1)) == mainhand,
    "Dialogue root was not translated to Mainhand")
assert(select(2, banner:GetPoint(1)) == mainhand,
    "Dialogue banner was not translated to Mainhand")
local _, _, _, questX = DUIQuestFrame:GetPoint(1)
local _, _, _, _, bannerY = banner:GetPoint(1)
assert(questX == 192 and bannerY == -76,
    "Dialogue native offsets changed during Mainhand confinement")
assert(select(2, internal:GetPoint(1)) == DUIQuestFrame,
    "ordinary Dialogue child anchor was changed")
assert(select(2, protected:GetPoint(1)) == UIParent,
    "protected Dialogue child must remain untouched")
assert(select(2, DUIBookFrame:GetPoint(1)) == mainhand
        and select(2, DUIDialogSettings:GetPoint(1)) == mainhand,
    "Dialogue book or settings root was not translated")
assert(math.abs(DUIQuestFrame:GetScale() - 0.5625) < 0.001
        and math.abs(DUIBookFrame:GetScale() - 0.5625) < 0.001
        and math.abs(DUIDialogSettings:GetScale() - 0.5625) < 0.001,
    "Dialogue presentation roots were not scaled to Mainhand's pixel height")
assert(banner:GetScale() == 1,
    "Dialogue child received a second local scale compensation")
assert(addon.PopupBounds.queued == dialogueTooltip and dialogueTooltip.scripts.OnShow,
    "Dialogue UI's anonymous custom tooltip was not discovered")
local queuedBefore = addon.PopupBounds.queueCount
dialogueTooltip:SetPoint("BOTTOMLEFT", banner, "TOPRIGHT", 0, 2)
dialogueTooltip:Layout()
assert(addon.PopupBounds.queueCount >= queuedBefore + 2,
    "Dialogue tooltip anchor and layout did not queue physical confinement")

-- The current vendor creates its private reward tooltip without an explicit
-- parent and supplies it to item processors after processing the reward.
-- Its processor return value decides whether the vendor forces another Show.
local registrations, itemProcessor = 0, nil
DialogueUIAPI = {AddItemTooltipProcessorExternal = function(callback)
    registrations = registrations + 1
    itemProcessor = callback
end}
loader.callback(loader, "ADDON_LOADED", "DialogueUI")
compat:Refresh()
assert(registrations == 1 and type(itemProcessor) == "function",
    "a late item processor API must be registered once")
local private = NewDialogueTooltip()
local hooksBefore = hookCount
assert(not itemProcessor(private, 123, "fixture-reward") and not itemProcessor(private, 456, "fixture-reward"),
    "the Offhand processor must not request Show or a vendor content refresh")
assert(hookCount == hooksBefore + 2 and private.scripts.OnShow and addon.PopupBounds.queued == private,
    "two item events must attach one observer to the private tooltip")
queuedBefore = addon.PopupBounds.queueCount
private:SetPoint("BOTTOMLEFT", banner, "TOPRIGHT", 0, 2)
private:Layout()
assert(addon.PopupBounds.queueCount == queuedBefore + 2,
    "the private tooltip must be queued after the vendor's anchor and size writes")
local preview = {IsVisible = function() return true end}
local scene = {IsVisible = function() return true end}
private.PreviewModel = {Model1 = preview, ModelScene = scene}
private.usePreviewModel = true
DialogueUI_DB.TooltipShowItemComparison = false
assert(addon.PopupBounds.getAttachedFrame(private) == preview,
    "a dressable item preview can extend above the root even with comparison off")
preview.IsVisible = function() return false end
assert(addon.PopupBounds.getAttachedFrame(private) == scene, "include an active vendor ModelScene")
private.usePreviewModel = false
assert(not addon.PopupBounds.getAttachedFrame(private), "the closed preview must not reserve space")
-- Reporter: a 4K game below a 1440p workspace. A short hover follows the
-- game-height ratio, while a long comparison may need additional reduction.
metrics.physicalHeight, metrics.gamePixelHeight = 3600, 2160
local fit = addon.PopupBounds.fitScale
assert(fit(private, 0.48) and math.abs(private:GetScale() - 0.48) < 0.001)
assert(not fit(private, 0.48), "a second layout must not compound the fit")
assert(fit(private, 1.2) and math.abs(private:GetScale() - 0.6) < 0.001,
    "shrinking comparison content must recover the selected Mainhand scale")
private.scripts.OnHide(private)
assert(private:GetScale() == 1, "the vendor scale must return on hide")
fit(private, 0.45)
private:SetScale(0.8)
private.scripts.OnHide(private)
assert(private:GetScale() == 0.8, "a later external scale must survive release")
metrics.physicalHeight, metrics.gamePixelHeight = 2560, 1440
local protectedTooltip, forbiddenTooltip = NewDialogueTooltip(), NewDialogueTooltip()
protectedTooltip.protected, forbiddenTooltip.forbidden = true, true
for _, frame in ipairs({NewFrame(), protectedTooltip, forbiddenTooltip}) do
    queuedBefore, hooksBefore = addon.PopupBounds.queueCount, hookCount
    assert(not itemProcessor(frame) and addon.PopupBounds.queueCount == queuedBefore and hookCount == hooksBefore,
        "unrelated, protected and forbidden frames must stay under vendor control")
end

-- Dialogue UI's intro animation repeatedly resets the root against UIParent.
-- The SetPoint observer must translate each new native point without changing
-- its own offset or accumulating Mainhand displacement.
DUIQuestFrame:ClearAllPoints()
DUIQuestFrame:SetPoint("CENTER", UIParent, "CENTER", 155, 0)
local point, relativeTo, relativePoint, x, y = DUIQuestFrame:GetPoint(1)
assert(point == "CENTER" and relativeTo == mainhand and relativePoint == "CENTER"
        and x == 155 and y == 0,
    "animated Dialogue anchor was not translated idempotently")

-- A frame-size change can leave the Unfold animation's half-height behind.
-- The completed native transaction must finish at Dialogue UI's own target.
DialogueUI_DB.FrameSize = 2
DUIQuestFrame:UpdateFrameSize()
assert(DUIQuestFrame.updateFrameSizeCalls == 1
        and DUIQuestFrame:GetHeight() == DUIQuestFrame.frameHeight
        and DUIQuestFrame:GetWidth() == 444
        and DUIQuestFrame:GetHeight() == 522
        and DUIQuestFrame.halfFrameWidth == 194
        and DUIQuestFrame.quarterFrameWidth == 97
        and math.abs(DUIQuestFrame:GetScale() - 0.5625) < 0.001,
    "Dialogue quest size refresh was not normalized from the constrained WorldFrame")

addon.db.enabled = false
compat:Refresh()
assert(select(2, DUIQuestFrame:GetPoint(1)) == UIParent
        and select(2, banner:GetPoint(1)) == UIParent
        and select(2, DUIBookFrame:GetPoint(1)) == UIParent,
    "disabling Offhand did not restore Dialogue UI's native anchor owner")
local _, _, _, restoredX = DUIQuestFrame:GetPoint(1)
assert(math.abs(restoredX - 155) < 0.001,
    "disabling Offhand did not restore Dialogue UI's native offset")
assert(DUIQuestFrame:GetScale() == 1 and DUIBookFrame:GetScale() == 1
        and DUIDialogSettings:GetScale() == 1,
    "disabling Offhand did not restore Dialogue UI's native scale")

addon.db.enabled = true
metrics.isSpanned = false
DUIQuestFrame:ClearAllPoints()
DUIQuestFrame:SetPoint("CENTER", UIParent, "CENTER", 100, 0)
assert(select(2, DUIQuestFrame:GetPoint(1)) == UIParent,
    "single-screen Dialogue UI was unnecessarily changed")

local diagnostics = compat:GetDiagnostics()
assert(diagnostics:find("DialogueUI=loaded", 1, true)
        and diagnostics:find("MainhandConfinement=inactive", 1, true),
    "Dialogue UI compatibility state was not diagnosable")

-- Frames Dialogue UI places against the screen outside the observed roots:
-- the LFG alert under the alert frame (TOP of UIParent), the book's screen
-- vignette (screen TOP to BOTTOM), the parentless clipboard (UIParent CENTER)
-- and reward tooltip, and the quest-complete flyout (a UIParent child placed
-- no lower than half of UIParent). The layout above is stacked with the game
-- below; the second pass is side by side.
do
    metrics.isSpanned = true
    local alertFrame, lfgAlert, alertText = NewFrame(), NewFrame(), NewFrame()
    lfgAlert:SetPoint("TOP", UIParent, "TOP", 0, -48)
    alertText:SetPoint("TOPRIGHT", alertFrame, "TOPRIGHT", 0, 0)
    alertFrame.children = {lfgAlert, alertText}
    DUIQuestFrame.children = {banner, internal, protected, alertFrame}
    local vignette = NewFrame()
    vignette:SetPoint("TOPLEFT", nil, "TOP", -400, 1)
    vignette:SetPoint("BOTTOMRIGHT", nil, "BOTTOM", 300, -1)
    DUIBookFrame.ScreenVignette = vignette
    local parentlessTooltip, clipboard = NewDialogueTooltip(), NewFrame()
    clipboard.ShowContent = function() end
    clipboard.CloseIfShown = function() end
    clipboard.CloseIfFromSameSender = function() end
    local foreign, child, broken = NewDialogueTooltip(), NewDialogueTooltip(), NewFrame()
    function foreign:GetSourceLocation() return "Interface/AddOns/AnotherAddon/Tooltip.lua:1" end
    child.parent = DUIQuestFrame
    function broken:GetParent() error("inaccessible frame") end
    local frameList, walks = {foreign, child, broken}, 0
    for i = 4, 64 do frameList[i] = NewFrame() end
    frameList[65], frameList[66] = parentlessTooltip, clipboard
    local tasks = {}
    C_Timer = {After = function(_, fn) tasks[#tasks+1] = fn end}
    EnumerateFrames = function(previous)
        walks = walks + 1
        if previous == nil then return frameList[1] end
        for index, frame in ipairs(frameList) do
            if frame == previous then return frameList[index + 1] end
        end
    end
    local flyout
    function DUIQuestFrame:HandleQuestComplete()
        if not flyout then
            flyout = NewFrame()
            for _, method in ipairs({"SetQuestData", "SetWatchedQuest", "SetQuestRewards", "DisplayErrorMessage"}) do
                flyout[method] = function() end
            end
            UIParent.children = {dialogueTooltip, flyout}
        end
        flyout:ClearAllPoints()
        flyout:SetPoint("TOP", UIParent, "BOTTOMLEFT", 600, 700)
    end

    local function on(frame, index, relativeTo, x, y)
        local _, rel, _, px, py = frame:GetPoint(index)
        return rel == relativeTo and px == x and py == y
    end
    compat:Refresh()
    assert(walks == 64 and #tasks == 1 and not parentlessTooltip.scripts.OnShow,
        "discovery yields before reaching the second batch")
    InCombatLockdown = function() return true end
    table.remove(tasks, 1)()
    assert(walks == 64 and #tasks == 0, "discovery waits during combat")
    InCombatLockdown = nil
    compat:Refresh()
    C_Timer = nil
    assert(not foreign.scripts.OnShow and not child.scripts.OnShow, "ignore other addons and parented lookalikes")
    assert(on(lfgAlert, 1, mainhand, 0, -48), "the LFG alert must follow Mainhand's top with its own offset")
    assert(on(alertText, 1, alertFrame, 0, 0), "a grandchild anchored to its parent must stay untouched")
    assert(on(vignette, 1, mainhand, -400, 1) and on(vignette, 2, mainhand, 300, -1),
        "the book's screen vignette must span Mainhand, not the whole canvas")
    assert(parentlessTooltip.scripts.OnShow and addon.PopupBounds.queued == parentlessTooltip,
        "the parentless reward tooltip must be found before any item reward was processed")
    assert(math.abs(clipboard:GetScale() - 0.5625) < 0.001, "the clipboard must be scaled like the roots")
    clipboard:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    assert(on(clipboard, 1, mainhand, 0, 0), "the clipboard's first anchor must move from the seam to Mainhand")
    local walked = walks
    compat:Refresh()
    assert(walks == walked, "the frame list must be walked only once")

    local queued, hooks = addon.PopupBounds.queueCount, hookCount
    DUIQuestFrame:HandleQuestComplete()
    assert(addon.PopupBounds.queued == flyout and addon.PopupBounds.queueCount > queued,
        "the new quest-complete flyout must be queued for popup bounds")
    queued = addon.PopupBounds.queueCount
    flyout.scripts.OnShow(flyout)
    DUIQuestFrame:HandleQuestComplete()
    assert(addon.PopupBounds.queueCount == queued + 2 and hookCount == hooks + 1,
        "the flyout must be queued on show and on each placement, and hooked once")
    assert(on(flyout, 1, UIParent, 600, 700), "the flyout's own anchor is left to popup bounds")

    -- Side by side, Mainhand on the right: the same frames stay on Mainhand,
    -- at Mainhand's full pixel height.
    metrics.gameLeft, metrics.gameRight, metrics.gameTop = 683, 1366, 768
    metrics.physicalHeight, metrics.gamePixelHeight = 1440, 1440
    compat:Refresh()
    assert(on(lfgAlert, 1, mainhand, 0, -48) and on(vignette, 2, mainhand, 300, -1)
        and on(clipboard, 1, mainhand, 0, 0) and math.abs(clipboard:GetScale() - 1) < 0.001,
        "side by side, the screen-anchored frames must stay on Mainhand")

    metrics.isSpanned = false
    compat:Refresh()
    assert(on(lfgAlert, 1, UIParent, 0, -48) and on(vignette, 1, UIParent, -400, 1)
        and on(vignette, 2, UIParent, 300, -1) and on(clipboard, 1, UIParent, 0, 0)
        and clipboard:GetScale() == 1, "unspanning must give the vendor's anchors and scale back")
    metrics.gameLeft, metrics.gameRight, metrics.gameTop = 0, 1366, 432
    metrics.physicalHeight, metrics.gamePixelHeight = 2560, 1440
end

-- Use the real deferred popup service with the reporter's rounded UI bounds.
-- Coordinates below are frame-local and include a model extending above the root.
do
    addon.modules, addon.db.seamRedirect = {}, true
    metrics.isSpanned, metrics.physicalHeight, metrics.gamePixelHeight = true, 3600, 2160
    metrics.gameLeft, metrics.gameBottom, metrics.gameRight, metrics.gameTop = 0, 0, 2101, 1182
    UIParent.GetEffectiveScale = function() return 0.390 end
    assert(loadfile("Core/PopupBounds.lua"))("Offhand", addon)
    local tasks = {}
    C_Timer = {After = function(_, fn) tasks[#tasks+1] = fn end}
    local function settle()
        for i = 1, 12 do
            if #tasks == 0 then return end
            table.remove(tasks, 1)()
        end
        error("tooltip placement failed to settle")
    end
    local t, model = NewDialogueTooltip(), NewFrame()
    local x, y, height = 450, 350, 200
    t.visible, model.visible = true, true
    t.GetEffectiveScale = t.GetScale
    t.GetLeft = function() return x / t.scale end
    t.GetRight = function() return t:GetLeft() + 300 end
    t.GetTop = function() return y / t.scale end
    t.GetBottom = function() return t:GetTop() - height end
    t.SetPoint = function(_, _, _, _, left, top) x, y = left*t.scale, top*t.scale end
    model.GetEffectiveScale = function() return t.scale end
    model.GetTop = function() return t:GetTop() + 80 end
    model.GetBottom = function() return t:GetTop() - 20 end
    model.GetLeft, model.GetRight = t.GetLeft, t.GetRight
    t.PreviewModel, t.usePreviewModel = {Model1 = model}, true
    itemProcessor(t, 123)
    settle()
    assert(math.abs(t.scale - 0.6) < 0.001)
    height = 1100
    t:Layout()
    settle()
    local toUI = t.scale / UIParent:GetEffectiveScale()
    assert(t.scale < 0.6 and model:GetTop()*toUI <= metrics.gameTop - 4 + 0.01
        and t:GetBottom()*toUI >= 4 - 0.01, "model and final comparison row must both fit")
    height = 200
    t:Layout()
    settle()
    assert(math.abs(t.scale - 0.6) < 0.001, "short content must grow back")
    addon.db.seamRedirect = false
    addon.Bridges:Refresh("layout")
    assert(t.scale == 1, "turning off popup redirection must release the visible tooltip")
    addon.db.seamRedirect = true
    t:Layout()
    settle()
    metrics.isSpanned = false
    compat:Refresh()
    assert(t.scale == 1, "unspanning with the reward still visible must restore its original scale")
end

-- The panel and reward have separate owners and dimensions.
do
    local quest = DUIQuestFrame
    -- The native dialog, like its private tooltip, can have a different
    -- effective scale from UIParent. An intro also offsets its center.
    metrics.physicalHeight, metrics.gamePixelHeight = 3600, 2160
    metrics.gameLeft, metrics.gameBottom, metrics.gameRight, metrics.gameTop = 0, 0, 2101, 1182
    UIParent.GetEffectiveScale = function() return 0.39 end
    quest.GetEffectiveScale = function() return quest.scale end
    quest:SetSize(600, 550)
    quest.frameHeight = 550
    metrics.isSpanned = true
    quest:ClearAllPoints()
    quest:SetPoint("CENTER", UIParent, "CENTER", 700, 200)
    local function fits()
        local _, parent, _, x, y = quest:GetPoint(1)
        local factor = quest:GetEffectiveScale() / UIParent:GetEffectiveScale()
        return parent == mainhand and (math.abs(x) + quest.width / 2) * factor <= 2101/2 + 0.001
            and (math.abs(y) + quest.frameHeight / 2) * factor <= 1182/2 + 0.001
    end
    assert(fits() and quest.scale == 0.6, "an offset quest panel should fit without shrinking when possible")
    metrics.gameRight = 4202
    compat:Refresh()
    assert(select(4, quest:GetPoint(1)) == 700, "a wider Mainhand must recover the vendor offset")
    metrics.gameRight = 2101
    quest:SetSize(840, 1000)
    quest.frameHeight = 1000
    compat:Refresh()
    assert(fits() and math.abs(quest.scale - 1182 * 0.39 / 1000) < 0.001,
        "a panel taller than Mainhand must fit at its complete intro height")
    compat:Refresh()
    assert(fits(), "repeated panel refresh must not accumulate a scale or offset")
    quest:ClearAllPoints()
    quest:SetPoint("CENTER", UIParent, "CENTER", -715, 0)
    assert(fits(), "a fresh native animation offset must be confined on the other side")
    metrics.isSpanned = false
    compat:Refresh()
    local _, parent, _, x, y = quest:GetPoint(1)
    assert(parent == UIParent and x == -715 and y == 0 and quest:GetScale() == 1,
        "unspanning must return the latest native center offset and scale")
end

-- The bridge reaches Offhand through Offhand.API only.
local source = ReadSource("Bridges/DialogueUI/Bridge.lua")
for _, needle in ipairs({"Offhand.db", "Offhand.Viewport", "Offhand.Canvas", "Offhand.isForever",
    "Offhand.Mainhand", "Offhand.PopupBounds", "Offhand.DialogueUICompat"}) do
    assert(not source:find(needle, 1, true), "the DialogueUI bridge must not reach " .. needle)
end

-- The core stays free of Dialogue UI specifics. Core/Init.lua keeps a guarded
-- debug print of the retired module, which is now inert. Every Core file is
-- listed in at least one manifest.
assert(io.open("Core/DialogueUICompat.lua", "rb") == nil,
    "Core/DialogueUICompat.lua must remain retired into Bridges/DialogueUI/Bridge.lua")
local coreFiles = {}
for _, manifest in ipairs({"Offhand.toc", "Offhand_Classic.toc", "Offhand_Forever.toc",
    "Offhand_Mainline.toc", "Offhand_Vanilla.toc", "Offhand_Wrath335a.toc"}) do
    for line in ReadSource(manifest):gmatch("[^\r\n]+") do
        local file = line:match("^Core\\([^\\]+%.lua)$")
        if file then coreFiles["Core/" .. file] = true end
    end
end
assert(coreFiles["Core/Bridges.lua"] and coreFiles["Core/Init.lua"], "manifest Core files were not read")
for file in pairs(coreFiles) do
    if file ~= "Core/Init.lua" then
        assert(not ReadSource(file):find("DialogueUI", 1, true), "core module must not name DialogueUI: " .. file)
    end
end

print("PASS: Dialogue UI Mainhand confinement, animation repair, restore, and safety boundary")
