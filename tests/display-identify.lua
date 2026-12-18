-- No desktop enumeration or protected/native frame writes are needed.
local frames, metrics, combat = {}, nil, false
local function Frame()
    local f = {scripts = {}, events = {}, shown = false}
    frames[#frames + 1] = f
    function f:SetSize(w, h) self.width, self.height = w, h end
    function f:SetPoint(...) self.point = {...} end
    function f:ClearAllPoints() self.point = nil end
    function f:SetScale(scale) self.scale = scale end
    function f:SetFrameStrata() end
    function f:EnableMouse(value) self.mouse = value end
    function f:SetWordWrap() end
    function f:SetText(text) self.text = text end
    function f:SetScript(event, handler) self.scripts[event] = handler end
    function f:RegisterEvent(event) self.events[event] = true end
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false end
    function f:CreateFontString() return Frame() end
    return f
end
CreateFrame = Frame
UIParent = {GetWidth = function() return 1200 end, GetHeight = function() return 768 end}
InCombatLockdown = function() return combat end
local addon = {L = setmetatable({}, {__index = function(_, key) return key end}),
    UIControls = {StyleSurface = function() end},
    Viewport = {GetMetrics = function() return metrics end},
    Print = function(self, text) self.message = text end}
assert(loadfile("UI/DisplayIdentify.lua"))("Offhand", addon)
local identify = addon.DisplayIdentify
local fallback = identify:GetRegions(nil)
assert(#fallback == 1 and fallback[1].title == "IDENTIFY_WINDOW",
    "unspanned windows must not pretend to identify physical displays")
addon.IsMacClient = function() return true end
assert(identify:GetRegions(nil)[1].detail == "IDENTIFY_UNSPANNED_MAC",
    "unspanned macOS instructions must point to System Settings")
addon.IsMacClient = nil
metrics = {isSpanned = true, companionTopology = true,
    physicalWidth = 4000, physicalHeight = 2560,
    gamePixelLeft = 1440, gamePixelBottom = 200, gamePixelWidth = 2560, gamePixelHeight = 1440,
    workspacePixelLeft = 0, workspacePixelBottom = 0, workspacePixelWidth = 1440, workspacePixelHeight = 2560}
local regions = identify:GetRegions(metrics)
assert(#regions == 2 and regions[1].x == 432 and regions[1].y == 60
    and regions[1].width == 768 and regions[1].height == 432,
    "unequal display heights and offsets must convert each physical axis independently")
assert(regions[2].width == 432 and regions[2].height == 768)
assert(regions[1].detail == "IDENTIFY_EXACT")
metrics.companionTopology = false
assert(identify:GetRegions(metrics)[1].detail == "IDENTIFY_CONFIGURED",
    "manual regions must not be described as detected physical screens")
metrics.workspacePixelWidth = math.huge
assert(#identify:GetRegions(metrics) == 1, "malformed rectangles must fall back to the current window")
metrics.workspacePixelWidth = 1440
assert(identify:Show())
local first, second = frames[1], frames[5]
assert(first.shown and second.shown and not first.mouse and not second.mouse,
    "only small label cards should be shown, without a full-screen input blocker")
assert(first.title.text == "IDENTIFY_MAINHAND" and second.title.text == "IDENTIFY_OFFHAND")
assert(first.detail.text:find("2560×1440 px", 1, true) and second.detail.text:find("1440×2560 px", 1, true))
local controller = frames[9]
assert(controller.events.DISPLAY_SIZE_CHANGED and controller.events.UI_SCALE_CHANGED
    and controller.events.PLAYER_REGEN_DISABLED and controller.events.PLAYER_LEAVING_WORLD)
controller.scripts.OnUpdate(controller, 11)
assert(first.shown)
controller.scripts.OnUpdate(controller, 1)
assert(not first.shown and not second.shown and not controller.scripts.OnUpdate,
    "identification must expire and remove polling")
local count = #frames
identify:Show()
assert(#frames == count, "repeated identification must reuse cards and event handlers")
first.closeButton.scripts.OnClick()
assert(not first.shown and not second.shown)
identify:Show()
controller.scripts.OnEvent(controller, "DISPLAY_SIZE_CHANGED")
assert(not first.shown and not controller.scripts.OnUpdate,
    "a geometry change must invalidate the old labels immediately")
addon._displayGeometryTransitionActive = true
identify:Show()
assert(first.title.text == "IDENTIFY_WINDOW" and not second.shown)
addon._displayGeometryTransitionActive = nil
local original=metrics
addon.L.WORKSPACE_REGION_NUMBER="Workspace %d"
metrics={isSpanned=true,companionTopology=true,physicalWidth=6000,physicalHeight=2000,
    gamePixelLeft=1600,gamePixelBottom=0,gamePixelWidth=2400,gamePixelHeight=1440,
    primaryWorkspaceRegion="right",workspacePixelLeft=4000,workspacePixelBottom=0,
    workspacePixelWidth=2000,workspacePixelHeight=1200,
    workspaceRegions={{id="left",pixelX=0,pixelY=200,pixelWidth=1600,pixelHeight=1800},
        {id="right",pixelX=4000,pixelY=0,pixelWidth=2000,pixelHeight=1200},
        {id="above",pixelX=1600,pixelY=1440,pixelWidth=2400,pixelHeight=560}}}
local all=identify:GetRegions(metrics)
assert(#all==4 and all[2].title=="Workspace 1" and all[2].x==0 and all[3].x==800)
assert(all[4].title=="Workspace 3" and all[4].y==1440*768/2000)
assert(identify:Show() and frames[10].shown and frames[14].shown)
metrics.workspaceRegions[2].pixelWidth=2011
assert(#identify:GetRegions(metrics)==1,"malformed custom plan must not produce partial labels")
metrics=original
assert(identify:Show() and not frames[10].shown and not frames[14].shown)
identify:Hide()
combat = true
assert(not identify:Show() and addon.message == "IDENTIFY_COMBAT" and not first.shown)
combat = false
metrics = nil
addon.L.DISPLAY_CHECK_WINDOW_SIZE = "WoW %s"
addon.L.SETUP_DISPLAY_DEFAULTS = "Defaults %s"
addon.Viewport.GetSetupDisplaySizes = function()
    return 2114, 1353, {{index = 1, width = 2560, height = 1440}, {index = 2, width = 1440, height = 2560}}
end
identify:Show()
assert(first.title.text == "IDENTIFY_WINDOW" and not second.shown)
assert(first.detail.text:find("WoW 2114×1353", 1, true) and first.detail.text:find("#2 1440×2560", 1, true))
assert(first.closeButton.text == "IDENTIFY_BACK_TO_SETUP" and not controller.scripts.OnUpdate,
    "placement instructions must remain readable until explicitly closed or invalidated")
identify:Hide()
assert(not controller.scripts.OnUpdate)
print("PASS: display identification bounds, honest source labels, combat, reuse, timeout and invalidation")
