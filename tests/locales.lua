-- Load each dictionary independently: English fallback must not conceal omissions.
local locales = {"enUS","deDE","esES","esMX","frFR","itIT","koKR","ptBR","ruRU","zhCN","zhTW"}
local function dictionary(locale)
    GetLocale = function() return locale end
    local values = {}
    local addon = {L=setmetatable({}, {
        __index = values,
        __newindex = function(_, key, value)
            assert(values[key] == nil, locale .. ": duplicate definition of " .. key)
            values[key] = value
        end,
    })}
    assert(loadfile("Locales/"..locale..".lua"))("Offhand",addon)
    return values
end
local base = dictionary("enUS")
assert(base.FOREVER_PARTY_FRAME_RECOVERY_TEXT:find("Restore Window", 1, true)
        and base.FOREVER_PARTY_FRAME_RECOVERY_TEXT:find("/reload", 1, true),
    "Party Frame recovery must describe the reachable single-window workflow")
local function placeholders(text)
    local result={}
    text=text:gsub("%%%%","")
    for token in text:gmatch("%%[%d%.]*[sdfix]") do result[#result+1]=token end
    return table.concat(result,"|")
end
-- Menu paths must remain readable with the game's default fonts.
local navArrows = {"←", "↑", "→", "↓", "↔", "⇒", "➜"}
-- Players must be able to find the controls named in these instructions.
local referencedButtons = {
    WHATS_NEW_52_FOREVER_BODY = {"BTN_APPLY_SHORT"},
    WHATS_NEW_52_RETAIL_BODY = {"BTN_APPLY_SHORT"},
    WHATS_NEW_52_PAIR_BODY = {"MAINHAND_LAYOUT_CREATE", "LAYOUT_LIBRARY_ONE_NAME", "LAYOUT_LIBRARY_TWO_NAME"},
    WHATS_NEW_52_SWITCH_BODY = {"LAYOUT_LIBRARY_TITLE", "WORKSPACE_PROFILE_NEW", "LAYOUT_LIBRARY_MANAGE"},
    WHATS_NEW_52_DPP_BODY = {"HUD_PROFILE_TITLE", "ELLESMERE_HUD_REVIEW_IMPORT", "HUD_PROFILE_ACTIVATE"},
    WHATS_NEW_51_LAYOUTS_BODY = {"LAYOUT_LIBRARY_TITLE", "WORKSPACE_PROFILE_NEW", "LAYOUT_LIBRARY_IMPORT_BUTTON"},
    WHATS_NEW_51_DISPLAYS_BODY = {"LAYOUT_LIBRARY_MANAGE", "BTN_APPLY_SHORT"},
    ONBOARD_PATH_MANUAL_3 = {"ONBOARD_SET_WINDOWED"},
    ONBOARD_PATH_MANUAL_4 = {"ONBOARD_SPAN_ACK", "ONBOARD_RELOAD_UI", "ONBOARD_CONFIRM_PLACEMENT", "BTN_REMEMBER_CURRENT_WINDOW"},
    POPUP_CONFIRM_EXISTING_WINDOW_TEXT = {"BTN_REMEMBER_CURRENT_WINDOW", "FOREVER_EDIT_MODE_NOT_NOW"},
    HELP_RECOVERY_BODY = {"RECOVERY_MISSING", "GATHER_MAINHAND_UI"},
    WIZARD_RECOVERY_MAX_BODY = {"WIZARD_RECOVERY_OPEN_EDITMODE", "MAINHAND_LAYOUT_CREATE"},
}
-- Product names, mathematical controls and the edge/width format can be identical.
local invariant = {BINDING_HEADER_OFFHAND=true, BTN_DISCORD=true, BTN_SEAM_MINUS=true,
    BTN_SEAM_PLUS=true, ELLESMERE_HUD_MAINHAND=true, SETUP_STAGE_ELLESMERE=true,
    WORKSPACE_ROUTE_MAINHAND=true, WINDOW_COVERAGE_EDGE=true}
local sameSpelling = {
    frFR = {WORKSPACE_ROUTE_COLLECTIONS=true}, -- Collections
    itIT = {MANUAL_DRAG_SIDE_ULTRAWIDE=true}, -- Ultrawide
    koKR = {SETUP_STAGE_HUD=true}, -- HUD
    ptBR = {MANUAL_DRAG_SIDE_ULTRAWIDE=true}, -- Ultrawide
}
for _,locale in ipairs(locales) do
    local values=dictionary(locale)
    for key, value in pairs(values) do
        assert(base[key] ~= nil, locale .. ": unknown key " .. key)
        for _, arrow in ipairs(navArrows) do
            assert(not value:find(arrow, 1, true), locale .. ": use words or > in " .. key)
        end
    end
    for key,text in pairs(base) do
        assert(type(values[key])=="string" and values[key]~="",locale..": missing "..key)
        assert(placeholders(text)==placeholders(values[key]),locale..": format mismatch in "..key)
        if locale ~= "enUS" and values[key] == text then
            assert(invariant[key] or (sameSpelling[locale] and sameSpelling[locale][key]),
                locale .. ": untranslated English text in " .. key)
        end
    end
    for key, buttons in pairs(referencedButtons) do
        for _, button in ipairs(buttons) do
            assert(values[key]:find(values[button], 1, true),
                locale .. ": " .. key .. " must use the button label from " .. button)
        end
    end
end
print("PASS: locale coverage, unique definitions, format arguments and recovery button labels in all 11 dictionaries")

