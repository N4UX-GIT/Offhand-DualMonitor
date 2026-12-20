-- Driven by scripts/test-hud-profile-providers.py with pinned vendor sources.
-- No SavedVariables, actual WoW frames, AceDB, migration history or game codec.
assert(_VERSION == "Lua 5.1", "the profile replay requires Lua 5.1")
local addon = {isForever = true}
local bridges = dofile(arg[1] .. "/tests/support/core-bridges.lua")
bridges.Load(addon, {
    "Bridges/Shared/HUDGeometry.lua", "Bridges/Shared/HUDPreview.lua", "Bridges/Shared/HUDProfiles.lua",
    "Bridges/DefaultUIPlusPlus/Layout.lua", "Bridges/ElvUI/Layout.lua",
})
local function copy(t)
    if type(t) ~= "table" then return t end
    local result = {}
    for k, v in pairs(t) do result[k] = copy(v) end
    return result
end

for _, version in ipairs({"v0.8.2", "v0.8.4", "v0.8.5", "v0.8.7"}) do
    local function placement(x)
        return { zone = "Screen", point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = x, y = 140 }
    end
    local source = {
        layout = { ["unit.player"] = placement(30) },
        layouts = {
            centered = { ["unit.player"] = placement(60) },
            role_healer = { ["unit.target"] = placement(120) },
        },
        style = { ["layout.centered"] = { custom = true }, ["given.test"] = "old" },
        modules = { UnitFrames = { enabled = true } },
        migrations = { current = true },
    }
    local saved, token = {}, 0
    local function identity(v) return v end
    local codec = {
        serialize = function(v)
            token = token + 1
            saved[tostring(token)] = copy(v)
            return tostring(token)
        end,
        deserialize = function(s) return copy(saved[s]) end,
        compress = identity, decompress = identity, encode = identity, decode = identity,
    }
    local profiles = { Original = source }
    local ns = {
        Pure = { Migrations = { Copy = copy } },
        Compat = { Encoding = { Codec = function() return codec end } },
        Diag = { Record = function() end },
        Modules = { List = function() return {} end },
        DB = {
            db = { profile = source },
            ProfileMigrations = function() return {} end,
            CleanProfileName = function(_, key) return key end,
            ProfileExists = function(_, key) return profiles[key] ~= nil end,
            CreateProfile = function(self, key, data)
                assert(not profiles[key])
                profiles[key], self.db.profile = data, data
                return true
            end,
        },
    }
    C_AddOns = { GetAddOnMetadata = function() return version end }
    -- LOAD Schema
    -- LOAD ProfileText
    -- LOAD Transfer
    local text = assert(ns.Transfer:Export({ modules = {}, positions = true, size = false }))
    local data = codec.deserialize(text:match("^DUI1:(.+)$"))
    assert(data.style and not data.style["layout.centered"])
    data.style, data.modules, data.layout = nil, nil, nil
    data.layouts.centered["unit.player"] = placement(1500)
    local function encode() return assert(ns.Pure.ProfileText.Encode(data, codec)) end
    local checked = assert(ns.Transfer:Check(encode()))
    assert(checked.positions == 1 and checked.failed == 0 and checked.skipped == 0)
    assert(not checked.size and #checked.modules == 0 and #checked.missing == 0)
    assert(not ns.Transfer:Import(encode(), "Original"))
    assert(ns.Transfer:Import(encode(), "Fit"))
    local fitted = profiles.Fit
    assert(fitted.layouts.centered["unit.player"].x == 1500)
    assert(fitted.layouts.role_healer["unit.target"].x == 120 and fitted.layout["unit.player"].x == 30)
    assert(fitted.modules.UnitFrames.enabled and fitted.style["layout.centered"].custom)
    assert(fitted.migrations.current and not fitted.style["given.test"])
    assert(source.style["given.test"] and source.layouts.centered["unit.player"].x == 60)

    -- A clean summary alone does not catch a missing sibling template.
    ns.DB.db.profile = source
    data.layouts.role_healer = nil
    assert(ns.Transfer:Check(encode()).positions == 1)
    assert(ns.Transfer:Import(encode(), "Incomplete"))
    assert(not profiles.Incomplete.layouts.role_healer and source.layouts.role_healer)
    data.layouts.centered["unit.player"].x = 10001
    assert(ns.Transfer:Check(encode()).skipped == 1)
    -- Exercise the production adapter against the same vendor implementation.
    ns.DB.db.profile = source
    DefaultUIPlusPlus = {OptionsAPI = function() return ns.Transfer end}
    function ns.Transfer:ProfileName() return ns.DB.db.profile == source and "Original" or "Offhand HUD" end
    function ns.Transfer:FreeProfileName() return "Offhand HUD" end
    ns.Transfer.ExportProfile, ns.Transfer.ImportProfile, ns.Transfer.CheckImport = ns.Transfer.Export, ns.Transfer.Import, ns.Transfer.Check
    C_EncodingUtil = {SerializeCBOR = codec.serialize, DeserializeCBOR = codec.deserialize,
        EncodeBase64 = identity, DecodeBase64 = identity, CompressString = identity, DecompressString = identity}
    local adapter = addon.API.GetBridgeNamespace("DefaultUIPlusPlus").Transfer
    local job = assert(adapter:Prepare({profile = "Original", template = "centered"},
        {{map = {key = "unit.player"}, position = placement(1500)}}))
    assert(job.apply() and profiles["Offhand HUD"].layouts.role_healer["unit.target"].x == 120)
    print("PASS DefaultUI++ " .. version .. ": bridge import, sibling replacement, preset markers, invalid offset")
end

do
    local name = "ElvUF_PlayerMover"
    local original = { gridSize = 44, general = { cropIcon = 3, keep = 2 },
        movers = { ElvUF_FocusCastbarMover = "TOPLEFT,ElvUF_Focus,BOTTOMLEFT,0,-1" } }
    local ElvDB = { profiles = { Original = original } }
    local E, D = { data = {}, CreatedMovers = {} }, {}
    local P = { unitframe = { units = {} }, gridSize = 32, general = { cropIcon = 1, keep = 1 } }
    function E:CopyTable(_, t) return copy(t) end
    function E.data:SetProfile(key) E.db = assert(ElvDB.profiles[key]) end
    local _G = { ElvUIParent = {}, ElvUF_Focus = {} }
    local find = string.find
    local function split(delim, s)
        local values = {}
        for v in s:gmatch("[^" .. delim .. "]+") do values[#values+1] = v end
        return unpack(values)
    end
    -- LOAD ElvUI
    local key, profile = D:GetProfileData("profile", "Original")
    assert(key == "Original" and not profile.gridSize and not profile.general.cropIcon)
    assert(profile.general.keep == 2 and profile.movers.ElvUF_FocusCastbarMover)
    local point
    local mover = { ClearAllPoints = function() end, SetPoint = function(_, ...) point = {...} end }
    E.CreatedMovers[name] = { mover = mover, originPoint = { "CENTER", "UIParent", "CENTER", 0, 0 } }
    E.LayoutMoverPositions = { ALL = { [name] = "BOTTOM,ElvUIParent,BOTTOM,-342,139" } }
    E.db = original
    E:SetMoverPoints(name)
    assert(tonumber(point[4]) == -342)
    profile.movers[name] = "BOTTOM,ElvUIParent,BOTTOM,378,139"
    D:SetImportedProfile("profile", "Fit", profile, false)
    assert(E.db == ElvDB.profiles.Fit and not original.movers[name] and original.gridSize == 44)
    E:SetMoverPoints(name)
    assert(point[2] == "ElvUIParent" and tonumber(point[4]) == 378)
    E.db.movers[name] = E.db.movers[name]:gsub(",", "\031")
    E:SetMoverPoints(name)
    assert(tonumber(point[4]) == 378)
    E.db.movers[name] = "TOP,Missing,TOP,20,20"
    E:SetMoverPoints(name)
    assert(point[1] == "CENTER" and point[2] == "UIParent")
    E.DF = {profile = P}
    function E:GetModule() return D end
    function E.data:GetProfiles()
        local names = {}
        for k in pairs(ElvDB.profiles) do names[#names + 1] = k end
        return names
    end
    function E.data:GetCurrentProfile() return self.current end
    function E.data:SetProfile(k)
        E.db = assert(ElvDB.profiles[k])
        self.current, self.profile = k, E.db
    end
    E.data:SetProfile("Original")
    addon.L = {HUD_PROFILE_FILTERED = "%d %s"}
    local adapter = addon.API.GetBridgeNamespace("ElvUI").Transfer
    local job = assert(adapter:Prepare({profile = "Original", engine = E}, {{map = {key = name},
        position = {point = "BOTTOMLEFT", relative = "ElvUIParent", relPoint = "BOTTOMLEFT", x = 100, y = 200}}}))
    assert(job.warning and job.apply())
    E:SetMoverPoints(name)
    assert(tonumber(point[4]) == 100 and not original.movers[name])
    print("PASS ElvUI 16.04: bridge import, filtered settings, layout default, mover override and fallback")

    -- Use the reviewed vendor importer and anchor reader together with
    -- Offhand's real Copy and fallback projections. Model a narrower parent
    -- inside a 4000 x 2560 span with the game on the right.
    E.data:SetProfile("Original")
    ElvDB.profiles["Offhand HUD"] = nil
    ElvUI = {E}
    addon.db = {enabled = true}
    InCombatLockdown = function() return false end
    C_AddOns = {GetAddOnMetadata = function(id) if id == "ElvUI" then return "16.04" end end}
    Enum = {EditModeSystem = {UnitFrame = 1, ActionBar = 2},
        EditModeUnitFrameSystemIndices = {Player = 1}, EditModeActionBarSystemIndices = {MainBar = 1}}
    Enum.EditModeLayoutType = {Account = 1, Character = 2}
    local layout = {layoutName = "Offhand Main - Tester", layoutType = 2, systems = {
        {system = 1, systemIndex = 1, anchorInfo = {point = "CENTER", relativePoint = "BOTTOMLEFT",
            relativeTo = "UIParent", offsetX = 2300, offsetY = 500}},
        {system = 2, systemIndex = 1, anchorInfo = {point = "BOTTOM", relativePoint = "BOTTOMLEFT",
            relativeTo = "UIParent", offsetX = 1280, offsetY = 0}},
        {system = 23, isInDefaultPosition = false, anchorInfo = {point = "TOPLEFT", relativePoint = "TOPLEFT",
            relativeTo = "UIParent", offsetX = 1037.8, offsetY = -802.9}},
    }}
    -- Exercise Offhand's ownership and save code, with the client boundary
    -- in memory. As in Forever, three presets precede the custom layouts.
    DefaultUIPlusPlus, Chattynator = nil, {}
    UnitName = function() return "Tester" end
    local ticket = {sourceName = "Modern", generatedName = layout.layoutName, generatedID = 5, ownerName = "Tester",
        geometrySignature = "span", ownershipSignature = "Chattynator:DefaultUIPlusPlus_ActionBars"
            .. ":DefaultUIPlusPlus_StatusBars:DefaultUIPlusPlus_UnitFrames:DefaultUIPlusPlus_GroupFrames"
            .. ":DefaultUIPlusPlus_Minimap:DefaultUIPlusPlus_Chat:DefaultUIPlusPlus_Windows"}
    OffhandCharDB = {mainhandLayout = ticket}
    local native = {activeLayout = 5, layouts = {
        {layoutName = "Offhand HUD - Blizzard", layoutType = 1, systems = {}}, copy(layout)}}
    local saves, notices = 0, 0
    Constants = {EditModeConsts = {EditModeMaxLayoutsPerType = 2}}
    C_EditMode = {
        GetLayouts = function() return copy(native) end,
        SaveLayouts = function(data)
            -- Forever retains the original combined ID until OnLayoutAdded.
            saves = saves + 1
            native.layouts = copy(data.layouts)
        end,
        OnLayoutAdded = function(id, activate, imported)
            assert(saves == 1 and id == 5 and activate == false and imported == false)
            notices = notices + 1
            if native.activeLayout >= id then native.activeLayout = native.activeLayout + 1 end
        end,
        SetActiveLayout = function() error("fallback must never select a layout") end,
    }
    -- Player is customized in the generated row. The unmodified suite bar
    -- still uses the full-screen preset, so it needs exactly one projection.
    local preset = copy(layout)
    preset.layoutName, preset.layoutType = "Modern", 0
    preset.systems[1].anchorInfo.offsetX = 600
    EditModePresetLayoutManager = {GetCopyOfPresetLayouts = function()
        return {copy(preset), {layoutName = "Classic"}, {layoutName = "Gamepad"}}
    end}
    addon.Mainhand = {}
    addon.MainhandGeometry = {
        GetCurrentRect = function()
            return {isSpanned = true, left = 1440, bottom = 0, right = 4000, top = 1440,
                width = 2560, height = 1440, screenWidth = 4000, screenHeight = 2560}
        end,
        Signature = function() return "span" end,
    }
    bridges.Load(addon, {
        "Core/HUDCompatibility.lua", "Core/MainhandCompatibility.lua", "Core/MainhandEditMode.lua",
        "Bridges/Chattynator/Bridge.lua", "Bridges/DefaultUIPlusPlus/Bridge.lua", "Bridges/ElvUI/Bridge.lua",
        "Locales/enUS.lua",
    })
    addon.Mainhand.GetRect = addon.MainhandGeometry.GetCurrentRect
    addon.Mainhand.GetGeometrySignature = addon.MainhandGeometry.Signature
    local function box(x, width, height)
        return {GetRect = function(self) return self.x or x, self.y or 0, width, height end,
            GetEffectiveScale = function() return 1 end, IsVisible = function() return true end}
    end
    UIParent = box(0, 4000, 2560)
    function UIParent:GetWidth() return 4000 end
    function UIParent:GetHeight() return 2560 end
    E.UIParent = box(600, 2800, 2560)
    function E.UIParent:GetName() return "ElvUIParent" end
    _G.ElvUIParent = E.UIParent
    local function addMover(id, width)
        local m = box(600, width, 40)
        function m:GetNumPoints() return 1 end
        function m:GetPoint() return "BOTTOMLEFT", E.UIParent, "BOTTOMLEFT", (self.x or 600)-600, self.y or 0 end
        function m:ClearAllPoints() self.x, self.y = nil, nil end
        function m:SetPoint(p, relative, rp, x, y)
            assert(p == "BOTTOMLEFT" and relative == "ElvUIParent" and rp == p)
            self.x, self.y = 600 + tonumber(x), tonumber(y)
        end
        E.CreatedMovers[id] = {mover = m, parent = m, originPoint = {"BOTTOMLEFT", "ElvUIParent", "BOTTOMLEFT", 0, 0}}
    end
    addMover(name, 200)
    addMover("ElvAB_1", 360)
    addMover("ElvAB_2", 360)
    assert(addon.Mainhand:GetCharacterSetupLayoutStatus().reason == "ownership")
    for _, direction in ipairs({"copy", "blizzard"}) do
        local blocked, _, context = adapter:Preview(direction)
        assert(context.block == "ELLESMERE_HUD_NEED_NATIVE" and not context.generated)
        for _, row in ipairs(blocked) do assert(not row.position and not row.anchor) end
    end
    local _, _, fit = adapter:Preview("fit")
    assert(not fit.block and saves == 0 and E.db == original and not ElvDB.profiles["Offhand HUD"])
    assert(ticket.ownershipSignature:find("DefaultUIPlusPlus_Windows$"))
    -- A different, already compatible character setup.
    ticket = copy(ticket)
    ticket.ownershipSignature = "ElvUI:Chattynator"
    UnitGUID = function() return "Player-test" end
    ticket.ownerGUID = UnitGUID()
    -- The native codec boundary is simulated. Preserve the customized
    -- player anchor so a fresh projection from Modern cannot pass.
    local decoded = 0
    C_EditMode.ConvertLayoutInfoToString = function(row)
        return "export " .. row.systems[1].anchorInfo.offsetX
    end
    C_EditMode.ConvertStringToLayoutInfo = function(text)
        decoded = decoded + 1
        if text == "export 2300" then return copy(layout) end
    end
    OffhandCharDB = {mainhandLayout = ticket}
    local rows, _, plan = adapter:Preview("copy")
    assert(rows[1].position.x == 1600 and rows[1].position.y == 480)
    assert(rows[2].position.x == 1940 and rows[2].position.y == 0)
    assert(rows[3].reason == "ELLESMERE_HUD_NO_ANCHOR")
    assert(plan.generatedActive and plan.characterOwned)
    local button = {SetText = function() end, Disable = function(self) self.disabled = true end}
    local dialog = {apply = button, status = {SetText = function(self, text) self.text = text end},
        ShowReview = function(self) self.displayed = true end}
    adapter:ReviewImport(dialog, {context = plan}, rows)
    assert(dialog.displayed and dialog.review and E.db == original and not ElvDB.profiles["Offhand HUD"])
    -- A new profile taking the proposed name between clicks forces another
    -- review. Neither the original nor the new name's owner can be replaced.
    local occupied = {gridSize = 17}
    ElvDB.profiles["Offhand HUD"] = occupied
    local function confirm()
        local refreshed, _, current = adapter:Preview("copy")
        adapter:ReviewImport(dialog, {context = current}, refreshed, dialog.review)
    end
    dialog.displayed = false
    confirm()
    assert(dialog.displayed and not button.disabled and E.db == original and not ElvDB.profiles["Offhand HUD 2"])
    confirm()
    assert(button.disabled and E.db == ElvDB.profiles["Offhand HUD 2"] and saves == 0)
    assert(ElvDB.profiles["Offhand HUD"] == occupied and occupied.gridSize == 17)
    assert(E.db ~= original and E.db.movers.ElvUF_FocusCastbarMover == original.movers.ElvUF_FocusCastbarMover)
    assert(not original.movers[name] and not original.movers.ElvAB_1 and not E.db.movers.ElvAB_2)
    E:SetMoverPoints(name)
    E:SetMoverPoints("ElvAB_1")
    local repeated = adapter:Preview("copy")
    assert(repeated[1].reason == "ELLESMERE_HUD_KEEP" and repeated[2].reason == "ELLESMERE_HUD_KEEP")
    local fallback, _, target = adapter:Preview("blizzard")
    assert(fallback[1].anchor and fallback[2].anchor and not fallback[3].anchor)
    assert(fallback[2].anchor.offsetX == 2720 and fallback[2].anchor.offsetY == 20)
    local save = addon.API.SaveHUDTransferFallback
    local ok, savedName = save(target, fallback)
    assert(ok and savedName == "Offhand HUD - Blizzard (2)" and saves == 1 and notices == 1)
    local saved, active = native.layouts[2], native.layouts[3]
    assert(#native.layouts == 3 and native.activeLayout == 6 and active.layoutName == layout.layoutName)
    assert(native.layouts[1].layoutName == "Offhand HUD - Blizzard" and #native.layouts[1].systems == 0)
    assert(active.layoutType == 2 and active.systems[2].anchorInfo.point == "BOTTOM"
        and active.systems[2].anchorInfo.offsetX == 1280)
    assert(saved.layoutName == savedName and saved.layoutType == 1)
    for i, row in ipairs({fallback[1], fallback[2]}) do
        local anchor = saved.systems[i].anchorInfo
        assert(anchor.relativeTo == "UIParent" and anchor.point == "CENTER"
            and anchor.offsetX == row.anchor.offsetX and anchor.offsetY == row.anchor.offsetY)
    end
    local again, _, after = adapter:Preview("blizzard")
    assert(after.generatedActive and after.characterOwned)
    local setup = addon.Mainhand:GetCharacterSetupLayoutStatus(true)
    assert(setup.ready and setup.name == layout.layoutName and #setup.choices == 1 and setup.choices[1].active)
    local reused, sameName = save(after, again)
    assert(reused and sameName == savedName and saves == 1, "reuse must work even at quota")
    E.CreatedMovers[name].mover.x = 2220
    local different, _, full = adapter:Preview("blizzard")
    local success, reason = save(full, different)
    assert(not success and reason == "maximum" and saves == 1 and notices == 1)
    assert(OffhandCharDB.mainhandLayout == ticket and ticket.generatedID == 5 and ticket.generatedName == layout.layoutName)
    assert(E.db == ElvDB.profiles["Offhand HUD 2"] and not original.movers[name])
    -- Forever reloaded an older character snapshot alongside the new account
    -- rows. The fallback now occupies the ID recorded for the lost layout.
    table.remove(native.layouts, 3)
    native.activeLayout = ticket.generatedID
    assert(native.layouts[native.activeLayout - 3].layoutName == savedName)
    local missing = addon.Mainhand:GetCharacterSetupLayoutStatus(true)
    assert(not missing.ready and not missing.available and missing.reason == "missing")
    for _, direction in ipairs({"copy", "blizzard"}) do
        local blocked, _, context = adapter:Preview(direction)
        assert(context.block == "ELLESMERE_HUD_NEED_NATIVE" and not context.generated)
        for _, row in ipairs(blocked) do assert(not row.position and not row.anchor) end
    end
    local stale, why = save(after, again)
    assert(not stale and why == "source" and saves == 1 and notices == 1)
    assert(native.layouts[2] == saved and OffhandCharDB.mainhandLayout == ticket)
    assert(decoded == 0 and OffhandCharDB.hudTransferBackup.original == "export 2300")
    C_EditMode.OnLayoutAdded = function(id, activate)
        assert(id == 6 and activate)
        native.activeLayout = id
    end
    -- Probe the preconditions without allowing a save.
    local write = C_EditMode.SaveLayouts
    C_EditMode.SaveLayouts = function() return false end
    local backup = OffhandCharDB.hudTransferBackup
    for _, field in ipairs({"ownerGUID", "geometrySignature", "ownershipSignature", "fallbackName", "fallback"}) do
        local prior = backup[field]
        backup[field] = "changed"
        assert(not addon.Mainhand:CreateOrUpdateEditModeLayout() and decoded == 0, field)
        backup[field] = prior
    end
    C_EditMode.SaveLayouts = write
    -- The active fallback can expose different frame bounds. Fitting the
    -- verified export again would move system 23, as observed on Forever.
    EditModeManagerFrame = {GetRegisteredSystemFrame = function(_, system)
        if system == 23 then
            return {GetWidth = function() return 570 end, GetHeight = function() return 40 end,
                GetEffectiveScale = function() return 1 end, GetName = function() return "NativeFrame" end}
        end
    end}
    local restored, restoredName = addon.Mainhand:CreateOrUpdateEditModeLayout()
    assert(restored and restoredName == layout.layoutName and decoded == 1 and saves == 2)
    assert(native.activeLayout == 6 and #native.layouts == 3 and native.layouts[3].layoutType == 2)
    assert(native.layouts[3].systems[1].anchorInfo.offsetX == 2300)
    assert(native.layouts[3].systems[3].anchorInfo.offsetX == 1037.8, "recovery must not refit the saved anchor")
    assert(native.layouts[2].layoutName == savedName and native.layouts[2].systems[1].anchorInfo.offsetX ==
        saved.systems[1].anchorInfo.offsetX and addon.Mainhand:GetCharacterSetupLayoutStatus().ready)
    print("PASS ElvUI fallback: explicit setup recovers the customized source after a character rollback")
    print("PASS ElvUI fallback: stale character ID cannot reuse an account row after relog")
    print("PASS ElvUI 16.04: DPP ownership guard, reviewed Copy, mover readback, repeat Copy")
    print("PASS ElvUI fallback: inactive account layout, active character retained, duplicate and quota checks")
end
