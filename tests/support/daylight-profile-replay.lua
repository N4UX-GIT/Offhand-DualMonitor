-- Run through scripts/test-hud-profile-providers.py with --daylight-addons.
-- The runner supplies reviewed vendor modules. Storage, the layout codec,
-- Blizzard frames and the secondary talent set are simulated in memory.
local setup = assert(loadfile(arg[1] .. "/tests/bridge-daylightui-layout.lua"))("daylight-replay")

-- DaylightUI 3.0.2 Movers.lua. The DPS/Tank preset leaves these positions
-- unsaved so the mover uses the built-in defaults instead.
local defaults = {
    ["unitframes.player"] = {-207.78, -303.89}, ["unitframes.target"] = {207.78, -303.89},
    ["unitframes.focus"] = {687.78, -176.11}, ["unitframes.pet"] = {-256.11, -352.22},
    ["buffs.buff"] = {496.11, 543.89},
}

local function replay(left, bottom, width, height, dx, dy, role, w, h, scale)
    w, h = w or 2560, h or 1440
    local rect = {left = left, bottom = bottom, right = left + w, top = bottom + h,
        width = w, height = h, screenWidth = width, screenHeight = height, isSpanned = true}
    local reference
    local original = {general = {scale = 1}, modules = {}, positions = {box = {20, 30}}}
    local base = role or "Main"
    local root = {profileData = {[base] = original}}
    local char = {profile = base, specProfiles = {base, base}}
    local current = base
    local writes, activations = 0, 0
    local function noop() end
    local function copy(t)
        if type(t) ~= "table" then return t end
        local r = {}
        for k, v in pairs(t) do r[k] = copy(v) end
        return r
    end

    local function vendor()
        UIParent.width, UIParent.height = rect.screenWidth, rect.screenHeight
        local d = DaylightUI
        d.L = setmetatable({}, {__index = function(_, k) return k end})
        d.Style, d.Options = {SIZE = {}}, {RegisterPage = function(t) return t end}
        d.RegisterEvent, d.RegisterCommand = noop, noop
        d.SafeCall = function(fn, ...) fn(...); return true end
        d.DB = {
            DEFAULT = "DPS/Tank", GENERAL_DEFAULTS = {},
            Root = function() return root end,
            ActiveName = function() return current end,
            Active = function() return root.profileData[current] end,
            Character = function() return char end,
            Fill = function(t) return t end, RunUpgrades = noop,
            Saved = function(n) return root.profileData[n] ~= nil end,
            DualSpec = function() return true end, SpecGroup = function() return 2 end,
            PadUI = function() return false end,
        }
        strtrim = function(s) return s:match("^%s*(.-)%s*$") end
        loadEditMode("DaylightUI", d)
        loadEditModeBase("DaylightUI", d)
        loadProfiles("DaylightUI", d)
        local em = d.EditMode
        local bars = {}
        loadExtra(d, {Shape = {Defaults = function()
            return {extra = {point = "BOTTOM", x = 25, y = 100}}
        end}}, bars)
        em.Add("extra", bars.FillExtra, bars.ExtraCurrent)
        Enum.EditModeSystem.ExtraAbilities = 99
        if role then
            Enum.EditModeSystem.UnitFrame = 20
            Enum.EditModeUnitFrameSystemIndices = {Player = 1, Target = 2, Focus = 3, Pet = 4}
            Enum.EditModeSystem.AuraFrame = 21
            Enum.EditModeSystem.LootFrame = 22
            Enum.EditModeSystem.MicroMenu = 23
            Enum.EditModeSystem.RaidWarning = 24
            d.Movers.DefaultSpot = noop
            d.Movers.DEFAULTS = copy(defaults)
        end
        local function layout(name, kind)
            -- The game decodes raw coordinates without calling the vendor's Anchor hook.
            local bar = {system = 0, systemIndex = 1, isInDefaultPosition = false,
                anchorInfo = {point = "BOTTOM", relativePoint = "BOTTOM",
                    relativeTo = "UIParent", offsetX = 0, offsetY = 26}}
            local systems = {bar, {system = 99, isInDefaultPosition = true}}
            if role then
                local function stock(system, index, anchor, x, y, relative)
                    systems[#systems + 1] = {system = system, systemIndex = index, isInDefaultPosition = true,
                        anchorInfo = {point = anchor, relativePoint = anchor,
                            relativeTo = relative or "UIParent", offsetX = x, offsetY = y}}
                end
                stock(20, 1, "CENTER", -275, -180)
                stock(20, 2, "CENTER", 275, -180)
                stock(20, 4, "BOTTOMRIGHT", 10, -12, "PlayerFrame")
                stock(21, 1, "TOPRIGHT", -120, -18)
                stock(22, 1, "TOPLEFT", 12, -140)
                stock(23, 1, "BOTTOMRIGHT", -8, 8)
                stock(24, 1, "TOP", 0, -100)
            end
            return {layoutName = name, layoutType = kind, systems = systems}
        end
        EditModeManagerFrame = {accountSettings = {}, IsShown = function() return false end}
        EditModePresetLayoutManager = {GetCopyOfPresetLayouts = function()
            return {layout("Modern", 0), layout("Classic", 0)}
        end}
        Constants = {EditModeConsts = {EditModeMaxLayoutsPerType = 2}}
        local info = {activeLayout = 3, layouts = {layout(em.Name(base), 1), layout("Personal", 2)}}
        C_EditMode.ConvertStringToLayoutInfo = function(text)
            assert(text == em.BASE and #text > 100)
            return layout("Bundled", 1)
        end
        C_EditMode.GetLayouts = function() return copy(info) end
        C_EditMode.SaveLayouts = function(saved)
            assert(saved.layouts[1].layoutName == "Modern" and saved.layouts[2].layoutName == "Classic")
            info.layouts = {unpack(saved.layouts, 3)}
            writes = writes + 1
        end
        C_EditMode.SetActiveLayout = function(index)
            info.activeLayout = index
            activations = activations + 1
        end
        if role then
            -- Use the actual provider's preset generator. Never read or
            -- change profile data outside this isolated Lua process.
            d.DB.NonLatinClient = function() return false end
            d.DB.StandardStart = function() return {} end
            d.Movers.Width = function() return UIParent.width end
            UIParent.width, UIParent.height = rect.width, rect.height
            function UIParent:GetEffectiveScale() return 768 / rect.height end
            reference = assert(d.Profiles.ReadyData(base))
            UIParent.width, UIParent.height = rect.screenWidth, rect.screenHeight
            function UIParent:GetEffectiveScale() return scale end
            original = assert(d.Profiles.ReadyData(base))
            original.positions.box = {20, 30}
            root.profileData[base] = original
        end
    end

    local ns, env = setup({gameRect = rect, guardedProfiles = true, before = {vendor}})
    local function apply()
        SlashCmdList.OFFHANDDAYLIGHTUI("apply")
        assert(env.popup == "OFFHAND_DAYLIGHTUI_APPLY")
        StaticPopupDialogs.OFFHAND_DAYLIGHTUI_APPLY.OnAccept()
        env.popup = nil
    end
    local em, profiles = DaylightUI.EditMode, DaylightUI.Profiles
    local name = base .. " Offhand"
    ns.Ask()
    StaticPopupDialogs.OFFHAND_DAYLIGHTUI_APPLY.OnAlt()
    assert(ns.DB().dismissedRect == ns.signature() and writes == 0 and activations == 0)
    assert(#profiles.Names() == 1 and profiles.Chosen(2) == current and env.reloads == 0)
    env.popup = nil
    apply()
    assert(writes == 1 and env.reloads == 1 and em.IsActive(name), table.concat(env.chat, "\n"))
    assert(profiles.Chosen(2) == name and profiles.Chosen(1) == base and char.profile == base)
    local box = root.profileData[name].positions.box
    assert(box ~= original.positions.box and box[1] == 20 and box[2] == 30)
    local saved = C_EditMode.GetLayouts().layouts
    assert(#saved == 3 and saved[3].layoutName == "Personal")
    assert(saved[1].systems[1].anchorInfo.offsetX == 0 and saved[1].systems[2].isInDefaultPosition)
    local main, extra = saved[2].systems[1].anchorInfo, saved[2].systems[2].anchorInfo
    -- Offhand rounds UIParent anchor deltas to a tenth of a UI unit.
    local function near(a, b) return math.abs(a - b) < .051 end
    assert(near(main.offsetX, dx) and near(main.offsetY, dy + 26))
    assert(near(extra.offsetX, dx + 25) and near(extra.offsetY, dy + 100))

    assert(ns.DB().dismissedRect == nil)
    current = profiles.Chosen(2)
    assert(not ns.layoutStale())
    if role then
        assert(ns.standardProfile() == name and ns.UsesModernRoots())
        local function shifted(index, x, y, relative)
            local source = saved[1].systems[index].anchorInfo
            local placed = saved[2].systems[index].anchorInfo
            assert(placed.relativeTo == (relative or "UIParent"))
            assert(near(placed.offsetX, source.offsetX + x) and near(placed.offsetY, source.offsetY + y),
                "native " .. index)
        end
        local right, top = rect.right - width, rect.top - height
        shifted(3, dx, (bottom + top) / 2)
        shifted(4, dx, (bottom + top) / 2)
        shifted(5, 0, 0, "PlayerFrame")
        shifted(6, right, top)
        shifted(7, left, top)
        shifted(8, right, bottom)
        shifted(9, dx, top)

        local function mover(key, pos)
            local frame = CreateFrame("Frame", nil, UIParent)
            frame.width, frame.height = 100, 50
            function frame:GetEffectiveScale() return scale * 1.25 end
            function frame:GetCenter()
                local _, relative, _, x, y = self:GetPoint()
                local mx = relative == ns.area and left + rect.width / 2 or width / 2
                local my = relative == ns.area and bottom + rect.height / 2 or height / 2
                return mx / 1.25 + x, my / 1.25 + y
            end
            DaylightUI.Movers.Register(frame, key, "", nil)
            frame:SetPoint("CENTER", UIParent, "CENTER", pos[1] / 1.25, pos[2] / 1.25)
            env.on.MoverApplied(key)
            env.on.MoverApplied(key)
            local x, y = frame:GetCenter()
            return x * 1.25 - left - rect.width / 2, y * 1.25 - bottom - rect.height / 2
        end
        if role == "Healer" then
            local party = root.profileData[name].modules.UnitFrames.party
            assert(party.direction == "rows" and party.width == 60 and not party.hideSelf)
            local tested = 0
            for key in pairs(profiles.PRESET_POSITIONS.Healer) do
                local spot = reference.positions[key]
                local saved = root.profileData[name].positions[key]
                local initialX, initialY = saved[1], saved[2]
                local x, y = mover(key, saved)
                assert(math.abs(x - spot[1]) < .01 and math.abs(y - spot[2]) < .01, key)
                assert(saved ~= original.positions[key] and saved[1] == initialX and saved[2] == initialY)
                tested = tested + 1
            end
            assert(tested == 6)
        else
            local function clamp(value, limit)
                return math.max(-limit, math.min(value, limit))
            end
            for key, spot in pairs(defaults) do
                assert(not reference.positions[key] and not root.profileData[name].positions[key])
                local x, y = mover(key, DaylightUI.Movers.DEFAULTS[key])
                assert(near(x, clamp(spot[1], (w - 125) / 2)), key)
                assert(near(y, clamp(spot[2], (h - 62.5) / 2)), key)
            end
        end
    end
    apply()
    assert(writes == 1 and activations == 1 and env.reloads == 1)
    current = base
    profiles.Assign(2, current)
    assert(em.UseProfile(current))
    apply()
    assert(em.IsActive(name) and profiles.Chosen(2) == name and env.reloads == 2 and writes == 1)
    profiles.Assign(2, current)
    assert(em.UseProfile(current))
    local copies = ns.DB().profiles
    ns.DB().profiles = nil
    apply()
    assert(activations == 4 and writes == 1 and #profiles.Names() == 2 and em.IsActive(current))
    assert(env.chat[#env.chat]:find("no room", 1, true))
    assert(profiles.Chosen(2) == current and env.reloads == 2)
    if role then
        -- At the native account limit, return to the provider's original
        -- full-window row. No SaveLayouts, copy registration or spec leak.
        ns.DB().profiles = copies
        env.addon.isForever = true
        profiles.Assign(2, name)
        assert(em.UseProfile(name))
        current, env.spanned = name, false
        UIParent.width, UIParent.height = w, h
        assert(ns.layoutStale() and not ns.UsesModernRoots())
        apply()
        assert(profiles.Chosen(2) == base and em.IsActive(base) and env.reloads == 3, table.concat(env.chat, "\n"))
        current = base
        assert(not ns.layoutStale() and not copies[ns.signature()])
        apply()
        assert(env.reloads == 3 and ns.DB().profiles == copies)
        env.spanned = true
        UIParent.width, UIParent.height = width, height
        assert(ns.layoutStale())
        apply()
        assert(profiles.Chosen(2) == name and em.IsActive(name) and env.reloads == 4)
        assert(profiles.Chosen(1) == base and root.profileData[base] == original and writes == 1)
    end
end

-- Coordinates here are synthetic UI units, with Mainhand left, right and above.
replay(0, 0, 5120, 1440, -1280, 0)
replay(1440, 6, 4000, 2560, 720, 6)
replay(0, 6, 4000, 2560, -720, 6)
replay(0, 1440, 2560, 2880, 0, 1440)
print("PASS: DaylightUI " .. arg[2] .. " dismissal, copy, offsets, spec isolation, reuse and capacity on four mock spans")
if arg[2] == "3.0.2" or arg[2] == "3.0.3" then
    local count = 0
    dofile(arg[1] .. "/tests/support/display-matrix.lua")(function(rect, scale, label)
        local dx = rect.left + (rect.width - rect.screenWidth) / 2
        for _, role in ipairs({"DPS/Tank", "Healer"}) do
            local ok, err = pcall(replay, rect.left, rect.bottom, rect.screenWidth, rect.screenHeight,
                dx, rect.bottom, role, rect.width, rect.height, scale)
            assert(ok, label .. " " .. role .. " " .. tostring(err))
            count = count + 1
        end
    end)
    print(("PASS: %d ready-made DPS/Tank and Healer copies against single-window references on %d mock spans")
        :format(count, count / 2))
end
