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
-- The chooser probes uninstalled and disabled providers too. This probe
-- must not create a spurious missing-method warning in the Help report.
assert(not DefaultUIPlusPlus and not dpp:Ready())
assert(not addon.AddonResilience:Inspect().findings["DefaultUIPlusPlus missing method"])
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
-- Stock Move Frames calls SetFilter to rebuild cached drag rectangles from
-- the active profile. The fixture records that synchronous read, not an edit.
local function moverSession(check)
    local ns = addon.API.GetBridgeNamespace(dpp.id)
    local oldLib, oldSV, extra = LibStub, DefaultUIPlusPlusDB, ns.GetMoverExtras
    local before, count = clone(data), writes
    local sv = {profiles = {[selected] = data}}
    local db = {sv = sv, profiles = sv.profiles, profile = data, keys = {profile = selected}}
    local m = {db = db, calls = 0, selected = 2}
    local L, buttons = {}, {}
    local function no() return false end
    local function yes() return true end
    local function unnamed() end
    local function kind(t) return function() return t end end
    local group = {GetObjectType = kind("Frame"), IsForbidden = no,
        GetNumChildren = function() return 5 end, GetChildren = function() return unpack(buttons) end}
    for i, label in ipairs({"All", "Units", "Bars", "Group", "Other"}) do
        L["MOVER_"..label:upper()] = label
        local back = {GetObjectType = kind("Texture"), IsShown = function() return i == m.selected or i == 4 end,
            GetAtlas = function() return i == m.selected and "Options_List_Active" or "Options_List_Hover" end}
        local text = {GetObjectType = kind("FontString"), GetText = kind(label)}
        local function draw()
            assert(not combat and m.selected == i)
            if db.profile == data then return end
            local active = api:Choice()
            local bucket = active.preset and "role_"..active.preset or active.layout
            assert(sv.profiles[selected] == data and db.profile ~= data)
            if bucket == "classic" then
                assert(db.profile.layout ~= data.layout)
                m.cache = clone(db.profile.layout)
            else
                assert(db.profile.layouts ~= data.layouts)
                m.cache = clone(db.profile.layouts[bucket])
            end
            assert(not dpp:RefreshPreset(true), "no recursion while reading transient placements")
            m.calls = m.calls + 1
            if m.fail then error("simulated redraw failure") end
        end
        buttons[i] = {IsProtected = no, IsForbidden = no, IsVisible = yes, GetName = unnamed,
            GetObjectType = kind("Button"), GetRegions = function() return back, text end,
            GetScript = function() return draw end,
            HookScript = function(self, _, hook) assert(not self.hook); self.hook = hook end}
    end
    DefaultUIPlusPlusDB = sv
    LibStub = {GetLibrary = function(_, library)
        if library == "AceDB-3.0" then return {db_registry = {[db] = true}} end
        if library == "AceLocale-3.0" then return {GetLocale = function() return L end} end
    end}
    ns.MoverToolbar = {IsVisible = yes, GetChildren = function() return group end}
    ns.GetMoverExtras = function()
        return {["cast.player"] = {zone="Screen",point="BOTTOMLEFT",relPoint="BOTTOMLEFT",x=2500,y=400}}
    end
    check(m, buttons)
    assert(db.profile == data and sv.profiles[selected] == data and writes == count)
    assert(addon.API.GetBridgeNamespace("HUD").Same(before, data), "mover must leave the profile intact")
    ns.MoverToolbar, ns.GetMoverExtras = nil, extra
    LibStub, DefaultUIPlusPlusDB = oldLib, oldSV
