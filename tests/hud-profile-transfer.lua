-- Exercise the real chooser, preview buttons and both suite adapters with
-- synthetic frames and profiles. No addon state is read from disk.
local function clone(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = clone(v) end
    return out
end
local combat, gamepad, saved, layout, change = false, false, nil, true, 0
local rect = {left = 1440, bottom = 0, right = 4000, top = 1440, width = 2560, height = 1440,
    screenWidth = 4000, screenHeight = 2560}
local function frame(x, y, w, h, relative, name, scale)
    return {
        x = x, y = y, relative = relative, visible = true,
        IsVisible = function(self) return self.visible end,
        GetEffectiveScale = function() return scale or 1 end,
        GetRect = function(self) return self.x, self.y, w, h end,
        GetNumPoints = function() return 1 end,
        GetName = function() return name end,
        GetPoint = function(self) return "BOTTOMLEFT", self.relative, "BOTTOMLEFT", self.x, self.y end,
    }
end
UIParent = frame(0, 0, 4000, 2560, nil, "UIParent")
Enum = {EditModeSystem = {UnitFrame = 1, ActionBar = 2}, EditModeUnitFrameSystemIndices = {Player = 1, Target = 2},
    EditModeActionBarSystemIndices = {MainBar = 1}}
local versions = {ElvUI = "v16.04", DefaultUIPlusPlus = "v0.8.2"}
C_AddOns = {GetAddOnMetadata = function(name)
    if name:match("^DefaultUIPlusPlus_") then return versions[name] or versions.DefaultUIPlusPlus end
    return versions[name]
end}
InCombatLockdown = function() return combat end
C_Timer = {After = function(_, f) f() end}
local addon = {isForever = true, db = {enabled = true}, Mainhand = {
    GetHUDTransferSource = function(_, fit, sizes)
        local c = {rect = rect, controller = gamepad}
        if not fit and layout then
            c.generated = {layoutName = "Offhand", systems = {
                {system = 1, systemIndex = 1, anchorInfo = {point = "CENTER", relativePoint = "BOTTOMLEFT",
                    relativeTo = "UIParent", offsetX = 2500, offsetY = 500}},
                {system = 1, systemIndex = 2, anchorInfo2 = {}},
            }}
        end
        return c
    end,
    SaveHUDTransferFallback = function(_, c, rows)
        saved = rows
        return true, "Fallback"
    end,
}, MainhandGeometry = {Signature = function() return tostring(change) end},
Viewport = {GetMetrics = function() return {isSpanned = false} end}}
local frames, widget = {}, {}
for _, key in ipairs({"ClearAllPoints", "SetPoint", "SetSize", "SetFrameStrata", "EnableMouse",
    "SetJustifyH", "SetWordWrap", "SetAllPoints", "SetFrameLevel", "SetColorTexture", "SetTextColor",
    "SetAlpha", "SetWidth", "SetHeight", "Raise"}) do widget[key] = function() end end
function widget:GetFrameLevel() return 1 end
function widget:GetName() return self.name end
function widget:SetScript(k, f) self[k] = f end
function widget:SetText(s) self.text = s end
function widget:Show() self.shown = true end
function widget:Hide()
    local shown = self.shown
    self.shown = false
    if shown and self.OnHide then self:OnHide() end
end
function widget:IsShown() return self.shown end
function widget:SetShown(v) self.shown = v end
function widget:SetEnabled(v) self.enabled = v end
function widget:IsEnabled() return self.enabled end
function widget:SetPoint(...) self.point = {...} end
function widget:Disable() self.enabled = false end
function widget:SetChecked(v) self.checked = v end
function widget:GetChecked() return self.checked end
function widget:CreateFontString() return CreateFrame() end
function widget:CreateTexture() return CreateFrame() end
CreateFrame = function(_, name)
    local obj = setmetatable({name = name}, {__index = widget})
    if name then frames[name] = obj end
    return obj
end
assert(loadfile("UI/Controls.lua"))("Offhand", addon)
addon.UIControls.CreateFrame = CreateFrame
addon.UIControls.StyleSurface = function() end
addon.UIControls.FitDialog = function() return 1 end
assert(loadfile("Locales/enUS.lua"))("Offhand", addon)
-- Require the shipped Forever manifest to supply each preview dependency
-- in working order, including the bridge which registers the slash command.
local required = {
    "Bridges/Shared/HUDGeometry.lua", "Bridges/Shared/HUDPreview.lua", "Bridges/Shared/HUDProfiles.lua",
    "Bridges/EllesmereUI/Bridge.lua", "Bridges/EllesmereUI/Layout.lua", "Bridges/EllesmereUI/Preview.lua",
    "Bridges/DefaultUIPlusPlus/Bridge.lua", "Bridges/DefaultUIPlusPlus/Layout.lua",
    "Bridges/ElvUI/Editor.lua", "Bridges/ElvUI/Layout.lua",
}
local files = {}
for line in io.lines("Offhand_Forever.toc") do
    local path = line:gsub("\\", "/"):gsub("%s+$", "")
    for _, file in ipairs(required) do
        if file == path then files[#files + 1] = path end
    end
end
assert(#files == #required, "Forever manifest is missing HUD preview modules")
local bridges = dofile("tests/support/core-bridges.lua").Load(addon, files)
local router = addon.HUDTransfer
assert(not router:IsAvailable())
local elv, dpp = addon.API.GetBridgeNamespace("ElvUI").Transfer, addon.API.GetBridgeNamespace("DefaultUIPlusPlus").Transfer
-- An installed but disabled suite never reaches module or geometry inspection.
local message, reason, enabled, loaded = nil, "DISABLED", 2, false
function addon:Print(fmt, ...) message = string.format(fmt, ...) end
C_AddOns.GetAddOnInfo = function(name) return name, name, nil, loaded, reason end
C_AddOns.GetAddOnEnableState = function(name, character)
    assert(name == "DefaultUIPlusPlus" and character == nil)
    return enabled
end
C_AddOns.IsAddOnLoaded = function() return loaded end
local function checkMessage(expected)
    message = nil
    assert(bridges:RunSlashCommand("dpp", "preview"))
    assert(message == string.format(addon.L[expected], "DefaultUI++"), message)
end
checkMessage("ELLESMERE_HUD_ENABLE_MODULE")
reason, enabled = nil, 0
checkMessage("ELLESMERE_HUD_ENABLE_MODULE")
enabled = 2
checkMessage("ELLESMERE_HUD_RELOAD_MODULE")
loaded = true
checkMessage("HUD_PROFILE_UNAVAILABLE")
addon.db.enabled = false
checkMessage("HUD_FAILURE_DISABLED")
addon.db.enabled = true
C_AddOns.GetAddOnInfo = function() return nil end
checkMessage("ELLESMERE_HUD_INSTALL_MODULE")
C_AddOns.GetAddOnInfo, C_AddOns.GetAddOnEnableState, C_AddOns.IsAddOnLoaded = nil, nil, nil
local current = "Original"
local profile = {gridSize = 80, movers = {Other = "keep"}}
local parent = frame(600, 0, 2800, 2560, nil, "ElvUIParent")
local function holder(x, y, relative)
    local mover = frame(x, y, 200, 60, relative)
    mover.visible = false
    return {parent = frame(x, y, 200, 60, mover), mover = mover}
end
local player = holder(400, 1900, parent)
local active = {ElvUF_PlayerMover = player, ElvUF_TargetMover = holder(3000, 550, parent),
    ElvAB_1 = holder(120, 0, UIParent), child = holder(350, 1850, player.parent)}
local distributor, imports, spec = {}, 0, false
local engine = {UIParent = parent, CreatedMovers = active, db = profile, DF = {profile = {gridSize = 64}},
    GetModule = function() return distributor end,
    data = {profile = profile, GetCurrentProfile = function() return current end,
        GetProfiles = function() return {"Original", "Offhand HUD"} end, IsDualSpecEnabled = function() return spec end}}
ElvUI = {engine}
function distributor:GetProfileData(kind, name)
    assert(kind == "profile" and current == name)
    return name, {movers = clone(profile.movers)}
end
function distributor:SetImportedProfile(kind, name, data, force)
    assert(kind == "profile" and name == "Offhand HUD 2" and force == false)
    imports = imports + 1
    current, engine.data.profile, engine.db = name, data, data
end
assert(router:IsAvailable() and router.addon == "ElvUI")
local rows = assert(elv:Preview("fit"))
assert(rows[1].groupCurrent.width == 250 and rows[1].groupProposed.left >= 1440)
assert(rows[1].proposed.left == rows[1].position.x + 600)
assert(rows[2].reason == "ELLESMERE_HUD_KEEP" and rows[3].position)
local bottomLeft = player.mover.GetPoint
function player.mover:GetPoint() return "TOPRIGHT", parent, "TOPRIGHT", -2800, -600 end
local anchored = elv:Preview("fit")[1]
assert(anchored.position.point == "TOPRIGHT" and anchored.position.relPoint == "TOPRIGHT")
assert(anchored.proposed.left == 3400 + anchored.position.x - 200)
player.mover.GetPoint = bottomLeft
active.ElvUF_PetMover = holder(100, 2000, parent)
assert(elv:Preview("fit")[4].position and not elv:Preview("copy")[4].position)
active.ElvUF_PetMover = nil
rows = assert(elv:Preview("copy"))
assert(rows[1].proposed.left == 2400 and rows[1].position.x == 1800)
assert(not rows[2].position and not rows[3].position)
layout = false
local _, _, blocked = elv:Preview("copy")
assert(blocked.block and elv:Preview("fit")[1].position)
layout = true
gamepad = true
assert(elv:Preview("fit")[3].reason == "ELLESMERE_HUD_NATIVE_PAD")
gamepad = false
player.mover.relative = active.child.parent
assert(not elv:Preview("fit")[1].position, "cycle moved")
player.mover.relative = parent
spec = true
assert(not elv:Preview("fit")[1].position)
spec = false
assert(router:ShowPreview())
local dialog = frames.OffhandElvUIPreviewFrame
assert(dialog.plan and dialog.apply.enabled)
local function click() dialog.apply:OnClick() end
dialog.checkboxes[3]:SetChecked(false)
dialog.checkboxes[3]:OnClick()
click()
assert(imports == 0 and dialog.review and dialog.status.text:find("gridSize"))
change = 1
click()
assert(not dialog.review and imports == 0)
click()
profile.movers.Other = "different"
click()
assert(imports == 0 and dialog.review, "changed profile was imported without review")
combat = true
click()
assert(not dialog.plan and not dialog.review and imports == 0)
combat = false
dialog:Hide()
assert(router:ShowPreview())
click()
dialog:Hide()
assert(not dialog.review and imports == 0)
router:ShowPreview()
dialog.checkboxes[3]:SetChecked(false)
dialog.checkboxes[3]:OnClick()
click()
click()
assert(imports == 1 and not profile.movers.ElvUF_PlayerMover and not engine.db.movers.ElvAB_1)
assert(engine.db.movers.Other == "different" and engine.db.movers.ElvUF_PlayerMover:find("ElvUIParent"))
dialog:Hide()
versions.ElvUI = "v16.05"
assert(not router:IsAvailable())
versions.ElvUI = "v16.04"

-- Replay the Forever 74% span with the two bottom-anchored ElvUI movers.
-- The native anchors and saved offsets came from the trial. Dimensions are
-- synthetic: change one input at a time to distinguish reflow from drift.
do
    local priorSource, priorParent, priorMenu = addon.Mainhand.GetHUDTransferSource, UIParent, MicroMenuContainer
    local priorSystem = Enum.EditModeSystem.MicroMenu
    Enum.EditModeSystem.MicroMenu = 13
    local span = {left = 1037.8, bottom = 4.3, right = 2882.9, top = 1042.2,
        width = 1845.1, height = 1037.9, screenWidth = 2882.9, screenHeight = 1845}
    UIParent = frame(0, 0, span.screenWidth, span.screenHeight, nil, "UIParent", .74)
    local menuWidth = 40
    MicroMenuContainer = frame(0, 0, menuWidth, 30, UIParent, nil, .74)
    function MicroMenuContainer:GetWidth() return menuWidth end
    function MicroMenuContainer:GetHeight() return 30 end
    function addon.Mainhand:GetHUDTransferSource()
        return {rect = span, generated = {systems = {
            {system = 1, systemIndex = 1, anchorInfo = {point = "TOPLEFT", relativePoint = "TOPLEFT",
                relativeTo = "UIParent", offsetX = span.left + 4, offsetY = span.top - span.screenHeight - 4}},
            {system = 2, systemIndex = 1, anchorInfo = {point = "BOTTOMRIGHT", relativePoint = "BOTTOMLEFT",
                relativeTo = "MicroMenuContainer", offsetX = -4.5, offsetY = -4}},
            {system = 13, anchorInfo = {point = "BOTTOM", relativePoint = "BOTTOM",
                relativeTo = "UIParent", offsetX = 635.4, offsetY = 10.3}},
        }}}
    end
    local function bottomMover(x, y, w, h)
        local m = frame(span.screenWidth / 2 + x - w / 2, y, w, h, UIParent, nil, .74)
        function m:GetPoint() return "BOTTOM", UIParent, "BOTTOM", x, y end
        return {mover = m, parent = m}
    end
    local qa = {}
    assert(loadfile("tests/support/elvui-copy-probe.lua"))("OffhandQA", qa)
    local function check(playerHeight, barWidth, expectedY, expectedX)
        engine.CreatedMovers = {ElvUF_PlayerMover = bottomMover(-300, 1017, 199.2, playerHeight),
            ElvAB_1 = bottomMover(481, 6, barWidth, 88.6)}
        local snapshot = assert(qa.CaptureElvUICopy(addon.API))
        local p, b = snapshot.ElvUF_PlayerMover, snapshot.ElvAB_1
        assert(p.currentY == 1017 and b.currentX == 481)
        assert(snapshot.scale == .74 and snapshot.menuWidth == menuWidth)
        assert(p.mover.height == playerHeight and b.mover.width == barWidth)
        assert(math.abs(p.unclampedBottom - (span.top - 4 - playerHeight)) < .001)
        assert(math.abs(b.nativeX - (span.screenWidth / 2 + 635.4 - menuWidth / 2 - 4.5)) < .001)
        if expectedY then
            assert(p.x == -300 and p.y == expectedY)
        else
            assert(p.reason == "ELLESMERE_HUD_KEEP")
        end
        if expectedX then
            assert(b.x == expectedX and b.y == 6)
        else
            assert(b.reason == "ELLESMERE_HUD_KEEP")
        end
    end
    combat = true
    local sample, why = qa.CaptureElvUICopy(addon.API)
    assert(not sample and why == "combat")
    combat = false
    check(21.6, 260)
    check(19.6, 260, 1019)
    check(21.6, 240, nil, 491)
    menuWidth = 20
    check(19.6, 260, 1019, 491)

    -- Replay the measured forever-16 mover boxes on the rounded span above.
    -- The menu collapsed to one UI unit. The bar kept its bottom anchor
    -- when its height changed between profile activation and reload.
    menuWidth = 1
    engine.CreatedMovers = {ElvUF_PlayerMover = bottomMover(-248, 296, 198.75, 18.75),
        ElvAB_1 = bottomMover(0, 70, 279, 88.5)}
    local before = assert(qa.CaptureElvUICopy(addon.API))
    local player, bar = before.ElvUF_PlayerMover, before.ElvAB_1
    assert(player.x == -300 and player.y == 1019 and bar.x == 491 and bar.y == 6)
    for _, size in ipairs({{198.75, 87.75}, {199.5, 88.5}}) do
        engine.CreatedMovers = {ElvUF_PlayerMover = bottomMover(player.x, player.y, size[1], 19.5),
            ElvAB_1 = bottomMover(bar.x, bar.y, 279, size[2])}
        local after = assert(qa.CaptureElvUICopy(addon.API))
        assert(after.ElvUF_PlayerMover.reason == "ELLESMERE_HUD_KEEP")
        assert(after.ElvAB_1.reason == "ELLESMERE_HUD_KEEP")
    end
    assert(imports == 1)
    engine.CreatedMovers, addon.Mainhand.GetHUDTransferSource = active, priorSource
    UIParent, MicroMenuContainer, Enum.EditModeSystem.MicroMenu = priorParent, priorMenu, priorSystem
end

local template, role, talent, trying, failed, unsaved = "centered", nil, false, false, false, false
local memory, seq, writes = {}, 0, 0
local original = {schema = {"one"}, addonVersion = "v0.8.2", style = {settings = "original"},
    layout = {other = {x = 5}}, layouts = {centered = {other = {x = 4}}, role_tank = {other = {x = 3}}}}
local selected, data = "Original", original
local function unchanged(v) return v end
C_EncodingUtil = {SerializeCBOR = function(v)
    seq = seq + 1
    memory[tostring(seq)] = clone(v)
    return tostring(seq)
end, DeserializeCBOR = function(v) return clone(memory[v]) end, CompressString = unchanged,
    DecompressString = unchanged, EncodeBase64 = unchanged, DecodeBase64 = unchanged}
local api = {
    Screen = function() return {width = 4000, height = 2560} end,
    Size = function() return {} end, Values = function() return {} end, Revealed = function() return false end,
    On = function() end, Modules = function() return {{key = "unitframes", state = "enabled"}} end,
    Elements = function() return {{key = "unit.player"}, {key = "unit.target"}} end,
    Choice = function() return {layout = template, preset = role} end,
    Profiles = function() return {current = selected, talents = {enabled = talent}} end,
    ProfileName = function() return selected end, FreeProfileName = function() return "Offhand HUD" end,
    Trying = function() return trying end, Unsaved = function() return unsaved end,
    ExportProfile = function(_, opts)
        assert(not opts.size and opts.positions and not next(opts.modules))
        return "DUI1:" .. C_EncodingUtil.SerializeCBOR(data)
    end,
    CheckImport = function() return {positions = 1, skipped = failed and 1 or 0, failed = 0, missing = {}, modules = {}} end,
    ImportProfile = function(_, text, name)
        local payload = memory[text:sub(6)]
        assert(not payload.style and not payload.modules and payload.schema[1] == "one")
        data = clone(original)
        for k, v in pairs(payload) do data[k] = clone(v) end
        writes, selected = writes + 1, name
        return true, name
    end,
}
DefaultUIPlusPlus = {OptionsAPI = function() return api end}
DefaultUIPlusPlusUnitPlayer = frame(400, 3200, 300, 100, UIParent, nil, .5)
DefaultUIPlusPlusUnitTarget = frame(3000, 600, 200, 60)
assert(dpp:Preview("fit")[1].current.width == 150)
trying = true
assert(not dpp:Preview("fit"))
trying, unsaved = false, true
assert(not dpp:Preview("fit"))
unsaved, talent = false, true
assert(not dpp:Preview("fit")[1].position)
talent = false
-- With all visible frames inside Mainhand, Fit has no import. The
-- alternate action must only switch to Copy, never create a profile.
local resumed = 0
addon.Wizard = {OpenHUDSetup = function() resumed = resumed + 1 end}
local oldX, oldY = DefaultUIPlusPlusUnitPlayer.x, DefaultUIPlusPlusUnitPlayer.y
DefaultUIPlusPlusUnitPlayer.x, DefaultUIPlusPlusUnitPlayer.y = 4000, 1200
DefaultUIPlusPlusUnitTarget.visible = false
layout = false
assert(bridges:RunSlashCommand("dpp", "preview"))
dialog = frames.OffhandDefaultUIPlusPlusPreviewFrame
assert(dialog.apply.enabled and dialog.apply.text == addon.L.HUD_PROFILE_COPY)
assert(dialog.status.text:find(addon.L.ELLESMERE_HUD_KEEP, 1, true))
click()
assert(dialog.direction == "copy" and dialog.apply.text == addon.L.HUD_SETUP_RESUME and writes == 0)
assert(dialog.plan.rows[1].reason == "ELLESMERE_HUD_NO_ANCHOR" and dialog.plan.rows[2].reason == "ELLESMERE_HUD_BOUNDS")
assert(not dialog.legend[1].text:find(addon.L.ELLESMERE_HUD_WILL_MOVE, 1, true))
assert(not dialog.checkboxes[1]:IsShown() and not dialog.review)
click()
assert(resumed == 1 and not dialog:IsShown() and writes == 0)
assert(dpp:ShowPreview("copy", function() resumed = resumed + 1 end))
click()
assert(resumed == 2 and not dialog:IsShown(), "wizard callback must resume exactly once")
assert(dpp:ShowPreview("copy"))
layout = true
click()
assert(dialog:IsShown() and not dialog.review and dialog.apply.text == addon.L.ELLESMERE_HUD_REVIEW_IMPORT)
assert(writes == 0 and resumed == 2, "a changed action cannot import or open the wizard")
click()
assert(dialog.review and dialog.confirmation:IsShown() and writes == 0)
dialog:Hide()
DefaultUIPlusPlusUnitPlayer.x, DefaultUIPlusPlusUnitPlayer.y = oldX, oldY
DefaultUIPlusPlusUnitTarget.visible = true
local dismissed, outcome, notice = 0
assert(router:ShowPreview("copy", function(result, message)
    dismissed, outcome, notice = dismissed + 1, result, message
end))
local chooser = frames.OffhandHUDProviderChoice
assert(chooser:IsShown() and chooser.buttons[1].text == "DefaultUI++")
chooser.buttons[1]:OnClick()
dialog = frames.OffhandDefaultUIPlusPlusPreviewFrame
assert(dialog.plan and dialog.direction == "copy" and not dialog.plan.rows[2].position)
assert(dialog.apply.uiPrimary and dialog.apply.recommendationArrow:IsShown())
dialog.checkboxes[1]:SetChecked(false)
dialog.checkboxes[1]:OnClick()
assert(not dialog.apply.enabled and not dialog.apply.uiPrimary and not dialog.apply.recommendationArrow:IsShown())
dialog.checkboxes[1]:SetChecked(true)
dialog.checkboxes[1]:OnClick()
failed = true
click()
assert(not dialog.review)
failed = false
click()
assert(dialog.confirmation:IsShown() and not dialog.selection:IsShown() and writes == 0)
assert(dialog.apply.text == addon.L.HUD_PROFILE_ACTIVATE and dialog.apply.uiPrimary
    and dialog.apply.recommendationArrow:IsShown())
dialog.confirmation.back:OnClick()
assert(dialog.apply.uiPrimary and not dialog.close.uiPrimary and not dialog.next.uiPrimary)
assert(not dialog.review and not dialog.confirmation:IsShown() and dialog.selection:IsShown())
assert(writes == 0 and dialog.apply.text == addon.L.ELLESMERE_HUD_REVIEW_IMPORT)
click()
role = "tank"
click()
assert(writes == 0 and not dialog.review)
click()
click()
assert(writes == 1 and not original.layouts.role_tank["unit.player"])
assert(not dialog:IsShown() and dismissed == 1 and outcome == "applied")
assert(notice == string.format(addon.L.HUD_PROFILE_APPLIED, "Offhand HUD", "Original"))
assert(data.layouts.role_tank["unit.player"].x == 2425 and data.layouts.role_tank.other.x == 3)
assert(data.layouts.centered.other.x == 4 and data.layout.other.x == 5)
dialog:Hide()
assert(dismissed == 1)
template, role, data, selected = "classic", nil, original, "Original"
assert(bridges:RunSlashCommand("dpp", "preview"))
assert(dialog:IsShown() and dialog.direction == "fit" and dialog.plan, "dpp preview must open the setup dialog")
click()
click()
assert(writes == 2 and data.layout["unit.player"] and data.layout.other.x == 5 and data.layouts.role_tank.other.x == 3)
dialog:Hide()
DefaultUIPlusPlusUnitPlayer.x, DefaultUIPlusPlusUnitPlayer.y = 4000, 1200
assert(dpp:ShowPreview("blizzard"))
click()
assert(saved[1].anchor.offsetX == 2075 and not saved[2].anchor and writes == 2)
dialog:Hide()
-- Failed activation must leave the error visible and the wizard unfinished.
selected, data, outcome = "Original", original, nil
local realImport = api.ImportProfile
function api:ImportProfile() return false end
assert(dpp:ShowPreview("copy", function(result) dismissed, outcome = dismissed + 1, result end))
click()
click()
assert(dialog:IsShown() and not dialog.apply.enabled and dismissed == 1)
assert(not dialog.apply.uiPrimary and not dialog.apply.recommendationArrow:IsShown())
assert(dialog.status.text == string.format(addon.L.HUD_PROFILE_FAILED, "Offhand HUD", "Original"))
dialog:Hide()
assert(dismissed == 2 and outcome == nil)
-- Verify the ancestry of the main band, one side bar and the minimap.
function api:Modules() return {{key = "actionbars", state = "enabled"}, {key = "minimap", state = "enabled"}} end
function api:Elements(module)
    if module == "minimap" then return {{key = "minimap"}} end
    return {{key = "bar.main"}, {key = "bar.right1"}}
end
local ghost = false
function api:Values(_, key) return {brought = not ghost or key == "bar.main"} end
local function child(parent, x, y, w, h)
    local f = frame(x, y, w, h, parent)
    function f:GetParent() return parent end
    function f:GetEffectiveAlpha() return 1 end
    return f
end
local band = child(UIParent, 0, 10, 800, 100)
local cap = frame(-90, 10, 90, 100)
cap.IsShown = cap.IsVisible
function band:GetRegions() return cap end
DefaultUIPlusPlusBarMainButton1 = child(child(band, 0, 10, 800, 100))
DefaultUIPlusPlusBarRight1Button1 = child(child(UIParent, 3900, 2000, 40, 450))
local holderFrame = child(UIParent, 3700, 2240, 300, 320)
local seat = child(holderFrame, 3850, 2400, 1, 1)
seat.GetWidth, seat.GetHeight = function() return 1 end, function() return 1 end
function seat:GetPoint() return "CENTER", holderFrame end
Minimap = child(seat, 3750, 2300, 200, 200)
function Minimap:GetPoint() return "CENTER", seat end
rows = assert(dpp:Preview("fit"))
assert(#rows == 3 and rows[1].groupCurrent.width == 890 and rows[1].position.x >= 1530)
assert(rows[2].position.y <= 990 and rows[3].position.y <= 1120 and rows[3].current.height == 320)
-- A scaled 1x1 seat on Forever does not round-trip to exactly one.
function seat:GetWidth() return 1.000109195709229 end
function seat:GetHeight() return .99989 end
assert(#dpp:Preview("fit") == 3)
function seat:GetWidth() return 1.01 end
assert(#dpp:Preview("fit") == 2)
function seat:GetWidth() return 1 end
function seat:GetHeight() return 2 end
assert(#dpp:Preview("fit") == 2)
function seat:GetHeight() return 1 end
ghost = true
function Minimap:GetPoint() return "TOP", UIParent end
assert(#dpp:Preview("fit") == 1)
gamepad = true
assert(not dpp:Preview("fit")[1].position)
-- Forever's stock main bar sits to the left of the micro menu. Reproduce
-- the spanned QA layout with an independent DPP band and one stacked row.
ghost, gamepad = false, false
Enum.EditModeSystem.MicroMenu = 3
Enum.EditModeActionBarSystemIndices = {MainBar = 1, Bar2 = 2, Bar3 = 3, RightBar1 = 4}
function api:Elements() return {{key = "bar.main"}, {key = "bar.bottomleft"},
    {key = "bar.bottomright"}, {key = "bar.right1"}} end
MicroMenuContainer = frame(0, 0, 300, 60)
function MicroMenuContainer:GetWidth() return 300 end
function MicroMenuContainer:GetHeight() return 60 end
local function bar(index, x, y)
    return {system = 2, systemIndex = index, anchorInfo = {point = "BOTTOM", relativeTo = "UIParent",
        relativePoint = "BOTTOMLEFT", offsetX = x, offsetY = y}}
end
local menu = bar(nil, 2764.5, 14)
menu.system, menu.anchorInfo.point = 3, "BOTTOMLEFT"
local main = bar(1, -4.5, -4)
main.anchorInfo.point, main.anchorInfo.relativeTo = "BOTTOMRIGHT", "MicroMenuContainer"
local second, third, side = bar(2, 2360, 125), bar(3, 2980, 125), bar(4, 3940, 450)
local source = {layoutName = "Mainhand", systems = {main, second, third, side, menu}}
local defaults = {[second] = true, [third] = true}
function addon.Mainhand:GetHUDTransferSource()
    return {generated = source, transferLayout = source, transferDefaults = defaults, rect = rect, controller = gamepad}
end
band.x, cap.x = 1960, 1870
local stacked = child(UIParent, 2060, 125, 600, 52)
DefaultUIPlusPlusBarBottomleftButton1 = child(stacked)
rows = assert(dpp:Preview("copy"))
assert(rows[1].position.x + 400 == 2720 and rows[1].position.y == 10 and rows[1].groupProposed.left == 2230)
assert(rows[2].position.x + 300 == 2720 and rows[2].position.y == 125)
assert(rows[3].position.x == 3920 and rows[3].position.y == 450)
assert(not dpp:Preview("fit")[1].position)
function UIParent:GetHeight() return 2560 end
function GetPhysicalScreenSize() return 5000, 3200 end
band.x, cap.x, stacked.x = 2320.39, 2230.39, 2419.61
rows = assert(dpp:Preview("copy"))
assert(not rows[1].position and not rows[2].position, "ignore subpixel rounding in a repeat copy")
-- Centered in the reporter's Offhand HUD profile inherited the native
-- menu's vertical inset. Copy docks the whole default stack. Fit leaves
-- an already contained manual placement alone.
do
    local prior = template
    template = "centered"
    rect.bottom, rect.top = 5, 1445
    menu.anchorInfo.offsetY, second.anchorInfo.offsetY = 31.7, 101.923
    band.y, cap.y, stacked.y = 27.7, 27.7, 101.923
    assert(not dpp:Preview("fit")[1].position)
    rows = assert(dpp:Preview("copy"))
    assert(math.abs(rows[1].position.y - 5) < .001 and math.abs(rows[1].groupProposed.bottom - rect.bottom) < .001)
    assert(math.abs(rows[2].position.y - 79.223) < .001)
    assert(rows[3].position.y == 450)
    band.y, cap.y, stacked.y = 5, 5, 79.223
    rows = assert(dpp:Preview("copy"))
    assert(not rows[1].position and not rows[2].position, "repeated docking must be stable")
    cap.y = 3
    rows = assert(dpp:Preview("copy"))
    assert(rows[1].position.y == 7 and rows[1].groupProposed.bottom == rect.bottom)
    defaults[second] = nil
    assert(dpp:Preview("copy")[2].position.y == 101.923, "custom secondary anchor")
    main.anchorInfo.offsetY = 8
    assert(dpp:Preview("copy")[1].position.y == 39.7, "custom main anchor")
    defaults[second], main.anchorInfo.offsetY = true, -4
    template, rect.bottom, rect.top = prior, 0, 1440
    menu.anchorInfo.offsetY, second.anchorInfo.offsetY = 14, 125
    band.y, cap.y, stacked.y = 10, 10, 125
end
-- Reopen an already fitted profile from Step 6. Both explicit exits must
-- return once without invoking the importer, even with hidden unit frames.
do
    local sideFrame = DefaultUIPlusPlusBarRight1Button1:GetParent()
    local beforeX, beforeY = sideFrame.x, sideFrame.y
    sideFrame.x, sideFrame.y = 3920, 450
    local oldModules, oldElements = api.Modules, api.Elements
    local oldSelected = selected
    selected = "Offhand HUD 3"
    function api:Modules()
        return {{key = "unitframes", state = "enabled"}, {key = "actionbars", state = "enabled"}}
    end
    function api:Elements(module)
        if module == "unitframes" then return {{key = "unit.target"}, {key = "unit.focus"}} end
        return oldElements(self, module)
    end
    DefaultUIPlusPlusUnitTarget.visible = false
    -- A player's DPP setup predates Offhand. Its bar deliberately differs
    -- from the Blizzard anchor, and two units are currently hidden.
    local priorChoice, priorVersion = api.Choice, versions.ElvUI
    assert(not router:GetWizardFit() and not router.name, "multiple providers must require a choice")
    versions.ElvUI = nil
    assert(router.name == "DefaultUI++")
    assert(dpp.labels.ELLESMERE_HUD_MODULE_GUIDANCE == "HUD_PROFILE_UNAVAILABLE")
    api.Choice = function() return {layout = "side", label = "Side"} end
    sideFrame.x = 3800
    local fit = assert(router:GetWizardFit())
    assert(fit.summary:find("Side") and fit.summary:find(selected, 1, true)
        and fit.summary:find("3 of 5") and fit.summary:find("2 unavailable"))
    assert(dpp:Preview("copy")[5].position and writes == 2)
    local kept
    assert(router:ShowPreview("copy", function(v) kept = v end, true))
    assert(dialog.direction == "fit" and dialog.apply.text == addon.L.ONBOARD_CONTINUE_SETUP)
    assert(dialog.subtitle.text:find("Side") and dialog.subtitle.text:find(selected, 1, true))
    click()
    assert(kept == "current" and writes == 2 and selected == "Offhand HUD 3")
    sideFrame.x = 900
    assert(not router:GetWizardFit(), "a frame in the workspace needs review")
    assert(router:ShowPreview("copy", function() end, true))
    assert(dialog.direction == "fit" and dialog.plan.rows[5].position and not dialog.plan.rows[3].position)
    dialog:Hide()
    sideFrame.x = 3800
    trying = true
    assert(not router:GetWizardFit())
    trying, talent = false, true
    assert(not router:GetWizardFit())
    talent, gamepad = false, true
    assert(not router:GetWizardFit())
    gamepad = false
    api.Choice = priorChoice
    assert(router:GetWizardFit().signature ~= fit.signature)
    versions.ElvUI = priorVersion
    sideFrame.x = 3920
    local calls, result, message = 0
    local function resume(outcome, text)
        calls, result, message = calls + 1, outcome, text
    end
    assert(dpp:ShowPreview("copy", resume))
    assert(dialog.apply.enabled and dialog.apply.text == addon.L.ONBOARD_CONTINUE_SETUP)
    dialog.close:OnClick()
    assert(not dialog:IsShown() and calls == 1 and result == "current")
    assert(message:find(selected, 1, true) and message:find("3 / 5", 1, true) and writes == 2)
    assert(dpp:ShowPreview("copy", resume))
    click()
    assert(not dialog:IsShown() and calls == 2 and result == "current" and writes == 2)
    assert(dpp:ShowPreview("copy", resume))
    sideFrame.x = 3800
    dialog.close:OnClick()
    assert(calls == 3 and not result, "a stale preview cannot confirm the current profile")
    assert(dpp:ShowPreview("copy", resume))
    dialog.close:OnClick()
    assert(calls == 4 and not result, "closing with proposed moves must still cancel")
    sideFrame.x = 3920
    assert(dpp:ShowPreview("copy"))
    assert(not dialog.apply.enabled, "standalone preview must not offer wizard completion")
    dialog.close:OnClick()
    assert(calls == 4 and writes == 2)
    sideFrame.x, sideFrame.y = beforeX, beforeY
    api.Modules, api.Elements, selected = oldModules, oldElements, oldSelected
    DefaultUIPlusPlusUnitTarget.visible = true
end
band.x, cap.x, stacked.x = 1960, 1870, 2060
DefaultUIPlusPlusBarBottomrightButton1 = child(child(UIParent, 2600, 125, 600, 52))
rows = assert(dpp:Preview("copy"))
assert(rows[2].position.x == 2110 and rows[3].position.x == 2730, "center the pair with its gap")
third.anchorInfo.offsetY = 190
assert(dpp:Preview("copy")[3].position.x == 2420)
defaults[third] = nil
assert(dpp:Preview("copy")[3].position.x == 2680, "preserve a custom bottom bar")
rect.left, rect.right = 0, 2560
menu.anchorInfo.offsetX = 1324.5
assert(dpp:Preview("copy")[1].position.x == 880, "mirror the workspace")
main.anchorInfo = bar(1, 1050, 35).anchorInfo
assert(dpp:Preview("copy")[1].position.x == 650, "preserve a custom main anchor")
gamepad = true
assert(not dpp:Preview("copy")[1].position)
-- A stock reinstall may retain the exact same TOC version as the QA trial.
-- Exercise the real preview and review gates on both sides of that change.
do
    gamepad, template, role, data, selected = false, "centered", nil, clone(original), "Original"
    versions.ElvUI = nil
    rect.isSpanned = true
    rect.left, rect.right = 1440, 4000
    function addon.Mainhand:GetHUDTransferSource() return {rect = rect} end
    function GetPhysicalScreenSize() return 4000, 2560 end
    function UIParent:GetHeight() return rect.screenHeight end
    local screen = api.Screen
    -- Mainhand ends 1114 physical pixels below the canvas top. The
    -- minimap has a measured holder, while the anonymous info strip
    -- should use a size-independent TOP anchor in an explicit Fit.
    do
        local modules, elements = api.Modules, api.Elements
        function api:Modules()
            return {{key = "minimap", state = "enabled"}, {key = "infobar", state = "enabled"}}
        end
        function api:Elements(module)
            if module == "minimap" then return {{key = "minimap"}} end
            return {{key = "info.top", label = "Info Bar"}}
        end
        function Minimap:GetPoint() return "CENTER", seat end
        rect.bottom, rect.top = 6, 1446
        for _, v in ipairs({"v0.8.2", "v0.8.4", "v0.8.5"}) do
            versions.DefaultUIPlusPlus, data.addonVersion = v, v
            for _, left in ipairs({0, 1440}) do
                rect.left, rect.right = left, left + 2560
                local fit = assert(dpp:Preview("fit"))
                assert(#fit == 2 and fit[1].map.key == "minimap")
                assert(fit[1].position.x == rect.right - 300 and fit[1].position.y == 1126)
                local strip = fit[2].position
                assert(fit[2].map.displayLabel:find("estimated") and strip.point == "TOP")
                assert(strip.x == left + 1280 and strip.y == 1446 and strip.relPoint == "BOTTOMLEFT")
                data.layouts.centered["info.top"] = strip
                assert(#dpp:Preview("fit") == 1, "respect the saved top strip")
                data.layouts.centered["info.top"] = nil
            end
        end
        -- Fractional UI units on the 4000 x 2560 span. Subtracting the
        -- source after adding the destination used to overshoot the top.
        local physical = clone(rect)
        for k, v in pairs(rect) do
            if type(v) == "number" then rect[k] = v * (16 / 21) end
        end
        local top = dpp:Preview("fit")[2]
        assert(top.position and top.position.y == rect.top and top.position.point == "TOP",
            "the estimated info strip must fit exactly on a fractional Mainhand edge")
        for k, v in pairs(physical) do rect[k] = v end
        versions.DefaultUIPlusPlus_InfoBar = "v0.8.4"
        assert(not dpp:Preview("fit"), "mixed package versions")
        versions.DefaultUIPlusPlus_InfoBar = nil
        data.addonVersion = "v0.8.4"
        assert(not dpp:Preview("fit"), "export must match the running core")
        versions.DefaultUIPlusPlus, data.addonVersion = "v0.8.2", "v0.8.2"
        rect.bottom, rect.top = 0, 1440
        api.Modules, api.Elements = modules, elements
    end
    function api:Modules()
        return {{key = "unitframes", state = "enabled"}, {key = "actionbars", state = "enabled"},
            {key = "statusbars", state = "enabled"}}
    end
    function api:Elements(module)
        if module == "unitframes" then return {{key = "unit.player"}, {key = "unit.target"}} end
        if module == "statusbars" then return {{key = "status.loose", label = "XP"}} end
        return {{key = "bar.main"}, {key = "bar.bottomleft"}, {key = "bar.stance", label = "Forms"}}
    end
    function api:Values() return {} end
    local function place(input)
        DefaultUIPlusPlusUnitPlayer = frame(unpack(input["unit.player"]))
        DefaultUIPlusPlusUnitTarget = frame(unpack(input["unit.target"]))
        local mainBand = child(UIParent, unpack(input["bar.main"]))
        function mainBand:GetRegions() end
        DefaultUIPlusPlusBarMainButton1 = child(child(mainBand, unpack(input["bar.main"])))
        DefaultUIPlusPlusBarBottomleftButton1 = child(child(UIParent, unpack(input["bar.bottomleft"])))
        DefaultUIPlusPlusBarStanceButton1 = child(child(UIParent, unpack(input["bar.stance"])))
    end
    place({["unit.player"] = {1550, 400, 232, 80}, ["unit.target"] = {2218, 400, 232, 80},
        ["bar.main"] = {1744, 0, 512, 53}, ["bar.bottomleft"] = {1751, 90, 498, 36},
        ["bar.stance"] = {1900, 130, 200, 30}})
    rows = assert(dpp:Preview("fit"))
    assert(rows[1].position.x == 2270 and rows[2].position.x == 2938)
    assert(rows[3].position.x == 2464 and rows[5].position.y == 134 and not router:GetWizardFit())
    do
        local previous = addon.Mainhand.GetHUDTransferSource
        local native = clone(source)
        native.systems[1].anchorInfo = {point = "BOTTOMRIGHT", relativePoint = "BOTTOMLEFT",
            relativeTo = "MicroMenuContainer", offsetX = -4.5, offsetY = -4}
        native.systems[5].anchorInfo.offsetX = 2764.5
        native.systems[5].anchorInfo.offsetY, native.systems[2].anchorInfo.offsetY = 31.7, 101.9231
        function addon.Mainhand:GetHUDTransferSource(fit)
            if fit then return {rect = rect} end
            return {rect = rect, generated = native, transferLayout = native, transferDefaults = {[native.systems[2]] = true}}
        end
        local bucket = data.layouts.centered
        local function pos(x, y)
            return {zone = "Screen", point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = x, y = y}
        end
        bucket["bar.main"], bucket["bar.bottomleft"] = pos(2464, 27.70000076), pos(2471, 101.9230995)
        local main = DefaultUIPlusPlusBarMainButton1:GetParent():GetParent()
        local upper = DefaultUIPlusPlusBarBottomleftButton1:GetParent()
        main.x, main.y, upper.x, upper.y = 2464, 28, 2471, 102
        assert(not dpp:Preview("fit")[3].position, "a user's own Centered profile stays put")
        selected = "Offhand HUD 3"
        rect.bottom, rect.top = 5, 1445
        local proposal = assert(dpp:Preview("fit"))
        assert(proposal[3].position.y == 5 and proposal[4].position.y == 79)
        assert(proposal[3].position.x == 2464 and proposal[4].position.x == 2471)
        assert(bucket["bar.main"].y > 27, "preview must leave the original profile alone")
        local withSource = addon.Mainhand.GetHUDTransferSource
        local orphan = clone(native)
        orphan.systems[2].anchorInfo = {point="BOTTOM", relativePoint="TOP", relativeTo="MainActionBar",
            offsetX=22, offsetY=50}
        function addon.Mainhand:GetHUDTransferSource(fit)
            if fit then return {rect=rect} end
            return {rect=rect, generated=orphan, generatedActive=true}
        end
        local restored = assert(dpp:Preview("fit"))
        assert(restored[3].position.y == 5 and restored[4].position.y == 79,
            "a lost source at login must not reinstate the old menu gap")
        bucket["bar.bottomleft"].x = 2490
        assert(not dpp:Preview("fit")[3].position, "keep manually shifted rows")
        bucket["bar.bottomleft"].x = 2471
        bucket["bar.bottomleft"].y = 115
        assert(not dpp:Preview("fit")[3].position, "respect a customized stack")
        addon.Mainhand.GetHUDTransferSource = withSource
        bucket["bar.bottomleft"].y, bucket["bar.main"].y = 79, 5
        main.y, upper.y = 5, 79
        assert(not dpp:Preview("fit")[3].position, "do not move the fitted profile again")
        main.y = 5 - .000001
        assert(dpp:Preview("fit")[3].reason == "ELLESMERE_HUD_KEEP",
            "a rounded edge must not propose a second profile")
        main.y = 4
        assert(dpp:Preview("fit")[3].position, "a full pixel outside Mainhand still needs fitting")
        addon.Mainhand.GetHUDTransferSource = previous
        selected, rect.bottom, rect.top = "Original", 0, 1440
        bucket["bar.main"], bucket["bar.bottomleft"] = nil, nil
        main.x, main.y, upper.x, upper.y = 1744, 0, 1751, 90
    end
    assert(not data.layouts.centered["unit.player"])
    do
        local originalModules, originalElements, originalChoice = api.Modules, api.Elements, api.Choice
        local function zoneFrame(f, zone, point, rel, x, y)
            local ox, oy = f.x - x, f.y - y
            function f:GetPoint() return point, zone, rel, self.x - ox, self.y - oy end
            function f:SetPoint(pt, parent, rp, tx, ty)
                assert(not combat and pt == point and parent == zone and rel == rp)
                self.x, self.y = ox + tx, oy + ty
            end
        end
        local screen = child(UIParent, 0, 0, 4000, 2560)
        local bandZone = child(UIParent, 1488, 0, 1024, 53)
        local lower = DefaultUIPlusPlusBarMainButton1:GetParent():GetParent()
        local grid = child(UIParent, 1900, 155, 200, 100)
        DefaultUIPlusPlusGroupRaid1 = child(grid, 0, 0, 100, 100)
        zoneFrame(grid, screen, "BOTTOM", "BOTTOM", 0, 155)
        zoneFrame(lower, bandZone, "BOTTOM", "BOTTOM", 0, 0)
        zoneFrame(DefaultUIPlusPlusUnitPlayer, screen, "TOPLEFT", "BOTTOMLEFT", 1550, 480)
        function api:Modules()
            local list = originalModules(self)
            list[#list+1] = {key="groupframes", state="enabled"}
            return list
        end
        function api:Elements(module)
            if module == "groupframes" then return {{key="group.raid",label="Raid"}} end
            return originalElements(self,module)
        end
        versions.DefaultUIPlusPlus, data.addonVersion = "v0.8.5", "v0.8.5"
        rect.bottom, rect.top = 6, 1446
        function api:Choice() return {layout="classic", trying={layout="centered"}} end
        local target = DefaultUIPlusPlusUnitTarget
        local priorRelative = target.relative
        target.visible, target.relative = false, screen
        function target:SetPoint(point, parent, rel, tx, ty)
            assert(point == "BOTTOMLEFT" and parent == screen and rel == point)
            self.x, self.y = tx, ty
        end
        local before = clone(data)
        for i=1,3 do
            assert(dpp:RefreshPreset(false))
            assert(lower.x == 2464 and lower.y == 6 and grid.x == 2620 and grid.y == 161)
            assert(DefaultUIPlusPlusUnitPlayer.x == 2270 and DefaultUIPlusPlusUnitPlayer.y == 406)
        end
        api.Choice = originalChoice
        local projectedRows = assert(dpp:Preview("fit"))
        assert(projectedRows[3].position.x == 2464 and projectedRows[3].position.y == 6)
        assert(projectedRows[6].position.point == "BOTTOM" and projectedRows[6].position.x == 2720)
        local action = bridges:Get("DefaultUIPlusPlus"):GetHUDLayoutActions()[1]
        assert(action.preview == dpp and not action.editor)
        action.onPrimary()
        assert(dialog:IsShown() and dialog.direction == "fit" and dialog.apply.uiPrimary)
        assert(dialog.subtitle.text == selected .. " · " .. dialog.plan.context.state.label)
        local function center(marker)
            return marker.point[4] * 2560 / 200
        end
        assert(center(dialog.before.markers[3]) == 2720 and center(dialog.after.markers[3]) == 2720)
        assert(center(dialog.before.markers[6]) == 2720 and center(dialog.after.markers[6]) == 2720)
        dialog.checkboxes[3]:SetChecked(false)
        dialog.checkboxes[3]:OnClick()
        assert(center(dialog.after.markers[3]) == 2720 and lower.x == 2464)
        dialog:Hide()
        assert(bridges:RunSlashCommand("dpp") and dialog:IsShown() and dialog.direction == "fit")
        dialog:Hide()
        combat = true
        rect.isSpanned = false
        assert(not dpp:RefreshPreset(false) and lower.x == 2464)
        combat = false
        assert(dpp:RefreshPreset(false) and lower.x == 1744 and lower.y == 0 and grid.x == 1900)
        rect.isSpanned = true
        assert(dpp:RefreshPreset(false))
        grid.x = 999
        assert(dpp:RefreshPreset(true) and grid.x == 999 and lower.x == 1744)
        -- A saved group anchor can be identical to the temporary projection.
        -- Exercise the refresh after import without recreating the frames.
        local priorImport, priorCheck = api.ImportProfile, api.CheckImport
        function api:ImportProfile(text, name)
            data.layouts = clone(memory[text:sub(6)].layouts)
            selected = name
            return true, name
        end
        function api:CheckImport()
            return {positions = 1, skipped = 0, failed = 0, missing = {}, modules = {}}
        end
        for _, name in ipairs({"bottom", "side", "compact", "role_tank", "role_healer", "role_damage"}) do
            role = name:match("^role_(.+)")
            template = role and "centered" or name
            data, selected = clone(before), "Original"
            local side = name == "side"
            grid.x, grid.y = side and 1400 or 302, side and 1692 or 850
            if side then zoneFrame(grid, screen, "TOPRIGHT", "BOTTOMLEFT", 1600, 1792)
            else zoneFrame(grid, screen, "BOTTOMLEFT", "BOTTOMLEFT", 302, 850) end
            assert(dpp:RefreshPreset(false))
            local x, y = side and 2120 or 1742, side and 914 or 856
            assert(grid.x == x and grid.y == y, name .. " projection")
            local fit, _, context = dpp:Preview("fit")
            local raid
            for _, row in ipairs(fit) do if row.map.key == "group.raid" then raid = row end end
            assert(raid and raid.position and raid.position.x == x + (side and 200 or 0))
            local job = assert(dpp:Prepare(context.state, {raid}))
            assert(job.apply() and data.layouts[name]["group.raid"])
            assert(dpp:RefreshPreset(false) and grid.x == x and grid.y == y, name .. " saved grid restored")
            assert(dpp:RefreshPreset(true) and grid.x == x and grid.y == y and lower.x == 1744)
        end
        data, selected, template, role = before, "Original", "centered", nil
        api.ImportProfile, api.CheckImport = priorImport, priorCheck
        -- A solo character can have a measured, hidden pet header on
        -- DPP's short bottom band. Only accept a centered bottom zone.
        local header = child(UIParent, 1040, 50, 488, 39)
        header.visible = false
        DefaultUIPlusPlusBarPetButton1 = child(header)
        zoneFrame(header, bandZone, "BOTTOMRIGHT", "BOTTOM", -472, 50)
        function api:Elements(module)
            local list = originalElements(self, module)
            if module == "actionbars" then list[#list+1] = {key="bar.pet", label="Pet Bar"} end
            return list
        end
        local function petRow()
            for _, row in ipairs(dpp:Preview("fit")) do
                if row.map.key == "bar.pet" then return row end
            end
        end
        local pet = petRow()
        assert(pet and pet.position and pet.position.x == 1760, "hidden pet on bottom band")
        bandZone.x = bandZone.x + 20
        assert(not petRow(), "unrecognized pet zone")
        bandZone.x = bandZone.x - 20
        DefaultUIPlusPlusBarPetButton1 = nil
        target.visible, target.relative = true, priorRelative
        target.SetPoint = nil
        assert(data.layouts.centered["bar.main"] == before.layouts.centered["bar.main"])
        DefaultUIPlusPlusGroupRaid1 = nil
        versions.DefaultUIPlusPlus, data.addonVersion = "v0.8.2", "v0.8.2"
        rect.bottom, rect.top = 0, 1440
        api.Modules, api.Elements = originalModules, originalElements
    end
    data.layouts.centered["unit.player"] = clone(rows[1].position)
    assert(not dpp:Preview("fit")[1].position, "preserve a saved in-bounds unit")
    api.Screen = function() return {width = 2560, height = 1440} end
    assert(router:GetWizardFit(), "do not reapply offsets to a Mainhand-aware DPP")
    api.Screen = function() return {width = 123, height = 321} end
    assert(not dpp:Preview("fit"))
    api.Screen = screen
    versions.DefaultUIPlusPlus_UnitFrames = "v0.8.3"
    assert(not dpp:Preview("fit"))
    versions.DefaultUIPlusPlus_UnitFrames = nil
    versions.DefaultUIPlusPlus = "v0.8.3"
    assert(not router:IsAvailable() and router:ManualHelp() == "DPP_HUD_MANUAL")
    assert(bridges:RunSlashCommand("dpp", "preview") and message:find("/dpp move", 1, true))
    versions.DefaultUIPlusPlus = "v0.8.2"
    api.Screen = true
    assert(not router:IsAvailable() and not dpp:Preview("fit"))
    api.Screen = screen
    template = "compact"
    rows = assert(dpp:Preview("fit"))
    assert(rows[6].position.point == "BOTTOM" and rows[6].position.x == 2720)
    assert(rows[5].position.y >= rows[6].position.y + 26)
    local checks = 0
    function api:CheckImport()
        checks = checks + 1
        return {positions = 6, skipped = 0, failed = 0, missing = {}, modules = {}}
    end
    assert(dpp:ShowPreview("fit"))
    click()
    assert(dialog.review and checks == 1)
    versions.DefaultUIPlusPlus = "v0.8.3"
    click()
    assert(not dialog.review and not dialog.plan and checks == 1 and writes == 2)
    dialog:Hide()
    versions.DefaultUIPlusPlus = "v0.8.2"
    api.ImportProfile = realImport
    assert(dpp:ShowPreview("fit"))
    click()
    assert(dialog.review and writes == 2)
    click()
    assert(writes == 3 and selected == "Offhand HUD")
    for _, row in ipairs(rows) do
        local pos = assert(data.layouts.compact[row.map.key])
        assert(pos.x == row.position.x and pos.y == row.position.y and pos.point == row.position.point)
    end
    assert(not original.layouts.compact and data.layouts.centered["unit.player"])
    dialog:Hide()
    data, selected = clone(original), "Original"
    data.addonVersion = "v0.8.3"
    assert(not dpp:Preview("fit"))
    data = clone(original)
    -- A Move Frames outline is not a visible unit. Exercise the actual
    -- registered frame's bounds and recheck visibility before activation.
    template = "centered"
    local target = DefaultUIPlusPlusUnitTarget
    local zone = child(UIParent, 0, 0, 4000, 2560)
    target.visible, target.relative = false, zone
    assert(dpp:Preview("fit")[2].position.x == 2938)
    assert(dpp:Preview("fit")[2].map.displayLabel:find("hidden"))
    assert(not dpp:Preview("copy")[2].current)
    api.Screen = function() return {width = 2560, height = 1440} end
    assert(not dpp:Preview("fit")[2].current)
    api.Screen = screen
    data.layouts.centered["unit.target"] = {zone = "Screen", x = target.x, y = target.y}
    assert(dpp:Preview("fit")[2].reason == "ELLESMERE_HUD_KEEP")
    data = clone(original)
    zone.x = 150
    assert(not dpp:Preview("fit")[2].current)
    zone.x = 0
    target.GetNumPoints = function() return 2 end
    assert(not dpp:Preview("fit")[2].current)
    target.GetNumPoints = function() return 1 end
    target.IsForbidden = function() return true end
    assert(not dpp:Preview("fit")[2].current)
    target.IsForbidden = nil
    local getPoint = target.GetPoint
    target.GetPoint = function() return "TOPLEFT", zone, "TOPLEFT", 0, 0 end
    assert(not dpp:Preview("fit")[2].current, "stale hidden rectangle")
    target.GetPoint = getPoint
    function api:CheckImport()
        return {positions = 5, skipped = 0, failed = 0, missing = {}, modules = {}}
    end
    assert(dpp:ShowPreview("fit"))
    click()
    assert(dialog.review)
    target.visible = true
    click()
    assert(writes == 3 and not dialog.review, "unit appeared during review")
    assert(not dpp:Preview("fit")[2].map.displayLabel)
    dialog:Hide()

    -- Portrait workspace -> two 2560 x 1440 landscapes. Reproduce both
    -- the previous fit and the mixed coordinates left by a second Fit
    -- (some rows stayed inside the left display, others were compressed).
    do
        local oldRect, modules, elements = clone(rect), api.Modules, api.Elements
        local oldImport, oldPhysical = api.CheckImport, GetPhysicalScreenSize
        local oldPlayer, oldTarget = DefaultUIPlusPlusUnitPlayer, DefaultUIPlusPlusUnitTarget
        local oldVersion = versions.DefaultUIPlusPlus
        versions.DefaultUIPlusPlus = "v0.8.5"
        function GetPhysicalScreenSize() return 5120, 1440 end
        function api:Screen() return {width=5120, height=1440, aspect="32:9"} end
        function api:Modules()
            local list = modules(self)
            for _, k in ipairs({"infobar", "groupframes", "minimap", "damagemeter", "tooltips"}) do
                list[#list+1] = {key=k, state="enabled"}
            end
            return list
        end
        function api:Elements(module)
            if module == "infobar" then return {{key="info.top", label="Info Bar"}} end
            if module == "groupframes" then return {{key="group.raid",label="Raid"}} end
            if module == "minimap" then return {{key="minimap"}} end
            if module == "damagemeter" then return {{key="meter.window",label="Meter"}} end
            if module == "tooltips" then return {{key="tooltip",label="Tooltip"}} end
            local list = elements(self, module)
            if module == "actionbars" then
                for _, key in ipairs({"bar.right1", "bar.right2", "bar.micro", "bar.bags"}) do
                    list[#list+1] = {key=key, label=key}
                end
            end
            return list
        end
        local width, height = 2560/1.21875, 1440/1.21875
        rect.bottom, rect.top, rect.height = 0, height, height
        rect.width, rect.screenWidth, rect.screenHeight = width, 2*width, height
        local zone = child(UIParent, 0, 0, width*2, height)
        local column = child(UIParent, width/2, 0, width, height)
        local function anchor(f, parent, point, rel, dx, dy)
            local ox, oy = f.x-dx, f.y-dy
            function f:GetPoint() return point, parent, rel, self.x-ox, self.y-oy end
            function f:SetPoint(pt, p, rp, x, y)
                assert(pt == point and p == parent and rp == rel)
                self.x, self.y = ox+x, oy+y
            end
            return f
        end
        local function corner(y)
            local f = child(UIParent, 1.5*width-244, y, 240, 36)
            return anchor(f, column, "BOTTOMRIGHT", "BOTTOMRIGHT", -4, y)
        end
        local micro, bags = corner(4), corner(44)
        local function holder(parent,w,h,x,y)
            local f = anchor(child(UIParent,1.5*width-4-w,y,w,h),parent,"BOTTOMRIGHT","BOTTOMRIGHT",x,y)
            function f:IsForbidden() return false end
            f.IsMouseEnabled, f.IsProtected = f.IsForbidden, f.IsForbidden
            function f:GetFrameStrata() return "MEDIUM" end
            function f:GetWidth() return w end
            function f:GetHeight() return h end
            function f:GetNumChildren() return self.window and 1 or 0 end
            function f:GetChildren() return self.window end
            return f
        end
        function zone:GetWidth() return width*2 end
        local tip = holder(zone,250,150,-width/2-4,84)
        local meter = holder(column,237,195,-4,82)
        meter.window = child(meter)
        function meter.window:IsForbidden() return false end
        function meter.window:GetNumPoints() return 2 end
        function meter.window:GetScript() return self.GetPoint end
        function meter.window:GetPoint(i)
            local p = i==1 and "BOTTOMLEFT" or "BOTTOMRIGHT"
            return p,meter,p
        end
        function UIParent:GetChildren() return meter,tip end
        DefaultUIPlusPlusBarMicroButton1, DefaultUIPlusPlusBarBagsButton1 = child(micro), child(bags)
        local function pos(x,y,point)
            return {zone="Screen", point=point or "BOTTOMLEFT", relPoint="BOTTOMLEFT", x=x, y=y}
        end
        local function loadFrames(t)
            local function root(key, w, h)
                local p = t[key]
                local f = child(UIParent, p.x, p.y, w, h)
                return anchor(f, zone, p.point, p.relPoint, p.x, p.y)
            end
            DefaultUIPlusPlusUnitPlayer = root("unit.player",203,70)
            DefaultUIPlusPlusUnitTarget = root("unit.target",203,70)
            local main = root("bar.main",512,53)
            function main:GetRegions() end
            DefaultUIPlusPlusBarMainButton1 = child(child(main,main.x,main.y,512,53))
            DefaultUIPlusPlusBarBottomleftButton1 = child(root("bar.bottomleft",498,36))
            DefaultUIPlusPlusBarStanceButton1 = child(root("bar.stance",104,30))
            DefaultUIPlusPlusBarRight1Button1 = child(root("bar.right1",36,530))
            DefaultUIPlusPlusBarRight2Button1 = child(root("bar.right2",36,530))
            local grid = t["group.raid"]
            local container = child(UIParent,grid.x-58,grid.y,116,85)
            DefaultUIPlusPlusGroupRaid1 = child(anchor(container,zone,"BOTTOM","BOTTOMLEFT",grid.x,grid.y))
            local holder = root("minimap",210,190)
            local parent = child(holder,0,0,1,1)
            function parent:GetPoint() return "CENTER",holder end
            function parent:GetWidth() return 1 end
            parent.GetHeight = parent.GetWidth
            Minimap = child(parent,0,0,150,150)
            function Minimap:GetPoint() return "CENTER",parent end
            return main, container
        end
        local function near(a,b) assert(math.abs(a-b)<1, a.." vs "..b) end
        for _, compressed in ipairs({false,true}) do
            selected, data = "Offhand HUD 3", clone(original)
            data.addonVersion = versions.DefaultUIPlusPlus
            local t = {
                ["unit.player"]=pos(1546.67,254.57), ["unit.target"]=pos(compressed and 1147.64 or 2418.29,254.57),
                ["bar.main"]=pos(compressed and 783.116 or 1816.38,4.57),
                ["bar.bottomleft"]=pos(compressed and 789.705 or 1824.76,77.71),
                ["bar.stance"]=pos(compressed and 984.81 or 2020.57,121.9),
                ["bar.right1"]=pos(compressed and 1488.97 or 3004,192),
                ["bar.right2"]=pos(compressed and 1467.82 or 2961.33,192),
                ["minimap"]=pos(compressed and 1335.45 or 2819.05,906.67),
                ["group.raid"]=pos(compressed and 1038.37 or 2072.29,159,"BOTTOM"),
                ["info.top"]=pos(2072.38,1101.71,"TOP"),
            }
            data.layouts.centered = t
            local main, grid = loadFrames(t)
            for _, left in ipairs({0,width,0,width}) do
                rect.left, rect.right = left, left+width
                local mid = left+width/2
                assert(dpp:RefreshPreset(false))
                near(main.x+256,mid)
                near(grid.x+58,mid)
                near(micro.x+244,rect.right)
                near(meter.x+237,rect.right-244)
                assert(tip.x+250 <= rect.right-4 and tip.x > mid+300)
                assert(tip.y > meter.y+195)
                near(bags.x+244,rect.right)
                near(DefaultUIPlusPlusUnitPlayer.x,mid-525.71)
                near(DefaultUIPlusPlusUnitTarget.x,mid+345.91)
                local fit, _, context = dpp:Preview("fit")
                local byKey = {}
                for _, row in ipairs(fit) do byKey[row.map.key] = assert(row.position,row.map.key) end
                near(byKey["bar.right1"].x,rect.right-44)
                near(byKey["bar.right2"].x,rect.right-86.67)
                near(byKey["bar.stance"].x+52,mid)
                near(byKey["minimap"].x,rect.right-228.57)
                near(byKey["group.raid"].x,mid)
                near(byKey["info.top"].x,mid)
                near(byKey["info.top"].y,height)
                near(byKey["meter.window"].x,rect.right-244)
                assert(not byKey["bar.micro"] and not byKey["bar.bags"])
                assert(dpp:RefreshPreset(true))
                near(main.x,t["bar.main"].x)
                near(micro.x+244,1.5*width)
            end
            selected = "Personal"
            assert(dpp:RefreshPreset(false))
            near(main.x,t["bar.main"].x)
            selected = "Offhand HUD 3"
        end
        local priorChoice = api.Choice
        for _, name in ipairs({"classic","centered","bottom","side","focused","compact","role_damage","role_healer","role_tank"}) do
            function api:Choice() return {layout="centered",trying={layout=name}} end
            for i=1,2 do
                assert(dpp:RefreshPreset(false))
                local above = name=="bottom" or name=="role_tank" or name=="role_healer"
                near(meter.x+237,rect.right-(above and 4 or 244))
                near(meter.y,above and 81 or 4)
                assert(tip.x+250 <= rect.right-4 and tip.x > rect.right-500)
            end
            assert(dpp:RefreshPreset(true))
            near(meter.x+237,1.5*width-4)
            near(tip.x+250,1.5*width-4)
        end
        -- Bottom's full-height meter reaches the side bars in this solve.
        -- The stored profile target and live preview must clear them equally.
        local rightBar = DefaultUIPlusPlusBarRight2Button1:GetParent()
        local oldLeft, oldBottom = rightBar.x, rightBar.y
        rightBar.x, rightBar.y = rect.right-86, 230
        function api:Choice() return {layout="bottom"} end
        assert(dpp:RefreshPreset(false))
        near(meter.x+237,rect.right-92)
        near(tip.x+250,rect.right-92)
        local measured
        for _, row in ipairs(dpp:Preview("fit")) do
            if row.map.key=="meter.window" then measured=row end
        end
        assert(measured and measured.position and measured.frame==meter)
        near(measured.position.x,meter.x+237)
        near(measured.position.y,meter.y)
        assert(dpp:RefreshPreset(true))
        rightBar.x, rightBar.y = oldLeft, oldBottom
        local priorBottom = data.layouts.bottom
        data.layouts.bottom = {tooltip=pos(100,200), ["meter.window"]=pos(100,100)}
        assert(dpp:RefreshPreset(false))
        near(meter.x+237,1.5*width-4)
        near(tip.x+250,1.5*width-4)
        data.layouts.bottom = priorBottom
        function UIParent:GetChildren() error("too many children") end
        assert(dpp:RefreshPreset(false) and dpp:RefreshPreset(true))
        api.Choice, UIParent.GetChildren = priorChoice, nil
        -- A Blizzard copy can move the main band first. A following
        -- containment-only Fit leaves the two DPP-only rows offset.
        local t = data.layouts.centered
        local copied = clone(t)
        copied["bar.main"] = pos(1.5*width-256,0)
        copied["bar.bottomleft"] = pos(1.5*width-249,73)
        for _, inset in ipairs({8, 5}) do
            copied["bar.right1"] = pos(2*width-36-inset,230)
            copied["bar.stance"] = pos(2580,122)
            copied["group.raid"] = pos(2700,159,"BOTTOM")
            data.layouts.centered = copied
            local _, grid = loadFrames(copied)
            assert(dpp:RefreshPreset(false))
            near(grid.x+58,1.5*width)
            near(DefaultUIPlusPlusBarStanceButton1:GetParent().x+52,1.5*width)
            assert(dpp:RefreshPreset(true))
        end
        data.layouts.centered = t
        loadFrames(t)
        local fit, _, context = dpp:Preview("fit")
        function api:CheckImport() return {positions=#fit,skipped=0,failed=0,missing={},modules={}} end
        assert(assert(dpp:Prepare(context.state,fit)).apply())
        local imported = data.layouts.centered
        loadFrames(imported)
        for _,row in ipairs(assert(dpp:Preview("fit"))) do
            assert(not row.position, "repeat import "..row.map.key)
        end
        imported["unit.player"].x = 650
        loadFrames(imported)
        rect.left, rect.right = 0,width
        assert(dpp:RefreshPreset(false))
        near(DefaultUIPlusPlusUnitPlayer.x,650)
        near(DefaultUIPlusPlusUnitTarget.x,width/2+345.91)
        near(DefaultUIPlusPlusBarRight2Button1:GetParent().x,width-86.67)
        assert(dpp:RefreshPreset(true))
        api.Screen, api.Modules, api.Elements, api.CheckImport = screen, modules, elements, oldImport
        GetPhysicalScreenSize, versions.DefaultUIPlusPlus = oldPhysical, oldVersion
        selected, data = "Original", clone(original)
        DefaultUIPlusPlusUnitPlayer, DefaultUIPlusPlusUnitTarget = oldPlayer, oldTarget
        for k,v in pairs(oldRect) do rect[k]=v end
    end

    local solve = arg and arg[1] == "--stock" and assert(loadfile("scripts/dpp-mainhand-qa/stock.lua"))(arg[2])
    if solve then
        versions.DefaultUIPlusPlus = "v" .. arg[3]
        data.addonVersion = versions.DefaultUIPlusPlus
        local function near(a, b) assert(math.abs(a - b) < .01, template .. " " .. a .. " vs " .. b) end
        local elements = api.Elements
        local units = {"Target", "Focus", "Pet", "Targettarget", "Focustarget"}
        function api:Elements(module)
            if module ~= "unitframes" then return elements(self, module) end
            local list = {{key = "unit.player"}}
            for _, unit in ipairs(units) do list[#list + 1] = {key = "unit." .. unit:lower(), label = unit} end
            return list
        end
        for _, span in ipairs({{4000, 2560, 6}, {5120, 1440, 0}}) do
            local sw, sh, bottom = unpack(span)
            function GetPhysicalScreenSize() return sw, sh end
            function api:Screen() return {width = sw, height = sh, aspect = sw == 5120 and "32:9" or "16:10"} end
            local names = {"classic", "centered", "bottom", "side", "focused", "compact"}
            if arg[3] == "0.8.5" then
                for _, key in ipairs({"role_healer", "role_damage", "role_tank"}) do names[#names+1] = key end
            end
            for _, px in ipairs({1, 1.21875}) do
                for _, x in ipairs({0, sw - 2560}) do
                    rect.left, rect.right, rect.bottom, rect.top = x/px, (x+2560)/px, bottom/px, (bottom+1440)/px
                    rect.width, rect.height = 2560/px, 1440/px
                    rect.screenWidth, rect.screenHeight = sw/px, sh/px
                    for _, name in ipairs(names) do
                        template = name
                        local expected = solve(name, 2560, 1440, px)
                        local input, anchors = solve(name, sw, sh, px)
                        place(input)
                        local column = anchors["unit.player"].zone
                        DefaultUIPlusPlusUnitPlayer.relative = child(UIParent, column.left, column.bottom,
                            column.right - column.left, column.top - column.bottom)
                        for _, unit in ipairs(units) do
                            local key, scale = "unit." .. unit:lower(), .9
                            local a, b = assert(anchors[key], name .. " " .. key), input[key]
                            local z = a.zone
                            local parent = child(UIParent, z.left, z.bottom, z.right - z.left, z.top - z.bottom)
                            local f = frame(b[1]/scale, b[2]/scale, b[3]/scale, b[4]/scale, parent, nil, scale)
                            f.visible = false
                            function f:GetPoint() return a.point, parent, a.relative, a.x/scale, a.y/scale end
                            _G["DefaultUIPlusPlusUnit" .. unit] = f
                        end
                        rows = assert(dpp:Preview("fit"))
                        assert(#rows == (name == "compact" and 10 or 9))
                        for i, row in ipairs(rows) do
                            local b = row.proposed or row.current
                            assert(b.left >= rect.left - .01 and b.bottom >= rect.bottom - .01)
                            assert(b.left + b.width <= rect.right + .01 and b.bottom + b.height <= rect.top + .01)
                            local unit = row.map.system == "UnitFrame"
                            if unit and i > 1 then assert(row.map.displayLabel:find("hidden")) end
                            if row.map.key == "bar.main" then near(b.left + b.width / 2, (x + 1280) / px) end
                            -- Bottom's independent solve can slide around a simulated
                            -- chat obstacle. Offhand preserves the stock row instead.
                            if unit and (name == "bottom" or name == "role_tank"
                                or (name == "role_healer" and sh ~= 1440)) then
                                local b0 = input[row.map.key]
                                near(b.left - b0[1], (x - (sw - 2560) / 2) / px)
                                near(b.bottom - b0[2], rect.bottom)
                            elseif unit or row.map.number then
                                local ref = expected[row.map.key]
                                near(b.left, ref[1] + rect.left)
                                near(b.bottom, ref[2] + rect.bottom)
                            end
                        end
                        if name == "compact" then
                            assert(rows[6].proposed.bottom >= rows[10].proposed.bottom + 26)
                        end
                    end
                end
            end
        end
        print("PASS: stock DPP " .. arg[3] .. " solver and Offhand preview, portrait and dual landscape, two sides, two scales")
    end
end
print("PASS: suite preview, verified activation, stale review, inactive fallback and DPP bar centering")
