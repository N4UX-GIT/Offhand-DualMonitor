-- Facts-only integrations still participate in the session registry.
local client = dofile("tests/support/bridge-client.lua")
client.Reset()
local addon = client.LoadOffhand()
local roles = {
    {"Bridges/Carbonite/Bridge.lua", "hud.minimap"},
    {"Bridges/Cell/Bridge.lua", "report.unitFrames"},
    {"Bridges/Dominos/Bridge.lua", "report.actionBars"},
    {"Bridges/Inventorian/Bridge.lua", "hud.bags"},
    {"Bridges/PitBull4/Bridge.lua", "report.unitFrames"},
    {"Bridges/Tukui/Bridge.lua", "report.bags"},
    {"Bridges/XPerl/Bridge.lua", "report.unitFrames"},
    {"Bridges/ZPerl/Bridge.lua", "report.unitFrames"},
    {"Bridges/FlareUI/Bridge.lua"},
    {"Bridges/RedIsFriend/Bridge.lua"},
}
for _, row in ipairs(roles) do
    local name = row[1]:match("Bridges/([^/]+)/")
    client.Load(row[1])
    assert(addon.AddonResilience:Registration(name)=="data", name)
    assert(not addon.Bridges:Get(name), name)
    if row[2] then assert(addon.Bridges:GetRoleEntry(row[2], name), name) end
end
assert(addon.AddonWindowCatalog.FlareUI.suitePrefix=="flareui")
assert(addon.API.MatchesFrameRule("menuFrame", client.Frame("RedIsFriendFrame",UIParent)))
print("PASS: data-only integrations register roles, catalogs and frame rules without dispatch")
