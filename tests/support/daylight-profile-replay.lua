-- Run through scripts/test-hud-profile-providers.py with --daylight-addons.
-- The runner supplies reviewed vendor modules. Storage, the layout codec,
-- Blizzard frames and the secondary talent set are simulated in memory.
local setup = assert(loadfile(arg[1] .. "/tests/bridge-daylightui-layout.lua"))("daylight-replay")

local function replay(left, bottom, width, height, dx, dy)
    local rect = {left = left, bottom = bottom, right = left + 2560, top = bottom + 1440,
        width = 2560, height = 1440, screenWidth = width, screenHeight = height, isSpanned = true}
    local original = {general = {scale = 1}, modules = {}, positions = {box = {20, 30}}}
    local root = {profileData = {Main = original}}
    local char = {profile = "Main", specProfiles = {"Main", "Main"}}
    local current = "Main"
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
        local function layout(name, kind)
            -- The game decodes raw coordinates without calling the vendor's Anchor hook.
            local bar = {system = 0, systemIndex = 1, isInDefaultPosition = false,
                anchorInfo = {point = "BOTTOM", relativePoint = "BOTTOM",
                    relativeTo = "UIParent", offsetX = 0, offsetY = 26}}
            return {layoutName = name, layoutType = kind,
                systems = {bar, {system = 99, isInDefaultPosition = true}}}
        end
        EditModeManagerFrame = {accountSettings = {}, IsShown = function() return false end}
        EditModePresetLayoutManager = {GetCopyOfPresetLayouts = function()
            return {layout("Modern", 0), layout("Classic", 0)}
        end}
        Constants = {EditModeConsts = {EditModeMaxLayoutsPerType = 2}}
        local info = {activeLayout = 3, layouts = {layout(em.Name("Main"), 1), layout("Personal", 2)}}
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
    end

    local ns, env = setup({gameRect = rect, guardedProfiles = true, before = {vendor}})
    local function apply()
        SlashCmdList.OFFHANDDAYLIGHTUI("apply")
        assert(env.popup == "OFFHAND_DAYLIGHTUI_APPLY")
        StaticPopupDialogs.OFFHAND_DAYLIGHTUI_APPLY.OnAccept()
        env.popup = nil
    end
    local em, profiles = DaylightUI.EditMode, DaylightUI.Profiles
    local name = "Main Offhand"
    ns.Ask()
    StaticPopupDialogs.OFFHAND_DAYLIGHTUI_APPLY.OnAlt()
    assert(ns.DB().dismissedRect == ns.signature() and writes == 0 and activations == 0)
    assert(#profiles.Names() == 1 and profiles.Chosen(2) == current and env.reloads == 0)
    env.popup = nil
    apply()
    assert(writes == 1 and env.reloads == 1 and em.IsActive(name), table.concat(env.chat, "\n"))
    assert(profiles.Chosen(2) == name and profiles.Chosen(1) == "Main" and char.profile == "Main")
    local box = root.profileData[name].positions.box
    assert(box ~= original.positions.box and box[1] == 20 and box[2] == 30)
    local saved = C_EditMode.GetLayouts().layouts
    assert(#saved == 3 and saved[3].layoutName == "Personal")
    assert(saved[1].systems[1].anchorInfo.offsetX == 0 and saved[1].systems[2].isInDefaultPosition)
    local main, extra = saved[2].systems[1].anchorInfo, saved[2].systems[2].anchorInfo
    assert(main.offsetX == dx and main.offsetY == dy + 26)
    assert(extra.offsetX == dx + 25 and extra.offsetY == dy + 100)

    assert(ns.DB().dismissedRect == nil)
    current = profiles.Chosen(2)
    assert(not ns.layoutStale())
    apply()
    assert(writes == 1 and activations == 1 and env.reloads == 1)
    current = "Main"
    profiles.Assign(2, current)
    assert(em.UseProfile(current))
    apply()
    assert(em.IsActive(name) and profiles.Chosen(2) == name and env.reloads == 2 and writes == 1)
    profiles.Assign(2, current)
    assert(em.UseProfile(current))
    ns.DB().profiles = nil
    apply()
    assert(activations == 4 and writes == 1 and #profiles.Names() == 2 and em.IsActive(current))
    assert(env.chat[#env.chat]:find("no room", 1, true))
    assert(profiles.Chosen(2) == current and env.reloads == 2)
end

-- Coordinates here are synthetic UI units, with Mainhand left, right and above.
replay(0, 0, 5120, 1440, -1280, 0)
replay(1440, 6, 4000, 2560, 720, 6)
replay(0, 6, 4000, 2560, -720, 6)
replay(0, 1440, 2560, 2880, 0, 1440)
print("PASS: DaylightUI " .. arg[2] .. " dismissal, copy, offsets, spec isolation, reuse and capacity on four mock spans")
