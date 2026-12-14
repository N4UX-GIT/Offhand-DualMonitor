-- Driven by scripts/test-hud-profile-providers.py with pinned vendor sources.
-- No SavedVariables, actual WoW frames, AceDB, migration history or game codec.
assert(_VERSION == "Lua 5.1", "the profile replay requires Lua 5.1")
local addon = {isForever = true}
dofile("tests/support/core-bridges.lua").Load(addon, {
    "Bridges/Shared/HUDGeometry.lua", "Bridges/Shared/HUDPreview.lua", "Bridges/Shared/HUDProfiles.lua",
    "Bridges/DefaultUIPlusPlus/Layout.lua", "Bridges/ElvUI/Layout.lua",
})
local function copy(t)
    if type(t) ~= "table" then return t end
    local result = {}
    for k, v in pairs(t) do result[k] = copy(v) end
    return result
end

do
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
    local C_AddOns = { GetAddOnMetadata = function() return "v0.8.2" end }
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
    print("PASS DefaultUI++ 0.8.2: bridge import, sibling replacement, preset markers, invalid offset")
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
    function E.data:GetProfiles() return {"Original", "Fit"} end
    function E.data:GetCurrentProfile() return E.db == original and "Original" or "Offhand HUD" end
    function E.data:SetProfile(k) E.db = ElvDB.profiles[k]; self.profile = E.db end
    E.data:SetProfile("Original")
    addon.L = {HUD_PROFILE_FILTERED = "%d %s"}
    local adapter = addon.API.GetBridgeNamespace("ElvUI").Transfer
    local job = assert(adapter:Prepare({profile = "Original", engine = E}, {{map = {key = name},
        position = {point = "BOTTOMLEFT", relative = "ElvUIParent", relPoint = "BOTTOMLEFT", x = 100, y = 200}}}))
    assert(job.warning and job.apply())
    E:SetMoverPoints(name)
    assert(tonumber(point[4]) == 100 and not original.movers[name])
    print("PASS ElvUI 16.04: bridge import, filtered settings, layout default, mover override and fallback")
end