end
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
        for _, v in ipairs({"v0.8.2", "v0.8.4", "v0.8.5", "v0.8.7", "v0.8.8"}) do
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
        -- 0.8.5 core elements hang their Blizzard frame on a plain
        -- holder. The native frame must never receive placement writes.
        local function checkHeld()
            local elements, children = api.Elements, UIParent.GetChildren
            local raid, head, loot, roll = RaidWarningFrame, TalkingHeadFrame, LootFrame, GroupLootFrame1
            local registered = {"hud.raidwarning", "hud.talkinghead", "hud.lootframe", "loot.rolls"}
            function api:Elements(module)
                if module ~= "core" then return elements(self, module) end
                local rows = {}
                for _, key in ipairs(registered) do rows[#rows+1] = {key=key,label=key} end
                return rows
            end
            local function testHolder(x,y,w,h,p,dx,dy)
                local f = child(UIParent,x,y,w,h)
                zoneFrame(f,screen,p,p,dx,dy)
                function f:GetSize() return w,h end
                function f:GetObjectType() return "Frame" end
                function f:IsForbidden() return false end
                function f:IsProtected() return self.protected or false end
                return f
            end
            local function native(f, p)
                local n = child(UIParent,0,0,1,1)
                function n:IsForbidden() return false end
                function n:IsProtected() return false end
                function n:GetPoint() return p,f,p,self.offset or 0,0 end
                function n:SetPoint() error("Blizzard frames are read only") end
                return n
            end
            local warning = testHolder(1600,2278,800,100,"TOP",0,-182)
            local speaker = testHolder(1715,380,570,155,"BOTTOM",0,380)
            local bag = testHolder(16,2154,220,290,"TOPLEFT",16,-116)
            local function rolls(dx,dy)
                return testHolder(2000+dx-138.5,dy,277,67,"BOTTOM",dx,dy)
            end
            local prize, duplicate = rolls(0,152)
            function UIParent:GetChildren() return prize,duplicate end
            RaidWarningFrame, TalkingHeadFrame, LootFrame = native(warning,"TOP"),native(speaker,"BOTTOM"),native(bag,"TOPLEFT")
            warning.visible, speaker.visible = false,false
            -- All Forever cards selected. No importable suite rows remain,
            -- but DPP core still holds the warning, speaker and loot.
            local modules = api.Modules
            function api:Modules() return {} end
            assert(not dpp:Inspect("fit") and not dpp:Inspect("copy"))
            assert(dpp:RefreshPreset(false) and warning.x==2320 and speaker.x==2435 and bag.x==1456)
            api.Modules = modules
            for i=1,2 do
                assert(dpp:RefreshPreset(false))
                assert(warning.x==2320 and warning.y==1164 and not warning.visible)
                assert(speaker.x==2435 and speaker.y==386 and bag.x==1456 and bag.y==1040)
                assert(prize.x==2581.5 and prize.y==158)
            end
            moverSession(function(m)
                assert(dpp:RefreshPreset(true) and m.calls==1)
                assert(m.cache["hud.raidwarning"].x==warning.x and m.cache["hud.raidwarning"].y==warning.y)
                assert(m.cache["loot.rolls"].x==prize.x)
            end)
            for _, row in ipairs(assert(dpp:Preview("fit"))) do
                assert(not row.map.key:match("^hud%.") and row.map.key~="loot.rolls", "runtime only")
            end
            duplicate = rolls(0,152)
            assert(dpp:RefreshPreset(false) and prize.x==1861.5 and duplicate.x==1861.5)
            GroupLootFrame1 = native(prize,"CENTER")
            assert(dpp:RefreshPreset(false) and prize.x==2581.5 and duplicate.x==1861.5)
            assert(dpp:RefreshPreset(true) and warning.x==1600 and speaker.x==1715 and bag.x==16 and prize.x==1861.5)
            GroupLootFrame1, duplicate = nil,nil
            role, prize = "healer", rolls(462,212)
            assert(dpp:RefreshPreset(false) and prize.x==3043.5 and prize.y==218, "translate even if inside")
            assert(dpp:RefreshPreset(true) and prize.x==2323.5)
            role = nil
            speaker.protected, RaidWarningFrame.offset = true,1
            data.layouts.centered["hud.lootframe"] = {zone="Screen",point="TOPLEFT",relPoint="TOPLEFT",x=16,y=-116}
            assert(dpp:RefreshPreset(false) and warning.x==1600 and bag.x==16 and speaker.x==1715)
            data.layouts.centered["hud.lootframe"] = nil
            speaker.protected, RaidWarningFrame.offset = false,0
            local secret = issecretvalue
            function issecretvalue(value) return value=="TOP" end
            speaker.x = speaker.x+60
            registered[3] = nil
            assert(dpp:RefreshPreset(false) and warning.x==1600 and speaker.x==1775 and bag.x==16)
            issecretvalue = secret
            api.Elements, UIParent.GetChildren = elements,children
            RaidWarningFrame, TalkingHeadFrame, LootFrame, GroupLootFrame1 = raid,head,loot,roll
        end
        checkHeld()
        moverSession(function(m, buttons)
            assert(dpp:RefreshPreset(true) and m.calls == 1)
            assert(m.cache["unit.player"].x == DefaultUIPlusPlusUnitPlayer.x and m.cache["unit.player"].x == 2270)
            assert(m.cache["bar.main"].x == lower.x and m.cache["group.raid"].x == grid.x + 100)
            assert(m.cache["cast.player"].x == 2500 and m.db.profile == data)
            m.selected = 3
            buttons[3].hook()
            assert(m.calls == 2 and m.db.profile == data, "user filter refresh")
            local oldMouse = IsMouseButtonDown
            IsMouseButtonDown = function(button) return button == "LeftButton" end
            assert(not dpp:RefreshPreset(true) and m.calls == 2, "wait until the native drag finishes")
            IsMouseButtonDown = oldMouse
            -- The native drop writes to the real profile. An Undo removes
            -- this custom placement again, restoring the temporary fit.
            local player = DefaultUIPlusPlusUnitPlayer
            data.layouts.centered["unit.player"] = clone(m.cache["unit.player"])
            dpp:StoredPosition("unit.player")
            assert(dpp:RefreshPreset(true) and player.x == 2270, "an exact drop remains a user placement")
            player.x = 2310
            data.layouts.centered["unit.player"] = {zone="Screen",point="BOTTOMLEFT",relPoint="BOTTOMLEFT",x=2310,y=406}
            assert(dpp:RefreshPreset(true) and player.x == 2310 and m.cache["unit.player"].x == player.x)
            data.layouts.centered["unit.player"] = nil
            player.x, player.y = 1550, 400
            assert(dpp:RefreshPreset(true) and player.x == 2270 and m.cache["unit.player"].x == player.x)
            combat = true
            assert(not dpp:RefreshPreset(true) and m.calls == 5)
            combat = false
            m.db.keys.profile = "different"
            assert(dpp:RefreshPreset(true) and m.calls == 5 and player.x == 1550)
            m.db.keys.profile = selected
            local safe = buttons[5].IsProtected
            buttons[5].IsProtected = function() return true end
            assert(dpp:RefreshPreset(true) and m.calls == 5 and player.x == 1550)
            buttons[5].IsProtected = safe
            assert(dpp:RefreshPreset(true) and m.calls == 6 and player.x == 2270)
        end)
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
                moverSession(function(m)
                    assert(dpp:RefreshPreset(true) and m.calls == 1)
                    near(m.cache["meter.window"].x,meter.x+237)
                    near(m.cache["tooltip"].x,tip.x)
                    near(m.cache["group.raid"].x,grid.x+58)
                    near(m.cache["unit.player"].x,DefaultUIPlusPlusUnitPlayer.x)
                    near(m.cache["bar.main"].x,main.x)
                end)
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
        do
            local strip = holder(zone,600,18,0,0)
            strip.x, strip.y = width-300,height-18
            anchor(strip,zone,"TOP","TOP",0,0)
            function strip:GetFrameStrata() return "BACKGROUND" end
            function strip:IsProtected() return true end
            function strip:CanChangeProtectedState() return self.allowed end
            function strip:GetScript() return self.GetPoint end
            strip.window = holder(strip,600,18,0,0)
            strip.window.window = holder(strip.window,600,18,0,0)
            function strip.window:GetNumPoints() return 2 end
            local children = UIParent.GetChildren
            function UIParent:GetChildren() return strip end
            function api:Choice() return {layout="centered",trying={layout="classic"}} end
            assert(dpp:RefreshPreset(false))
            near(strip.x+300,width)
            strip.allowed = true
            assert(dpp:RefreshPreset(false))
            near(strip.x+300,rect.left+width/2)
            assert(dpp:RefreshPreset(true))
            near(strip.x+300,width)
            UIParent.GetChildren, api.Choice = children, priorChoice
        end
        do
            local stable = api.Modules
            local key = "chat"
            function api:Modules()
                local list = stable(self)
                list[#list+1] = {key=key, state="pendingReload"}
                return list
            end
            assert(not dpp:Inspect("fit"), "do not import before a module reload")
            assert(dpp:RefreshPreset(false))
            near(micro.x+244,rect.right)
            assert(tip.x > rect.right-500)
            key = "actionbars"
            assert(not dpp:Inspect("fit",true))
            assert(dpp:RefreshPreset(false))
            near(micro.x+244,1.5*width)
            api.Modules = stable
        end
        for _, name in ipairs({"classic","centered","bottom","side","focused","compact","role_damage","role_healer","role_tank"}) do
            local preset = name:match("^role_(.+)$")
            local choice = {layout=preset and "centered" or name, preset=preset}
            function api:Choice() return {layout="centered",trying=choice} end
            local getRect, getHeight = meter.GetRect, meter.GetHeight
            if name == "role_tank" then
                function meter:GetRect() return self.x,self.y,237,135 end
                function meter:GetHeight() return 135 end
            end
            for i=1,2 do
                assert(dpp:RefreshPreset(false))
                local above = name=="bottom" or name=="role_tank" or name=="role_healer"
                near(meter.x+237,rect.right-(above and 4 or 244))
                near(meter.y,above and 81 or 4)
                assert(tip.x+250 <= rect.right-4 and tip.x > rect.right-500)
                if name == "role_tank" then
                    -- Actual tooltip bottom after the provider's -77 offset.
                    assert(tip.y - 77 > meter.y + 75)
                end
            end
            function api:Choice() return choice end
            moverSession(function(m)
                assert(dpp:RefreshPreset(true) and m.calls == 1, name)
                near(m.cache["meter.window"].x,meter.x+237)
                near(m.cache["meter.window"].y,meter.y)
                near(m.cache["tooltip"].x,tip.x)
                near(m.cache["tooltip"].y,tip.y)
            end)
            meter.GetRect, meter.GetHeight = getRect, getHeight
            assert(dpp:RefreshPreset(true))
            near(meter.x+237,1.5*width-4)
            near(tip.x+250,1.5*width-4)
        end
        -- Compact's loose XP element is an unnamed holder with two slots.
        do
            local children = UIParent.GetChildren
            local xp = holder(zone,1024,18,0,4)
            xp.x = width-512
            local short = child(UIParent,width-512,0,1024,83)
            anchor(xp,short,"BOTTOM","BOTTOM",0,4)
            local function slot(under)
                local f = holder(xp,1024,9,0,0)
                function f:IsMouseEnabled() return true end
                function f:GetScript() return self.GetPoint end
                function f:GetPoint() return "BOTTOMLEFT",under,"BOTTOMLEFT" end
                return f
            end
            local lower = slot(xp)
            local upper = slot(lower)
            function xp:GetNumChildren() return 2 end
            function xp:GetChildren() return lower,upper end
            function xp:GetScript() return self.GetPoint end
            function UIParent:GetChildren() return meter,tip,xp end
            function api:Choice() return {layout="compact"} end
            moverSession(function(m)
                assert(dpp:RefreshPreset(true) and m.calls == 1)
                near(m.cache["status.loose"].x,rect.left+width/2)
                near(xp.x+512,m.cache["status.loose"].x)
                function upper:IsMouseEnabled() return false end
                assert(dpp:RefreshPreset(true) and m.calls == 2)
                assert(not m.cache["status.loose"], "never use an estimate for a native handle")
                near(xp.x+512,width)
            end)
            UIParent.GetChildren = children
        end
        -- Classic 0.8.5 uses the same 1024-wide Band zone for distinct
        -- header anchors. Both share its shift, leaving the meter free.
        do
            local oldMain = DefaultUIPlusPlusBarMainButton1
            local short = child(UIParent,width-512,0,1024,53)
            local main = anchor(child(UIParent,width-512,0,1024,53),short,"BOTTOM","BOTTOM",0,0)
            function main:GetRegions() end
            DefaultUIPlusPlusBarMainButton1 = child(child(main,main.x,main.y,1024,53))
            local menu = anchor(child(UIParent,width+40,2,237,37),short,"BOTTOMLEFT","BOTTOMLEFT",552,2)
            local bagsInBand = anchor(child(UIParent,width+281,1,225,39),short,"BOTTOMRIGHT","BOTTOMRIGHT",-6,1)
            -- The band follows the main header before the next refresh.
            function menu:GetRect() return self.x+main.x-(width-512),self.y,237,37 end
            function bagsInBand:GetRect() return self.x+main.x-(width-512),self.y,225,39 end
            DefaultUIPlusPlusBarMicroButton1,DefaultUIPlusPlusBarBagsButton1 = child(menu),child(bagsInBand)
            function api:Choice() return {layout="classic"} end
            moverSession(function(m)
                for _, moving in ipairs({false,true,true,false}) do
                    assert(dpp:RefreshPreset(moving))
                    near(menu:GetRect(),main.x+552)
                    near(bagsInBand:GetRect()+225,main.x+1018)
                    near(meter.x+237,rect.right-4)
                    if moving then near(m.cache["bar.micro"].x,menu:GetRect()) end
                end
            end)
            assert(dpp:RefreshPreset(true))
            near(menu.x,width+40)
            near(bagsInBand.x,width+281)
            DefaultUIPlusPlusBarMicroButton1, DefaultUIPlusPlusBarBagsButton1 = child(micro), child(bags)
            DefaultUIPlusPlusBarMainButton1 = oldMain
        end
        -- Damage's raid grid and target of target grow into each other
        -- even when only the grid is visible outside Edit Mode.
        do
            local oldElements, oldToT, oldRaid = api.Elements, DefaultUIPlusPlusUnitTargettarget, DefaultUIPlusPlusGroupRaid1
            function api:Elements(module)
                local list = oldElements(self,module)
                if module == "unitframes" then list[#list+1] = {key="unit.targettarget",label="Target of Target"} end
                return list
            end
            function api:Choice() return {layout="centered",trying={preset="damage"}} end
            local g = anchor(child(UIParent,780,184,575,161),zone,"BOTTOMLEFT","BOTTOMLEFT",780,184)
            DefaultUIPlusPlusGroupRaid1 = child(g)
            local tx = width/2+1340
            DefaultUIPlusPlusUnitTargettarget = anchor(child(UIParent,tx,299,96,46),zone,"BOTTOMLEFT","BOTTOMLEFT",tx,299)
            DefaultUIPlusPlusUnitTargettarget.visible = false
            assert(dpp:RefreshPreset(false))
            near(g.x,rect.left+780)
            near(g.y+161,295)
            assert(not DefaultUIPlusPlusUnitTargettarget.visible)
            near(DefaultUIPlusPlusUnitTargettarget.x,rect.left+1340)
            assert(dpp:RefreshPreset(true))
            near(DefaultUIPlusPlusUnitTargettarget.x,tx)
            near(g.x,780)
            near(g.y,184)
            for _, preset in ipairs({"damage","healer"}) do
                function api:Choice() return {layout="centered",preset=preset,changed=false} end
                local grid = anchor(child(UIParent,777,184,286,246),zone,"BOTTOMLEFT","BOTTOMLEFT",777,184)
                DefaultUIPlusPlusGroupRaid1 = child(grid)
                moverSession(function(m)
                    assert(dpp:RefreshPreset(true))
                    near(grid.x,rect.left+230)
                    near(grid.y+246,rect.top-8)
                    near(m.cache["group.raid"].y,rect.top-8)
                end)
                assert(dpp:RefreshPreset(true))
                near(grid.x,777)
            end
            api.Elements, DefaultUIPlusPlusUnitTargettarget, DefaultUIPlusPlusGroupRaid1 = oldElements, oldToT, oldRaid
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
        -- Restored 2560 x 1369, from the 5120 x 1440 profiles. DPP's
        -- stock tooltip read y=3px (Classic/Compact) or y=96px (others).
        -- Its 250x150 slot must clear even the empty part of a DPS mover.
        local function restoredCorners()
            local previous, profile = data, selected
            local screen, physical = api.Screen, GetPhysicalScreenSize
            local wm, hm = 2560*1200/1369, 1200
            local single = child(UIParent,0,0,wm,hm)
            function single:GetWidth() return wm end
            function GetPhysicalScreenSize() return 2560,1369 end
            function api:Screen() return {width=2560,height=1369,aspect="16:9"} end
            rect.isSpanned, rect.left, rect.right, rect.width, rect.screenWidth = false,0,wm,wm,wm
            rect.top, rect.height, rect.screenHeight = hm,hm,hm
            local history = addon.API.GetBridgeStorage(dpp.id).imports
            selected, data = "Offhand HUD 123", clone(original)
            data.addonVersion = versions.DefaultUIPlusPlus
            local buttons = {DefaultUIPlusPlusBarMicroButton1, DefaultUIPlusPlusBarBagsButton1}
            local function menu(y)
                return anchor(child(UIParent,wm-241,y,237,39),single,"BOTTOMRIGHT","BOTTOMRIGHT",-4,y)
            end
            local lower, upper = menu(0),menu(42)
            DefaultUIPlusPlusBarMicroButton1, DefaultUIPlusPlusBarBagsButton1 = child(lower), child(upper)
            for _, name in ipairs({"centered","classic","bottom","side","focused","compact","role_tank","role_healer","role_damage"}) do
                function api:Choice() return {layout=name, preset=name:match("^role_(.+)$")} end
                local mirror = name=="bottom" or name=="role_tank" or name=="role_healer"
                local dedicated = name=="compact" or name=="focused"
                local y = (name=="classic" or name=="compact") and 3 or 84
                local h = name=="role_tank" and 135 or 195
                local t = holder(single,250,150,-4,y)
                t.x = wm-254
                anchor(t,single,"BOTTOMRIGHT","BOTTOMRIGHT",-4,y)
                local x = dedicated and wm-323 or 2*width-(mirror and 4 or 241)
                local d = holder(single,237,h,0,4)
                d.x, d.window, d.visible = x-237,child(d),name~="compact"
                d.window.IsForbidden = meter.window.IsForbidden
                d.window.GetNumPoints, d.window.GetScript = meter.window.GetNumPoints,meter.window.GetScript
                anchor(d,single,"BOTTOMRIGHT","BOTTOMLEFT",x,4)
                function d.window:GetPoint(i)
                    local p = i==1 and "BOTTOMLEFT" or "BOTTOMRIGHT"
                    return p,d,p
                end
                function UIParent:GetChildren() return d,t end
                local entries = {}
                history[selected] = {[name]=entries}
                local places = {}
                if name=="classic" then data.layout=places else data.layouts[name]=places end
                local function recovered(key,p)
                    places[key] = p
                    entries[key] = {position=clone(p),rect={left=width,bottom=0,width=width,height=height}}
                end
                recovered("unit.player",pos(width+200,200))
                if not dedicated then recovered("meter.window",pos(x,4,"BOTTOMRIGHT")) end
                for i=1,2 do
                    assert(dpp:RefreshPreset(false))
                    assert(t.y >= upper.y+39 and t.y >= lower.y+39, name.." tooltip over menu")
                    if mirror then assert(d.y >= upper.y+39, name.." stale meter height") end
                    if d.x+237 > t.x then
                        assert(t.y > d.y+h, name.." tooltip over DPS handle")
                        assert(t.y-77 > d.y+76, name.." visible tooltip over drawn DPS")
                    end
                end
                moverSession(function(m)
                    assert(dpp:RefreshPreset(true) and m.calls == 1)
                    near(m.cache.tooltip.x,t.x)
                    near(m.cache.tooltip.y,t.y)
                    if not dedicated then
                        near(m.cache["meter.window"].x,d.x+237)
                        near(m.cache["meter.window"].y,d.y)
                    end
                end)
                assert(dpp:RefreshPreset(true))
                near(t.y,y)
                near(d.x,x-237)
                places.tooltip, places["meter.window"] = pos(17,18),pos(123,22,"BOTTOMRIGHT")
                assert(dpp:RefreshPreset(false))
                near(t.y,y)
                near(d.y,4)
                assert(dpp:RefreshPreset(true))
            end
            history[selected] = nil
            selected, data = profile, previous
            rect.isSpanned, rect.left, rect.right, rect.width, rect.screenWidth = true,width,2*width,width,2*width
            rect.top, rect.height, rect.screenHeight = height,height,height
            DefaultUIPlusPlusBarMicroButton1, DefaultUIPlusPlusBarBagsButton1 = unpack(buttons)
            api.Screen, GetPhysicalScreenSize = screen,physical
        end
        restoredCorners()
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
        -- Restore Window leaves a fitted copy active. Only our original,
        -- still-matching rows may be temporarily translated on one screen.
        local oldScreen = api.Screen
        function api:Screen() return {width=2560, height=1440, aspect="16:9"} end
        function GetPhysicalScreenSize() return 2560,1440 end
        rect.screenWidth, rect.isSpanned = width, false
        local fitted = loadFrames(imported)
        -- The saved span is still active when the single window is restored.
        -- A hidden unit can appear in Blizzard Edit Mode or via its unit watch
        -- before another layout event. Use the newly resized DPP Screen zone.
        local target, savedTarget = DefaultUIPlusPlusUnitTarget, imported["unit.target"]
        local single = child(UIParent,0,0,width,height)
        anchor(target,single,"BOTTOMLEFT","BOTTOMLEFT",target.x,target.y)
        target.visible = false
        assert(target.x > width)
        combat = true
        assert(not dpp:RefreshPreset(false) and target.x == savedTarget.x)
        combat = false
        single.x = 10
        assert(dpp:RefreshPreset(false) and target.x == savedTarget.x, "skip unverified hidden unit zone")
        single.x = 0
        assert(dpp:RefreshPreset(false))
        assert(not target.visible)
        target.visible = true
        near(target.x,width/2+345.91)
        target.visible = false
        assert(dpp:RefreshPreset(false))
        near(target.x,width/2+345.91)
        moverSession(function(m)
            assert(dpp:RefreshPreset(true) and m.calls == 1)
            near(m.cache["bar.main"].x, fitted.x)
            near(m.cache["unit.target"].x, target.x)
            near(m.cache["unit.player"].x, 650)
            assert(target.x < width and fitted.x < width and savedTarget.x > width)
            m.fail = true
            assert(dpp:RefreshPreset(true) and m.calls == 2)
            near(target.x, savedTarget.x)
        end)
        assert(dpp:RefreshPreset(false))
        near(fitted.x+256,width/2)
        near(DefaultUIPlusPlusUnitPlayer.x,650)
        near(DefaultUIPlusPlusBarRight2Button1:GetParent().x,width-86.67)
        assert(dpp:RefreshPreset(true))
        near(fitted.x,imported["bar.main"].x)
        near(target.x,savedTarget.x)
        assert(savedTarget.x > width and not target.visible, "keep the original span and unit visibility")
        local history = addon.API.GetBridgeStorage(dpp.id).imports[selected].centered
        for _,key in ipairs({"bar.main","bar.bottomleft","bar.right1","bar.right2"}) do
            history[key] = nil
        end
        assert(dpp:RefreshPreset(false))
        near(fitted.x+256,width/2)
        near(DefaultUIPlusPlusUnitPlayer.x,650)
        near(DefaultUIPlusPlusBarRight2Button1:GetParent().x,width-86.67)
        assert(dpp:RefreshPreset(true))
        near(fitted.x,imported["bar.main"].x)
        -- During a switch with a pending chat reload DPP can still use
        -- its double-width band with the saved single-width offset.
        function fitted:GetRect() return self.x,self.y,1024,53 end
        assert(dpp:RefreshPreset(false))
        near(fitted.x+512,width/2)
        near(DefaultUIPlusPlusBarRight2Button1:GetParent().x,width-86.67)
        assert(dpp:RefreshPreset(true))
        rect.screenWidth, rect.isSpanned = width*2, true
        api.Screen = oldScreen
        -- DPP 0.8.5 reset Classic+ / Centered. A 64% UI has 1200 units
        -- of height in the reduced client, maximized and 5120x1440.
        local function ResetCentered()
            local width, height = 2560/1.2, 1200
            local before = {api.Modules, api.Elements, api.Choice, UIParent.GetChildren}
            local oldChat, oldIcon, oldBar = ChatFrame1, BuffIconCooldownViewer, BuffBarCooldownViewer
            local oldLevel, oldExit = UIParent.GetFrameLevel, DefaultUIPlusPlusBarExitButton1
            local oldDispel, dispelKey = DefaultUIPlusPlusDispelPanel, "dispel.panel"
            local alertKey = "spellalerts.auras"
            selected, data = "Fresh", clone(original)
            data.addonVersion, data.layouts = versions.DefaultUIPlusPlus, {}
            data.modules = {chat={chatFrom="pack", chatSize="second", adopted={}, general={}}}
            function api:Choice() return {layout="centered", changed=selected~="Fresh"} end
            function api:Modules()
                local list = before[1](self)
                list[#list+1] = {key="chat", state="enabled"}
                list[#list+1] = {key="spellalerts", state="enabled"}
                list[#list+1] = {key="whispers", state="enabled"}
                list[#list+1] = {key="auras", state="enabled"}
                list[#list+1] = {key="windows", state="enabled"}
                list[#list+1] = {key="dispel", state="enabled"}
                return list
            end
            function api:Elements(module)
                if module=="chat" then return {{key="chat.general",label="Chat"}} end
                if module=="core" then return {{key="hud.cooldowns",label="Cooldowns"},
                    {key="hud.cooldownbars",label="Cooldown bars"}} end
                if module=="spellalerts" then return {{key=alertKey,label="Alerts"}} end
                if module=="whispers" then return {{key="whispers.window",label="Whispers"}} end
                if module=="auras" then return {{key="aura.defensives",label="Defensives"},{key="aura.buffs"},{key="aura.debuffs"}} end
                if module=="windows" then return {{key="tracker"}} end
                if module=="dispel" then return {{key=dispelKey,label="Dispel"}} end
                local list = before[2](self,module)
                if module=="actionbars" then
                    list[#list+1]={key="bar.exit",label="Exit"}
                    list[#list+1]={key="bar.pet",label="Pet Bar"}
                end
                if module=="unitframes" then
                    for _,key in ipairs({"unit.boss","cast.player","cast.target","cast.focus"}) do
                        list[#list+1]={key=key,label=key}
                    end
                end
                return list
            end
            function GetPhysicalScreenSize() return 5120,1440 end
            rect.width, rect.height, rect.top = width, height, height
            rect.left, rect.right, rect.screenWidth, rect.screenHeight = width, width*2, width*2, height
            local screen = child(UIParent,0,0,width*2,height)
            local col = child(UIParent,width/2,0,width,height)
            function screen:GetWidth() return width*2 end
            local function anonymous(x,y,w,h,parent,point,rel,dx,dy)
                local f = anchor(child(UIParent,x,y,w,h),parent,point,rel,dx,dy)
                function f:IsForbidden() return false end
                f.IsProtected = f.IsForbidden
                function f:GetObjectType() return "Frame" end
                function f:GetRect() return self.x,self.y,w,h end
                function f:GetWidth() return w end
                function f:SetWidth(v) w=v end
                return f
            end
            local dispel = anonymous(592,142,30,30,screen,"BOTTOMLEFT","BOTTOMLEFT",592,142)
            DefaultUIPlusPlusDispelPanel = dispel
            function dispel:IsProtected() return true end
            function dispel:CanChangeProtectedState() return not self.locked end
            local chat = anonymous(35,35,624,325,screen,"BOTTOMLEFT","BOTTOMLEFT",35,35)
            local insetL, insetB = 0, 0
            local clamped = true
            function chat:IsClampedToScreen() return clamped end
            function chat:GetPoint() return "BOTTOMLEFT",screen,"BOTTOMLEFT",35,35 end
            function chat:GetClampRectInsets() return insetL,0,0,insetB end
            function chat:SetClampRectInsets(l,_,_,b)
                insetL,insetB=l,b
            end
            function chat:SetClampedToScreen(active)
                clamped=active
                if active then self.x,self.y=math.max(35,-insetL),math.max(35,-insetB) end
            end
            function chat:SetPoint() error("DPP solves again on every chat SetPoint") end
            ChatFrame1 = {IsForbidden=chat.IsForbidden,GetNumPoints=function() return 2 end}
            function ChatFrame1:GetPoint(i)
                local p = i==1 and "TOPLEFT" or "BOTTOMRIGHT"
                return p,chat,p,0,0
            end
            local cd = anonymous(width-593,296,778,140,screen,"TOP","BOTTOM",-204,436)
            local seat = anonymous(width-389,430,778,40,cd,"TOP","TOP",0,0)
            BuffIconCooldownViewer = anonymous(width-389,430,778,40,seat,"TOP","TOP",0,0)
            local boss = anonymous(1.5*width-217,height-352,209,344,col,"TOPRIGHT","TOPRIGHT",-8,-8)
            DefaultUIPlusPlusUnitBoss1, DefaultUIPlusPlusUnitBoss5 = child(boss),child(boss)
            local exit = anonymous(width-392,106,32,32,col,"BOTTOMRIGHT","BOTTOM",-360,106)
            exit.visible=false
            DefaultUIPlusPlusBarExitButton1 = child(exit)
            local oldPet = DefaultUIPlusPlusBarPetButton1
            local petBar = anonymous(width-732,38,372,30,col,"BOTTOMRIGHT","BOTTOM",-360,38)
            petBar.visible=false
            DefaultUIPlusPlusBarPetButton1=child(petBar)
            local function cover(parent,level)
                local f=child(parent)
                f.IsForbidden,f.IsProtected=chat.IsForbidden,chat.IsForbidden
                function f:GetNumPoints() return 2 end
                function f:GetFrameLevel() return level end
                function f:GetPoint(i)
                    local p=i==1 and "TOPLEFT" or "BOTTOMRIGHT"
                    return p,parent,p,0,0
                end
                return f
            end
            function UIParent:GetFrameLevel() return 0 end
            local layer=cover(UIParent,0)
            local function cast(x,y,w,h,p,rel,dx,dy)
                local f=anonymous(x,y,w,h,col,p,rel,dx,dy)
                f.visible=false
                function f:GetFrameLevel() return 1 end
                function f:GetParent() return layer end
                function f:GetObjectType() return "StatusBar" end
                function f:GetChildren() return cover(f,2),cover(f,3),cover(f,4) end
                return f
            end
            local player=cast(width-137,147,274,28,"BOTTOM","BOTTOM",0,147)
            local target=cast(width+324,408,180,14,"TOPLEFT","BOTTOMLEFT",width/2+324,422)
            local focus=cast(width+324,598,180,14,"TOPLEFT","BOTTOMLEFT",width/2+324,612)
            function layer:GetChildren() return focus,player,target end
            local alert=anonymous(width-336,height/2-122,672,424,screen,"CENTER","CENTER",0,90)
            local halo=cover(alert,1)
            local aura=anonymous(0,0,1,1,halo,"CENTER","CENTER",0,0)
            function aura:GetObjectType() return "AuraContainer" end
            function alert:GetNumChildren() return 1 end
            function alert:GetChildren() return halo end
            function alert:GetFrameStrata() return "MEDIUM" end
            function alert:GetFrameLevel() return 0 end
            function alert:GetHeight() return 424 end
            function halo:GetChildren() return aura end
            halo.GetNumChildren=alert.GetNumChildren
            local whispers=anonymous(60,height/2-60,340,200,screen,"LEFT","LEFT",60,40)
            whispers.GetFrameStrata,whispers.IsMouseEnabled=alert.GetFrameStrata,chat.IsForbidden
            function whispers:GetNumChildren() return 0 end
            function whispers:GetHeight() return 200 end
            local base = {
                ["unit.player"]=pos(width-503,506.67),["unit.target"]=pos(width+300,506.67),
                ["bar.main"]=pos(width-256,0),["bar.bottomleft"]=pos(width+1071,113),
                ["bar.stance"]=pos(width-464,4),["bar.right1"]=pos(width*2-44,239),
                ["bar.right2"]=pos(width*2-86,239),["minimap"]=pos(width*2-228,height-196),
                ["group.raid"]=pos(583,184),
            }
            local main, grid = loadFrames(base)
            local cap = frame(main.x-60,-6,60,68)
            cap.IsShown=cap.IsVisible
            function main:GetRegions() cap.x=self.x-60; return cap end
            grid.x,grid.y=width/2+8,629
            anchor(grid,col,"TOPLEFT","TOPLEFT",8,-486)
            function UIParent:GetChildren() return meter,tip,layer,alert,whispers end
            local function at(f, parent, x, y, w)
                f.x,f.y=1.5*width+x-w,y
                anchor(f,parent,"BOTTOMRIGHT","BOTTOMRIGHT",x,y)
            end
            at(micro,col,-4,0,240)
            at(bags,col,-4,45,240)
            at(meter,col,-241,4,237)
            tip.x,tip.y=1.5*width-254,84
            anchor(tip,screen,"BOTTOMRIGHT","BOTTOMRIGHT",-width/2-4,84)
            local mid=width*1.5
            moverSession(function(m)
                local ns = addon.API.GetBridgeNamespace(dpp.id)
                local watch, ready = ns.WatchChat
                ns.WatchChat = function(f, unchanged)
                    if f then assert(f == chat); ready = unchanged end
                    return true
                end
                for _, size in ipairs({413, 624}) do
                    rect.isSpanned = false
                    chat:SetWidth(413)
                    assert(dpp:RefreshPreset(false))
                    rect.isSpanned = true
                    chat:SetWidth(size)
                    local before = chat.GetPoint
                    if size == 413 then
                        -- 40 physical pixels on a 1368px client become 42
                        -- pixels on the 1440px span at the same UI scale.
                        local old = 40 * height / 1368
                        function chat:GetPoint() return "BOTTOMLEFT",screen,"BOTTOMLEFT",old,old end
                        chat.x, chat.y = old, old
                    end
                    assert(dpp:RefreshPreset(false, true))
                    assert(ready == (size == 413), "only an unchanged single-screen chat can skip native reads")
                    near(chat.x,width+35)
                    if size == 413 then
                        assert(dpp:SuspendChat(chat))
                        function chat:GetPoint() return "BOTTOMLEFT",screen,"BOTTOMLEFT",35.2,35.2 end
                        assert(not dpp:ResumeChat(chat), "manual fractional offsets cannot claim a new pixel snap")
                        chat.GetPoint = before
                        assert(dpp:ResumeChat(chat), "DPP's new pixel grid lost the warm clamp")
                        near(chat.x,width+35)
                    end
                end
                ns.WatchChat = watch
                local version = versions.DefaultUIPlusPlus
                versions.DefaultUIPlusPlus, data.addonVersion = "v0.8.7", "v0.8.7"
                local icon, essential, utility = BuffIconCooldownViewer, EssentialCooldownViewer, UtilityCooldownViewer
                local controller = addon.API.IsControllerOwned
                addon.API.IsControllerOwned = function() return true end
                cd:SetPoint("TOP",screen,"BOTTOM",-204,436)
                dpp:RefreshCooldowns()
                near(cd.y,296)
                addon.API.IsControllerOwned = controller
                for _, name in ipairs({"BuffIconCooldownViewer","EssentialCooldownViewer","UtilityCooldownViewer"}) do
                    BuffIconCooldownViewer, EssentialCooldownViewer, UtilityCooldownViewer = nil, nil, nil
                    _G[name] = icon
                    cd:SetPoint("TOP",screen,"BOTTOM",-204,436)
                    dpp:RefreshCooldowns()
                    near(cd.x+389,mid)
                    near(cd.y,330)
                end
                BuffIconCooldownViewer, EssentialCooldownViewer, UtilityCooldownViewer = icon, essential, utility
                versions.DefaultUIPlusPlus, data.addonVersion = version, version
                local exports = seq
                for _,moving in ipairs({false,true,true,false}) do
                    assert(dpp:RefreshPreset(moving))
                    assert(seq == exports, "live solves must avoid round-tripping the whole profile")
                    near(dispel.x,width+592)
                    near(dispel.y,142)
                    near(main.x+256,mid)
                    near(main.y,0)
                    near(DefaultUIPlusPlusUnitPlayer.x,mid-503)
                    near(DefaultUIPlusPlusUnitTarget.x,mid+300)
                    near(DefaultUIPlusPlusUnitPlayer.y,250)
                    near(DefaultUIPlusPlusUnitTarget.y,250)
                    near(DefaultUIPlusPlusBarStanceButton1:GetParent().x,mid-52)
                    near(DefaultUIPlusPlusBarStanceButton1:GetParent().y,117)
                    near(DefaultUIPlusPlusBarBottomleftButton1:GetParent().x,mid-248)
                    near(DefaultUIPlusPlusBarBottomleftButton1:GetParent().y,73)
                    near(player.y,228)
                    near(target.y,172)
                    near(focus.y,362)
                    near(cd.y,330)
                    near(exit.y,38)
                    near(petBar.x,mid-226)
                    near(petBar.y,147)
                    assert(not dpp:LostProjection())
                    near(grid.x,width+230)
                    near(grid.y+85,height-8)
                    near(boss.x+209,2*width-8)
                    near(boss.y+344,height-204)
                    near(DefaultUIPlusPlusBarRight1Button1:GetParent().y,boss.y-8-530)
                    near(DefaultUIPlusPlusBarRight2Button1:GetParent().y,boss.y-8-530)
                    near(meter.x+237,2*width-327)
                    near(tip.x+250,2*width-89)
                    near(tip.y,84)
                    near(chat.x,width+35)
                    near(chat:GetWidth(),413)
                    near(cd.x+389,mid)
                    near(player.x+137,mid)
                    near(target.x,mid+324)
                    near(focus.x,mid+324)
                    near(alert.x+336,mid)
                    near(exit.x,mid-392)
                    near(whispers.x,width+60)
                    if moving then
                        near(m.cache[dispelKey].x,dispel.x)
                        near(m.cache["chat.general"].x,chat.x)
                        near(m.cache["meter.window"].x,meter.x+237)
                        near(m.cache["hud.cooldowns"].x,cd.x)
                        near(m.cache["cast.target"].x,target.x)
                        near(m.cache["cast.focus"].x,focus.x)
                        near(m.cache["spellalerts.auras"].x,alert.x)
                    end
                end
            end)
            -- At 70% the reduced right edge has less room below the boss
            -- column than the combined height of side buttons and bags.
            at(bags,col,-4,105,240)
            assert(dpp:RefreshPreset(false))
            local right = DefaultUIPlusPlusBarRight1Button1:GetParent()
            local inner = DefaultUIPlusPlusBarRight2Button1:GetParent()
            assert(right.y >= bags.y + 40 and inner.y == right.y, "side buttons cover bags")
            assert(boss.x + 209 <= inner.x, "boss overlaps side buttons")
            local oldScreen = api.Screen
            -- A taller canvas can put the cooldown stack 251 UI units too high.
            function api:Screen() return {width=5120,height=3200,aspect="16:10"} end
            function GetPhysicalScreenSize() return 5120,3200 end
            rect.screenHeight=3200/1.2
            local originalScreen=screen.GetRect
            function screen:GetRect() return 0,0,rect.screenWidth,rect.screenHeight end
            assert(dpp:RefreshPreset(false))
            near(cd.y+140,470)
            screen.GetRect=originalScreen
            rect.screenHeight=height
            function GetPhysicalScreenSize() return 5120,1440 end
            api.Screen=oldScreen
            at(bags,col,-4,45,240)
            assert(dpp:RefreshPreset(false))
            near(right.y,boss.y-8-530)
            -- DPP adds a permanent second layer the first time the player
            -- previews a proc. The artwork's origin is 90 below the centre
            -- of the root. Draw and dismiss it without losing the root.
            local preview = cover(alert,alert:GetFrameLevel()+10)
            local function secretContainer(f, holder)
                function f:GetObjectType() return "Frame" end
                function f:GetParent() return holder end
                function f:GetRect() error("aura container geometry is secret") end
                f.GetPoint,f.GetNumPoints=f.GetRect,f.GetRect
                function f:SetUnit() error("the bridge must not configure auras") end
                f.AddAuraSlot,f.AddAuraGroup=f.SetUnit,f.SetUnit
                f.SetAuraSlotEnabled,f.SetFlowLayoutMaximumLineSize=f.SetUnit,f.SetUnit
            end
            secretContainer(aura,halo)
            function alert:GetNumChildren() return 2 end
            function alert:GetChildren() return preview,halo end
            assert(dpp:RefreshPreset(false))
            near(alert.x+336,mid)
            near(alert.y+212-90,height/2)
            function alert:GetChildren() return halo,preview end
            preview.visible=false
            -- Refuse an unrelated second layer, even under a stock-sized
            -- frame, then recover when the preview layer matches again.
            local level = preview.GetFrameLevel
            function preview:GetFrameLevel() return 6 end
            assert(dpp:RefreshPreset(false))
            near(alert.x+336,width)
            preview.GetFrameLevel=level
            aura.SetUnit=nil
            assert(dpp:RefreshPreset(false))
            near(alert.x+336,width)
            aura.SetUnit=aura.AddAuraSlot
            assert(dpp:RefreshPreset(false))
            near(alert.x+336,mid)
            dispel.x = 592 -- DPP can re-place this header alone after a roster change.
            moverSession(function() assert(dpp:LostProjection() and dpp:RefreshPreset(false)) end)
            near(dispel.x,width+592)
            -- A temporarily unclamped stock chat must avoid DPP's
            -- blizzard.chat x bar.main search and preserve width state.
            combat = true
            assert(not dpp:SuspendChat(chat))
            combat = false
            near(chat.x,width+35)
            assert(dpp:SuspendChat(chat) and not dpp:SuspendChat(chat))
            near(chat.x,35)
            near(chat:GetWidth(),413)
            local resize = chat.SetWidth
            function chat:SetWidth() error("repeated width would trigger another solve") end
            combat = true
            assert(not dpp:ResumeChat(chat))
            combat = false
            insetL = -10
            assert(not dpp:ResumeChat(chat) and insetL == -10, "another clamp must win")
            insetL = 0
            assert(dpp:ResumeChat(chat) and not dpp:ResumeChat(chat))
            near(chat.x,width+35)
            near(chat:GetWidth(),413)
            assert(dpp:SuspendChat(chat))
            moverSession(function() assert(dpp:RefreshPreset(false)) end)
            near(chat.x,width+35)
            -- Reasserted Screen width must win. Another SetWidth here
            -- makes 0.8.5 solve repeatedly while switching layouts.
            assert(dpp:SuspendChat(chat))
            resize(chat,624)
            moverSession(function()
                assert(dpp:RefreshPreset(false))
                assert(dpp:RefreshPreset(true))
                near(chat.x,width+35)
                near(chat:GetWidth(),624)
            end)
            chat.SetWidth = resize
            resize(chat,413)
            -- The live client scales both insets at once when shrinking.
            -- A stale left boundary would leave chat over the action bars.
            insetL,insetB=insetL*.5741,insetB*.5741
            function GetPhysicalScreenSize() return 2530,1353 end
            assert(dpp:SuspendChat(chat))
            near(chat.x,35)
            assert(dpp:RefreshPreset(true))
            function GetPhysicalScreenSize() return 5120,1440 end
            near(chat:GetWidth(),624)
            near(chat.x,35)
            near(cd.x+593,width)
            near(target.x,width+324)
            near(alert.x+336,width)
            near(whispers.x,60)
            near(dispel.x,592)
            dispel.locked = true
            assert(dpp:RefreshPreset(false))
            near(dispel.x,592)
            dispel.locked = nil
            data.layouts.centered = {[dispelKey]={zone="Screen",point="BOTTOMLEFT",relPoint="BOTTOMLEFT",x=592,y=142}}
            assert(dpp:RefreshPreset(false))
            near(dispel.x,592)
            data.layouts.centered = nil
            dispelKey = "dispel.columns"
            local box = anonymous(592,142,30,150,screen,"BOTTOMLEFT","BOTTOMLEFT",592,142)
            box.CanChangeProtectedState = dispel.CanChangeProtectedState
            anchor(dispel,box,"BOTTOMLEFT","BOTTOMLEFT",0,0)
            moverSession(function(m)
                assert(dpp:RefreshPreset(true))
                near(box.x,width+592)
                near(m.cache[dispelKey].x,box.x)
            end)
            assert(dpp:RefreshPreset(true))
            near(box.x,592)
            DefaultUIPlusPlusDispelPanel = oldDispel
            -- Switching from the reset pack must retain the same chat,
            -- defensive and alert holders, without retaining its stack.
            local current, oldDefensives = api.Choice, ExternalDefensivesFrame
            local defensives = anonymous(width-120,height-55,240,30,screen,"TOP","TOP",0,-25)
            ExternalDefensivesFrame = anonymous(0,0,1,1,defensives,"TOP","TOP",0,0)
            -- The Healer player cast bar follows group.raid.used.
            -- The two small bars still need their independent shift.
            function api:Choice() return {layout="centered",preset="healer"} end
            grid.x,grid.y=width-58,117
            anchor(grid,col,"BOTTOM","BOTTOM",0,117)
            local mark = child(grid)
            function mark:IsForbidden() return false end
            function mark:GetNumPoints() return 2 end
            function mark:GetPoint(i)
                local p = i==1 and "BOTTOMLEFT" or "BOTTOMRIGHT"
                return p,grid,p,0,0
            end
            anchor(player,mark,"BOTTOM","TOP",.32,20)
            moverSession(function(m)
                assert(dpp:RefreshPreset(true))
                near(target.x,mid+324)
                near(focus.x,mid+324)
                near(m.cache["cast.target"].x,target.x)
                near(m.cache["cast.focus"].x,focus.x)
                near(player.x,width-137)
            end)
            assert(dpp:RefreshPreset(true))
            grid.x,grid.y=width/2+8,629
            anchor(grid,col,"TOPLEFT","TOPLEFT",8,-486)
            anchor(player,col,"BOTTOM","BOTTOM",0,147)
            for _, choice in ipairs({{layout="classic"}, {layout="bottom"}, {layout="side"}, {layout="compact"},
                {layout="focused"}, {layout="centered",preset="tank"}, {layout="side",preset="healer"},
                {layout="classic",preset="damage"}, {layout="centered",changed=true}}) do
                function api:Choice() return choice end
                if choice.layout=="focused" then
                    focus.x,focus.y = width+570,408
                    anchor(focus,col,"TOPLEFT","BOTTOMLEFT",width/2+570,422)
                end
                moverSession(function(m)
                    for _, moving in ipairs({false,true,false}) do
                        assert(dpp:RefreshPreset(moving))
                        near(chat.x,width+35)
                        near(alert.x+336,mid)
                        near(whispers.x,width+60)
                        near(defensives.x+120,mid)
                        if choice.layout=="focused" then near(focus.x,mid+570) end
                        if moving then
                            near(m.cache["chat.general"].x,chat.x)
                            near(m.cache["spellalerts.auras"].x,alert.x)
                            near(m.cache["aura.defensives"].x,defensives.x)
                        end
                    end
                end)
                assert(dpp:RefreshPreset(true))
                near(chat.x,35)
                near(chat:GetWidth(),624)
                near(alert.x+336,width)
                near(whispers.x,60)
                near(defensives.x+120,width)
                if choice.layout=="focused" then
                    focus.x,focus.y = width+324,598
                    anchor(focus,col,"TOPLEFT","BOTTOMLEFT",width/2+324,612)
                end
            end
            -- Switching styles leaves the old root in UIParent. The active
            -- Icons box hangs from the screen centre by its top instead.
            alertKey = "spellalerts.icons"
            local icons=anonymous(width-78,height/2-182.8-64,156,64,screen,"TOP","CENTER",0,-182.8)
            icons.GetFrameLevel=alert.GetFrameLevel
            local ih=cover(icons,1)
            local ic=anonymous(0,0,1,1,ih,"TOP","TOP",0,-7.2)
            local ip=cover(icons,icons:GetFrameLevel()+10)
            secretContainer(ic,ih)
            function ih:GetChildren() return ic end
            function ih:GetNumChildren() return 1 end
            function icons:GetHeight() return 64 end
            icons.GetNumChildren,icons.GetFrameStrata=alert.GetNumChildren,alert.GetFrameStrata
            function icons:GetChildren() return ih,ip end
            local children=UIParent.GetChildren
            function UIParent:GetChildren() return icons,children() end
            moverSession(function(m)
                for _,moving in ipairs({false,true,false}) do
                    assert(dpp:RefreshPreset(moving))
                    near(alert.x+336,width)
                    near(icons.x+78,mid)
                    near(icons.y+64-7.2,height/2-190)
                    if moving then near(m.cache[alertKey].x,icons.x) end
                end
            end)
            assert(dpp:RefreshPreset(true))
            near(icons.x+78,width)
            -- DPP divides the anchor offsets by the element's own scale.
            -- A shorter Mainhand on the left exercises both axes.
            local scale=.8
            function icons:GetEffectiveScale() return scale end
            icons.x,icons.y=width/scale-78,(height/2-182.8)/scale-64
            anchor(icons,screen,"TOP","CENTER",0,-182.8/scale)
            rect.left,rect.right=0,width
            rect.bottom,rect.height=180,height-180
            assert(dpp:RefreshPreset(false))
            near((icons.x+78)*scale,width/2)
            near((icons.y+64)*scale,(height+180)/2-182.8)
            assert(dpp:RefreshPreset(true))
            near((icons.x+78)*scale,width)
            near((icons.y+64)*scale,height/2-182.8)
            rect.left,rect.right,rect.bottom,rect.height=width,width*2,0,height
            local places=data.layouts.centered
            data.layouts.centered={[alertKey]=pos(2350,300)}
            assert(dpp:RefreshPreset(false))
            near((icons.x+78)*scale,width)
            data.layouts.centered=places
            assert(dpp:RefreshPreset(true))
            UIParent.GetChildren,alertKey=children,"spellalerts.auras"
            do
                local oldTracker=ObjectiveTrackerFrame
                local holder=anonymous(2*width-360,height-560,260,300,screen,"TOPRIGHT","TOPRIGHT",-100,-260)
                local r,t,active,solves=0,0,false,0
                function holder:IsClampedToScreen() return active end
                function holder:SetClampedToScreen(v) active=v end
                function holder:SetClampRectInsets(_,right,top) r,t=right,top end
                function holder:GetClampRectInsets() return 0,r,t,0 end
                function holder:GetPoint() return "TOPRIGHT",screen,"TOPRIGHT",-100,-260 end
                function holder:SetPoint(_,_,_,x,y)
                    near(x,-100); near(y,-260)
                    self.x=2*width-260-math.max(100,active and r or 0)
                    self.y=height-300-math.max(260,active and t or 0)
                    solves=solves+1
                end
                ObjectiveTrackerFrame=anonymous(0,0,260,300,holder,"TOPRIGHT","TOPRIGHT",0,0)
                local function auras(h,dy)
                    local f=anonymous(2*width-791,height+dy-h,555,h,screen,"TOPRIGHT","TOPRIGHT",-236,dy)
                    function f:GetWidth() return 554.99994 end
                    function f:GetHeight() return h + .00003 end
                    function f:GetFrameStrata() return "LOW" end
                    local child=cover(f,1)
                    child.GetNumChildren,f.GetNumChildren=halo.GetNumChildren,halo.GetNumChildren
                    function f:GetChildren() return child end
                    local c=anonymous(0,0,1,1,child,"TOPRIGHT","TOPRIGHT",0,0)
                    secretContainer(c,child)
                    function child:GetChildren() return c end
                    return f
                end
                local buff,debuff=auras(89,-8),auras(42,-152)
                function UIParent:GetChildren() return buff,debuff,children(self) end
                rect.left,rect.right,rect.top,rect.height=0,width,height-200,height-200
                local saved=data.layouts.centered
                data.layouts.centered={["bar.pet"]=pos(2000,220)}
                assert(not dpp:RefreshPreset(false,true,true) and solves==0)
                data.layouts.centered=saved
                assert(dpp:RefreshPreset(false,true,true))
                near(holder.x,width-360); near(holder.y,height-760)
                near(buff.x,width-791); near(debuff.y,height-394)
                holder:SetPoint(holder:GetPoint())
                assert(dpp:RefreshPreset(false))
                assert(solves==2 and active,"tracker refit loop")
                dpp:StoredPosition("tracker")
                assert(not active and r==0 and t==0)
                local twin=auras(89,-8)
                function UIParent:GetChildren() return twin,buff,debuff,children(self) end
                assert(dpp:RefreshPreset(false))
                near(buff.x,2*width-791); near(twin.x,buff.x)
                assert(dpp:RefreshPreset(true))
                near(debuff.y,height-194)
                assert(not active)
                ObjectiveTrackerFrame,UIParent.GetChildren=oldTracker,children
                rect.left,rect.right,rect.top,rect.height=width,width*2,height,height
            end
            -- A normal single display still belongs entirely to DPP.
            -- Only a verified clipped handle can ask for a redraw.
            function api:Choice() return {layout="classic",changed=false} end
            rect.isSpanned,rect.left,rect.right,rect.screenWidth=false,0,width,width
            moverSession(function(m)
                local ns = addon.API.GetBridgeNamespace(dpp.id)
                local seen = 0
                function ns.GetMoverExtras(_,r,saved,_,classic)
                    assert(not r.isSpanned and classic and saved==data.layout)
                    seen=seen+1
                    if seen==1 then return {} end
                    return {["hud.cooldownbars"]=pos(0,690)}
                end
                assert(dpp:RefreshPreset(false) and seen==0)
                assert(dpp:RefreshPreset(true) and seen==1 and m.calls==0)
                assert(dpp:RefreshPreset(true) and m.calls==1)
                near(m.cache["hud.cooldownbars"].x,0)
                near(m.cache["hud.cooldownbars"].y,690)
                near(main.x,width-256)
            end)
            rect.isSpanned,rect.left,rect.right,rect.screenWidth=true,width,width*2,width*2
            api.Choice, ExternalDefensivesFrame = current, oldDefensives
            data.modules.chat.general.width=624
            moverSession(function(m)
                assert(dpp:RefreshPreset(true) and not m.cache["chat.general"])
                near(chat.x,35)
                near(chat:GetWidth(),624)
            end)
            data.modules.chat.general.width=nil
            assert(dpp:RefreshPreset(true))
            local fit, _, context = dpp:Preview("fit")
            local count = 0
            for _,row in ipairs(fit) do if row.position then count=count+1 end end
            local export = api.ExportProfile
            function api:ExportProfile(opts)
                if not opts.modules.chat then return export(self,opts) end
                assert(opts.positions and not opts.size)
                local payload = clone(data)
                payload.modules.chat.enabled = true
                return "DUI1:" .. C_EncodingUtil.SerializeCBOR(payload)
            end
            local changes = {{key="chat",settings=1}}
            function api:CheckImport() return {positions=count,skipped=0,failed=0,missing={},modules=changes} end
            local review
            moverSession(function() review = assert(dpp:Prepare(context.state,fit)) end)
            near(review.snapshot[2].modules.chat.general.width,413)
            assert(not next(data.modules.chat.general))
            -- The eight other untouched choices can opt into the same
            -- width via the reviewed copy. Never resize a hand-edited chat.
            for _,template in ipairs({"classic","bottom","side","focused","compact","role_tank","role_healer","role_damage"}) do
                local state = context.state
                local old, centered, stock = state.template, state.stockCentered, state.stockChat
                state.template, state.stockCentered, state.stockChat = template, false, true
                moverSession(function()
                    local result = assert(dpp:Prepare(state,fit))
                    near(result.snapshot[2].modules.chat.general.width,413)
                    assert(not next(data.modules.chat.general))
                end)
                state.template, state.stockCentered, state.stockChat = old, centered, stock
            end
            changes[1].settings=2
            moverSession(function() assert(not dpp:Prepare(context.state,fit)) end)
            local import = api.ImportProfile
            function api:ImportProfile(text,name)
                local payload = memory[text:sub(6)]
                data.layouts=clone(payload.layouts)
                data.modules.chat=clone(payload.modules.chat)
                selected=name
                return true,name
            end
            changes[1].settings=1
            assert(review.apply())
            local imports = addon.API.GetBridgeStorage(dpp.id).imports
            local recorded = imports[selected]
            assert(recorded.chatSize.width==413)
            -- Upgrade a copy made on Damage with the earlier per-row
            -- metadata. Centered must still recognize the profile chat.
            imports[selected]={role_damage=recorded.centered}
            local _,_,cross = dpp:Preview("fit")
            assert(cross.state.chatSize.width==413)
            imports[selected]=recorded
            api.ExportProfile,api.ImportProfile = export,import
            function api:CheckImport() return {positions=count,skipped=0,failed=0,missing={},modules={}} end
            local copy=data.layouts.centered
            near(copy["bar.main"].y,0)
            near(copy["unit.player"].y,250)
            near(copy["bar.bottomleft"].x,mid-248)
            near(copy["bar.bottomleft"].y,73)
            assert(not copy["bar.stance"] and not copy["bar.pet"])
            near(copy["group.raid"].x,width+230+58)
            near(copy["group.raid"].y,height-8)
            assert(copy["group.raid"].point=="TOP")
            near(copy["meter.window"].x,2*width-327)
            assert(not copy["chat.general"] and not copy["hud.cooldowns"] and not copy["unit.boss"])
            assert(dpp:Inspect("fit").stockCentered == false)
            local _,_,verified=dpp:Preview("fit")
            assert(verified.state.stockCentered)
            local raid20 = anonymous(copy["group.raid"].x-148,height-302,296,294,screen,
                "TOP","BOTTOMLEFT",copy["group.raid"].x,height-8)
            DefaultUIPlusPlusGroupRaid1=child(raid20)
            assert(dpp:RefreshPreset(false))
            near(raid20.x,width+230)
            near(raid20.y,height-302)
            assert(dpp:RefreshPreset(true))
            -- hud-recovery-30 stored the ultrawide detour on the right
            -- and raised the player and target. Reload that exact tagged
            -- family. Correct the display without mutating those entries.
            local marked = addon.API.GetBridgeStorage(dpp.id).imports[selected].centered
            for key,p in pairs({
                ["unit.player"]=pos(mid-503,485.83), ["unit.target"]=pos(mid+300,485.83),
                ["bar.bottomleft"]=pos(mid+568.7,113.33), ["bar.stance"]=pos(mid-464,4.17),
                ["group.raid"]=pos(width+8,714.17,"TOPLEFT"), ["bar.pet"]=pos(mid-732,38.33),
            }) do
                copy[key]=p
                marked[key]={position=clone(p),rect=marked["bar.main"].rect}
            end
            local input=clone(base)
            for key,p in pairs(copy) do input[key]=clone(p) end
            local _,raid=loadFrames(input)
            local wrapped=anonymous(mid-732,38.33,334,68,screen,"BOTTOMLEFT","BOTTOMLEFT",mid-732,38.33)
            wrapped.visible=false
            DefaultUIPlusPlusBarPetButton1=child(wrapped)
            raid.x,raid.y=input["group.raid"].x,input["group.raid"].y-85
            anchor(raid,screen,"TOPLEFT","BOTTOMLEFT",raid.x,raid.y+85)
            assert(dpp:RefreshPreset(false))
            near(DefaultUIPlusPlusUnitPlayer.y,250)
            near(DefaultUIPlusPlusBarBottomleftButton1:GetParent().x,mid-248)
            near(DefaultUIPlusPlusBarStanceButton1:GetParent().y,117)
            near(raid.x,width+230)
            near(raid.y+85,height-8)
            near(copy["unit.player"].y,485.83)
            DefaultUIPlusPlusUnitPlayer.x=width-503
            assert(dpp:LostProjection())
            assert(dpp:RefreshPreset(false))
            near(DefaultUIPlusPlusUnitPlayer.x,mid-503)
            assert(dpp:RefreshPreset(true))
            -- Refit the generated copy through ImportProfile. Releasing
            -- the two reviewed moves restores the default ten columns.
            local refit,_,ctx=dpp:Preview("fit")
            local oldName=api.FreeProfileName
            function api:FreeProfileName() return "Offhand HUD 2" end
            count=0
            for _,row in ipairs(refit) do
                if row.position and not addon.API.GetBridgeNamespace("HUD").Same(copy[row.map.key],row.position) then
                    count=count+1
                end
            end
            local updated=assert(dpp:Prepare(ctx.state,refit))
            local payload=updated.snapshot[2].layouts.centered
            assert(not payload["bar.pet"] and not payload["bar.stance"] and payload["group.raid"].point=="TOP")
            assert(copy["bar.pet"] and copy["bar.stance"])
            api.FreeProfileName=oldName
            -- Simulate the provider replaying the imported Screen offsets
            -- after a reload, before the bridge handles the restored window.
            local function restoreSingle(sw,sh)
                local w=sw*1200/sh
                local screen=child(UIParent,0,0,w,height)
                function screen:GetWidth() return w end
                function GetPhysicalScreenSize() return sw,sh end
                function api:Screen() return {width=sw,height=sh,aspect="16:9"} end
                rect.width,rect.left,rect.right,rect.screenWidth,rect.isSpanned=w,0,w,w,false
                local input=clone(base)
                input.minimap=pos(w-228,height-196)
                for key,p in pairs(copy) do input[key]=clone(p) end
                local band,raid=loadFrames(input)
                local stance=DefaultUIPlusPlusBarStanceButton1:GetParent()
                local pet=anonymous(w/2-732,38,372,30,screen,"BOTTOMRIGHT","BOTTOM",-360,38)
                pet.visible=false
                DefaultUIPlusPlusBarPetButton1=child(pet)
                if not copy["bar.stance"] then
                    stance.x,stance.y=w/2-464,4
                    anchor(stance,screen,"BOTTOMRIGHT","BOTTOM",-360,4)
                end
                local bars=anonymous(w/2-580,566,330,80,screen,"BOTTOM","BOTTOM",-415,566)
                local row=anonymous(w/2-580,566,330,63,bars,"BOTTOM","BOTTOM",0,0)
                BuffBarCooldownViewer=anonymous(w/2-580,566,330,63,row,"BOTTOM","BOTTOM",0,0)
                local solo = cast(w/2-137,234,274,28,"BOTTOM","BOTTOM",0,234)
                anchor(solo,screen,"BOTTOM","BOTTOM",0,234)
                local other = cast(w/2+324,172,180,14,"TOPLEFT","BOTTOMLEFT",w/2+324,186)
                local over = cast(w/2+324,362,180,14,"TOPLEFT","BOTTOMLEFT",w/2+324,376)
                anchor(other,screen,"TOPLEFT","BOTTOMLEFT",other.x,186)
                anchor(over,screen,"TOPLEFT","BOTTOMLEFT",over.x,376)
                function layer:GetChildren() return solo,other,over end
                cd.x,cd.y=w/2-389,332
                anchor(cd,screen,"TOP","BOTTOM",0,472)
                raid.x,raid.y=input["group.raid"].x,input["group.raid"].y-85
                anchor(raid,screen,"TOPLEFT","BOTTOMLEFT",raid.x,raid.y+85)
                for _,f in ipairs({bags,micro}) do
                    f.x=w-244
                    anchor(f,screen,"BOTTOMRIGHT","BOTTOMRIGHT",-4,f.y)
                end
                meter.x=copy["meter.window"].x-237
                anchor(meter,screen,"BOTTOMRIGHT","BOTTOMLEFT",meter.x+237,4)
                tip.x=w-339
                anchor(tip,screen,"BOTTOMRIGHT","BOTTOMRIGHT",-89,84)
                moverSession(function(m)
                    for _,moving in ipairs({false,true,false}) do
                        assert(dpp:RefreshPreset(moving))
                        near(band.x+256,w/2)
                        near(band.y,0)
                        near(DefaultUIPlusPlusUnitPlayer.x,w/2-503)
                        near(DefaultUIPlusPlusUnitPlayer.y,250)
                        near(solo.y,228)
                        near(cd.y,330)
                        near(bars.y,422)
                        near(stance.x,w/2-52)
                        near(stance.y,117)
                        if not copy["bar.pet"] then
                            near(pet.x,w/2-226)
                            near(pet.y,147)
                            if moving then
                                near(m.cache["bar.pet"].x,pet.x)
                                near(m.cache["bar.stance"].y,stance.y)
                                near(m.cache["hud.cooldownbars"].y,bars.y)
                            end
                        end
                        near(DefaultUIPlusPlusUnitTarget.x,w/2+300)
                        near(DefaultUIPlusPlusBarBottomleftButton1:GetParent().x,w/2-248)
                        near(raid.x,230)
                        near(raid.y+85,height-8)
                        near(meter.x+237,w-327)
                        near(tip.x+250,w-89)
                        if moving then near(m.cache["meter.window"].x,meter.x+237) end
                    end
                end)
                assert(dpp:RefreshPreset(true))
                near(band.x,copy["bar.main"].x)
                near(meter.x+237,copy["meter.window"].x)
            end
            restoreSingle(2530,1353)
            -- A new Fit leaves both small bars to DPP. Its restored
            -- solve can choose the beside-gryphon stack on either size.
            copy["bar.stance"],copy["bar.pet"]=nil,nil
            restoreSingle(2530,1353)
            restoreSingle(2560,1369)
            restoreSingle(2560,1440)
            rect.isSpanned,rect.width,rect.screenWidth,rect.left,rect.right=true,width,2*width,width,2*width
            api.Screen=oldScreen
            function GetPhysicalScreenSize() return 5120,1440 end
            copy["unit.player"].x = copy["unit.player"].x + 20
            local _,_,changed=dpp:Preview("fit")
            assert(not changed.state.stockCentered)
            api.Modules,api.Elements,api.Choice,UIParent.GetChildren = unpack(before)
            ChatFrame1,BuffIconCooldownViewer,BuffBarCooldownViewer = oldChat,oldIcon,oldBar
            UIParent.GetFrameLevel,DefaultUIPlusPlusBarExitButton1=oldLevel,oldExit
            DefaultUIPlusPlusBarPetButton1=oldPet
            DefaultUIPlusPlusUnitBoss1,DefaultUIPlusPlusUnitBoss5=nil,nil
        end
        ResetCentered()
        api.Screen, api.Modules, api.Elements, api.CheckImport = screen, modules, elements, oldImport
        GetPhysicalScreenSize, versions.DefaultUIPlusPlus = oldPhysical, oldVersion
        selected, data = "Original", clone(original)
        DefaultUIPlusPlusUnitPlayer, DefaultUIPlusPlusUnitTarget = oldPlayer, oldTarget
        for k,v in pairs(oldRect) do rect[k]=v end
    end

    local solve = arg and arg[1] == "--stock" and assert(loadfile("scripts/dpp-mainhand-qa/stock.lua"))(arg[2])
    if solve then
        local fullReplay = arg[3] == "0.8.5" or arg[3] == "0.8.7" or arg[3] == "0.8.8"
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
        -- Use DPP's actual solved anchors for repeated play / Move Frames /
        -- release cycles. Only the frame API and AceDB are doubles here.
        local function project(name, input, anchors, custom)
            local modules, registered, source, choice = api.Modules, api.Elements, data, api.Choice
            local children, level = UIParent.GetChildren, UIParent.GetFrameLevel
            local prior, roots, buckets = {}, {}, {core = {}, unitframes = {}, actionbars = {}, groupframes = {}}
            local function expose(key, f)
                prior[key] = {value = _G[key]}
                _G[key] = f
            end
            function api:Modules()
                return {{key="unitframes",state="enabled"}, {key="actionbars",state="enabled"},
                    {key="groupframes",state="enabled"}}
            end
            function api:Elements(module) return buckets[module] or {} end
            function api:Choice() return {layout=template, preset=role, changed=custom} end
            local function plain(...)
                local f = child(UIParent, ...)
                function f:IsProtected() return false end
                function f:IsForbidden() return false end
                function f:GetObjectType() return "Frame" end
                function f:GetRegions() end
                return f
            end
            local function root(key, module)
                local b, a = assert(input[key], key), anchors[key]
                local z = a.zone
                local parent = child(UIParent, z.left, z.bottom, z.right-z.left, z.top-z.bottom)
                local f = plain(unpack(b))
                local ox, oy = f.x-a.x, f.y-a.y
                function f:GetPoint() return a.point, parent, a.relative, self.x-ox, self.y-oy end
                function f:SetPoint(point, zone, relative, x, y)
                    assert(point == a.point and zone == parent and relative == a.relative)
                    self.x, self.y = ox+x, oy+y
                end
                roots[key] = f
                local list = buckets[module]
                list[#list+1] = {key=key, label=key}
                return f
            end
            for _, unit in ipairs({"Player","Target","Focus","Pet","Targettarget","Focustarget"}) do
                expose("DefaultUIPlusPlusUnit"..unit, root("unit."..unit:lower(), "unitframes"))
            end
            for _, id in ipairs({"Main","Bottomleft","Bottomright","Right1","Right2","Stance","Pet","Exit"}) do
                local key = "bar."..id:lower()
                local f = root(key, "actionbars")
                if id == "Main" then f = child(f, unpack(input[key])) end
                expose("DefaultUIPlusPlusBar"..id.."Button1", child(f))
            end
            expose("DefaultUIPlusPlusGroupParty", root("group.party", "groupframes"))
            expose("DefaultUIPlusPlusGroupRaid1", child(root("group.raid", "groupframes")))
            local boss = root("unit.boss", "unitframes")
            expose("DefaultUIPlusPlusUnitBoss1", child(boss))
            expose("DefaultUIPlusPlusUnitBoss5", child(boss))
            if input["cast.player"] then
                -- The player bar can use the short Band zone. The small
                -- cast bars follow the Target and Focus arrangement.
                local function cover(parent, depth)
                    local f = plain()
                    function f:GetNumPoints() return 2 end
                    function f:GetFrameLevel() return depth end
                    function f:GetPoint(i)
                        local p = i==1 and "TOPLEFT" or "BOTTOMRIGHT"
                        return p, parent, p, 0, 0
                    end
                    return f
                end
                local layer = cover(UIParent, 0)
                function UIParent:GetFrameLevel() return 0 end
                function UIParent:GetChildren() return layer end
                for _, key in ipairs({"cast.player","cast.target","cast.focus"}) do
                    local f = root(key, "unitframes")
                    function f:GetFrameLevel() return 1 end
                    function f:GetParent() return layer end
                    function f:GetObjectType() return "StatusBar" end
                    function f:GetChildren() return cover(f,2),cover(f,3),cover(f,4) end
                    f.visible = false
                end
                function layer:GetChildren() return roots["cast.focus"],roots["cast.player"],roots["cast.target"] end
            end
            for _, key in ipairs({"hud.cooldowns","hud.cooldownbars"}) do
                local function attach(holder)
                    local f, p = plain(0,0,1,1), anchors[key].point
                    function f:GetPoint() return p, holder, p, 0, 0 end
                    return f
                end
                local frameName = key == "hud.cooldowns" and "BuffIconCooldownViewer" or "BuffBarCooldownViewer"
                expose(frameName, attach(attach(root(key, "core"))))
            end
            data = clone(source)
            local positions = {}
            if name == "classic" then data.layout = positions else data.layouts[name] = positions end
            if custom then
                for i, key in ipairs({"unit.player","hud.cooldownbars"}) do
                    local f = roots[key]
                    f.x, f.y = rect.left+50, rect.top-220*i
                    positions[key] = {zone="Screen", point="BOTTOMLEFT", relPoint="BOTTOMLEFT", x=f.x, y=f.y}
                end
            end
            local projected = {}
            if arg[3] == "0.8.7" or arg[3] == "0.8.8" then
                -- PlaceAll has reset both pieces but DPP still needs to
                -- read the unmodified small bars on the next frame.
                for i=1,2 do
                    dpp:RefreshCooldowns()
                    for key, f in pairs(roots) do
                        local x, y, w, h = f:GetRect()
                        if positions[key] then
                            near(x,positions[key].x); near(y,positions[key].y)
                        elseif key == "hud.cooldowns" or key == "hud.cooldownbars" then
                            assert(x >= rect.left-.01 and x+w <= rect.right+.01, name.." early "..key.." "..x)
                            if projected[key] then near(x,projected[key].x); near(y,projected[key].y) end
                            projected[key] = {x=x,y=y}
                        else
                            near(x,input[key][1]); near(y,input[key][2])
                        end
                    end
                end
                projected = {}
            end
            moverSession(function(m)
                for _, moving in ipairs({false,true,true,false}) do
                    assert(dpp:RefreshPreset(moving))
                    for key, f in pairs(roots) do
                        local x, y, w, h = f:GetRect()
                        assert(x >= rect.left-.01 and y >= rect.bottom-.01 and x+w <= rect.right+.01
                            and y+h <= rect.top+.01, name.." "..key.." "..x..","..y)
                        local old = positions[key] or projected[key]
                        if old then near(x,old.x); near(y,old.y) end
                        projected[key] = {x=x,y=y}
                        if key == "bar.main" then near(x+w/2, rect.left+rect.width/2) end
                        if (name == "compact" or name == "bottom" or name == "role_tank")
                            and anchors[key].relative == "TOPLEFT"
                            and (key == "unit.focus" or key == "unit.focustarget" or key == "cast.focus") then
                            near(y+h, rect.top+anchors[key].y)
                        end
                        if moving and (positions[key] or math.abs(x-input[key][1]) > 1 or math.abs(y-input[key][2]) > 1) then
                            local p = assert(m.cache[key], key)
                            local px, py = addon.API.GetBridgeNamespace("HUD").PointOrigin(p.point,x,y,x+w,y+h)
                            near(p.x,px); near(p.y,py)
                        end
                    end
                end
            end)
            -- Normal profiles go back to DPP on the return to single.
            rect.isSpanned = false
            assert(dpp:RefreshPreset(false))
            rect.isSpanned = true
            for key, f in pairs(roots) do
                near(f.x, positions[key] and positions[key].x or input[key][1])
                near(f.y, positions[key] and positions[key].y or input[key][2])
            end
            for key, record in pairs(prior) do _G[key] = record.value end
            api.Modules, api.Elements, data, api.Choice = modules, registered, source, choice
            UIParent.GetChildren, UIParent.GetFrameLevel = children, level
        end
        local names = {"classic", "centered", "bottom", "side", "focused", "compact"}
        if fullReplay then
            for _, key in ipairs({"role_healer", "role_damage", "role_tank"}) do names[#names+1] = key end
        end
        for _, span in ipairs({{4000, 2560, 6}, {4000, 2560, 1120}, {5120, 1440, 0}}) do
            local sw, sh, bottom = unpack(span)
            function GetPhysicalScreenSize() return sw, sh end
            function api:Screen() return {width = sw, height = sh, aspect = sw == 5120 and "32:9" or "16:10"} end
            for _, px in ipairs({1, 1.2, 1.21875}) do
                for _, x in ipairs({0, sw - 2560}) do
                    rect.left, rect.right, rect.bottom, rect.top = x/px, (x+2560)/px, bottom/px, (bottom+1440)/px
                    rect.width, rect.height = 2560/px, 1440/px
                    rect.screenWidth, rect.screenHeight = sw/px, sh/px
                    for _, name in ipairs(names) do
                        role = name:match("^role_(.+)$")
                        template = role and "centered" or name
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
                        if fullReplay then
                            project(name, input, anchors, false)
                            project(name, input, anchors, true)
                        end
                    end
                end
            end
        end
        print("PASS: stock DPP " .. arg[3] .. " solver and Offhand preview, portrait and dual landscape, two sides, three scales")
        if fullReplay then
            -- The provider sees the entire canvas. Reuse an identical
            -- stock solve across Offhand sides and alignments, rebuilding
            -- fresh frames and real profile buckets on each projection.
            local cache, count, narrow = {}, 0, 0
            dofile("tests/support/display-matrix.lua")(function(span, _, label, side, pixel)
                for k, value in pairs(span) do rect[k] = value end
                local sw, sh = math.floor(span.screenWidth/pixel+.5), math.floor(span.screenHeight/pixel+.5)
                function GetPhysicalScreenSize() return sw, sh end
                count = count+1
                if span.width < 1101 then narrow = narrow+1 end
                for _, name in ipairs(names) do
                    role = name:match("^role_(.+)$")
                    template = role and "centered" or name
                    local id = table.concat({name,sw,sh,pixel},":")
                    cache[id] = cache[id] or {solve(name,sw,sh,1/pixel)}
                    local input, anchors, aspect = unpack(cache[id])
                    function api:Screen() return {width=sw,height=sh,aspect=aspect} end
                    for _, custom in ipairs({false,true}) do
                        local ok, reason = pcall(project, name, input, anchors, custom)
                        assert(ok, label.." "..name.." custom="..tostring(custom).." "..tostring(reason))
                    end
                end
            end)
            print(("PASS: %d DPP layouts x %d spans (%d narrow) x stock and saved = %d sessions, play, Move Frames and release")
                :format(#names,count,narrow,#names*count*2))
        end
        role = nil
    end
end
-- DPP 0.8.5 keeps modules enabled on its Forever cards. Exercise both
-- ownership signatures and the actual systems used to generate a layout.
do
    local savedAPI, timer, main, minimap = DefaultUIPlusPlus, C_Timer, MainActionBar, MinimapCluster
    C_Timer, MainActionBar, MinimapCluster = nil, {}, {}
    local oldVersion, oldStatus = versions.DefaultUIPlusPlus, versions.DefaultUIPlusPlus_StatusBars
    versions.DefaultUIPlusPlus = "v0.8.5"
    local source = {
        actionbars = {foreverBars = true, foreverMenu = false},
        statusbars = {forever = true},
        minimap = {forever = true},
        unitframes = {frames = {}},
        groupframes = {showGrid = true, showParty = true, partyFrames = "forever", raidFrames = "forever"},
        chat = {forever = true}, windows = {forever = true},
    }
    local function session(override)
        local values, elements, events = clone(source), {actionbars = {{key="bar.micro"}, {key="bar.bags"}}}, {}
        local function no() return false end
        local mock = {
            Modules = function()
                local list = {}
                for key in pairs(values) do list[#list+1] = {key = key, state = "enabled"} end
                return list
            end,
            On = function(_, event, callback) events[event] = callback end,
            Trying = no, Unsaved = no, ReloadWanted = no,
            Elements = function(_, key) return elements[key] or {} end,
            Values = function(_, key) return values[key] end,
        }
        if override then override(mock, values, elements) end
        DefaultUIPlusPlus = {OptionsAPI = function() return mock end}
        local isolated = {isForever = true, db = {enabled=true}}
        local registry = dofile("tests/support/core-bridges.lua").Load(isolated, {
            "Core/HUDCompatibility.lua", "Bridges/DefaultUIPlusPlus/Bridge.lua",
        })
        registry:GetRoleOwners("hud.layoutSignature")
        return registry, events, values, elements, isolated.HUDCompatibility
    end
    local roles = {"hud.actionBars","hud.statusBars","hud.minimap","hud.unitFrames","hud.groupFrames","hud.partyFrames"}
    local function verify(registry, owns)
        for _, role in ipairs(roles) do assert(registry:HasRole(role) == owns, role) end
        assert(registry:HasRole("hud.chat") and registry:HasRole("hud.objectiveTracker"))
    end
    local registry, events, values, elements, policy = session()
    verify(registry, false)
    assert(not registry:HasRole("hud.defaultCooldownViewer"))
    assert(not registry:HasRole("hud.modernRoots"), "do not claim native stacks without a reviewed DPP provider")
    assert(#registry:GetRoleOwners("hud.layoutSignature") == 2)
    assert(not policy.IsExternallyOwnedEditModeSystem({system=2, systemIndex=1}))
    assert(not policy.IsExternallyOwnedEditModeSystem({system=1, systemIndex=1}))
    -- Only the module's next OnEnable can change the Forever bar claim.
    values.actionbars.foreverBars = false
    events.MODULE_STATE_CHANGED("actionbars", "pendingReload")
    events.PROFILE_CHANGED()
    events.MODULE_STATE_CHANGED("actionbars", "enabled")
    verify(registry, false)
    events.MODULE_STATE_CHANGED("actionbars", "off")
    events.MODULE_STATE_CHANGED("actionbars", "enabled")
    assert(registry:HasRole("hud.actionBars") and registry:HasRole("report.actionBars"))
    local oldViewer = Enum.EditModeSystem.CooldownViewer
    Enum.EditModeSystem.CooldownViewer = 999
    assert(policy.IsExternallyOwnedEditModeSystem({system=999, isInDefaultPosition=true}))
    assert(not policy.IsExternallyOwnedEditModeSystem({system=999, isInDefaultPosition=false}))
    Enum.EditModeSystem.CooldownViewer = oldViewer
    -- A unit or grid can be claimed immediately. Dropping that registration
    -- does not prove the secure claim was released.
    events.CLAIM_CHANGED("castbar")
    assert(not registry:HasRole("hud.unitFrames"))
    events.CLAIM_CHANGED("player")
    events.CLAIM_CHANGED("raid")
    elements.unitframes, elements.groupframes = {{key="unit.player"}}, {{key="group.raid"}}
    events.LAYOUT_ELEMENTS_CHANGED()
    assert(policy.IsExternallyOwnedEditModeSystem({system=1, systemIndex=1}))
    assert(registry:HasRole("hud.groupFrames"))
    elements.unitframes, elements.groupframes = {}, {}
    events.LAYOUT_ELEMENTS_CHANGED()
    assert(registry:HasRole("hud.unitFrames") and registry:HasRole("hud.partyFrames"))
    verify(session(function(_, v, e)
        e.actionbars = {{key="bar.main"}}
        v.statusbars.forever, v.minimap.forever = false, false
        v.unitframes.frames, v.groupframes.showParty = {"target"}, false
    end), true)
    for _, method in ipairs({"Trying","Unsaved","ReloadWanted"}) do
        verify(session(function(a) a[method] = function() return true end end), true)
    end
    verify(session(function(a) a.Values = function() error("provider failure") end end), true)
    verify(session(function(a) a.Elements = nil end), true)
    versions.DefaultUIPlusPlus_StatusBars = "v0.8.4"
    assert(session():HasRole("hud.statusBars"))
    versions.DefaultUIPlusPlus = "v0.8.4"
    verify(session(), true)
    versions.DefaultUIPlusPlus, versions.DefaultUIPlusPlus_StatusBars = oldVersion, oldStatus
    DefaultUIPlusPlus, C_Timer, MainActionBar, MinimapCluster = savedAPI, timer, main, minimap
end
print("PASS: suite preview, verified activation, stale review, inactive fallback and DPP bar centering")
