-- Each observation must come from a different side of the request in one UI load.
for _,suffix in ipairs({"", "_Wrath335a", "_Classic", "_Mainline", "_Forever", "_Vanilla"}) do
    local file = assert(io.open("Offhand" .. suffix .. ".toc"))
    local toc = file:read("*a"):gsub("\r", "")
    file:close()
    local _, last = toc:find("Core\\CoAWindow.lua\nCore\\CoAWindowRequest.lua\nCore\\CoAWindowConfirm.lua\n", 1, true)
    assert(last and toc:find("Core\\Viewport.lua", last, true), "CoA observation load order: " .. suffix)
end
local layout = {schema=1, mode="DUAL_DISPLAY", generatedAt="layout", physicalWidth=4000, physicalHeight=2560}
local function sample(token, serial)
    return {token=token, serial=serial, layout="layout", width=4000, height=2560}
end

local function check(first, second, expected, change)
    local addon = {isLegacyWrath=true, clientBuild="12340", db={enabled=true}}
    OffhandCompanionTopology, OffhandCoAWindow = layout, first
    local runs = 0
    function addon:ApplyFullLayout() runs = runs + 1 end
    function addon:RunOrQueueCombat(action) action() end
    OffhandCoAWindowConfirm = second
    GetCVar = function(name) return name == "gxWindow" and "1" or "0" end
    assert(loadfile("Core/Viewport.lua"))("Offhand", addon)
    if change then change(addon) end
    addon.Viewport:CheckWrathWindow()
    assert((addon.Viewport.observedWrathTopology == layout) == expected)
    assert(runs == (expected and 1 or 0))
    return addon.Viewport.observedWrathRestore
end

check(sample("window", 3), sample("window", 4), true)
check(sample("window", 3), sample("window", 3), false) -- stopped after both writes
check(sample("window", 3), sample("window", 2), false) -- stopped between writes
check(sample("old", 3), sample("new", 9), false)
check(sample("window", 3), nil, false)
check(nil, sample("window", 4), false)
check(sample("window", 3), sample("window", 4), false, function(a) a.isLegacyWrath = false end)
local wrong = sample("window", 4)
wrong.layout = "other"
check(sample("window", 3), wrong, false)
local first, second = sample("window", 3), sample("window", 4)
first.width, second.width = 2560, 2560
first.height, second.height = 1440, 1440
first.displayMode, second.displayMode = "restored", "restored"
local resolutionRestores = 0
local function watchRestore(addon)
    function addon:ApplyCoADisplay(mode)
        assert(mode == "restored")
        resolutionRestores = resolutionRestores + 1
    end
end
assert(check(first, second, false, watchRestore) == layout and resolutionRestores == 1)
first.displayMode, second.displayMode = "window-restored", "window-restored"
assert(check(first, second, false, watchRestore) == layout and resolutionRestores == 1,
    "stock Wrath Restore must release the viewport without changing a saved CoA resolution")
second.serial = first.serial
assert(not check(first, second, false), "a stopped writer cannot confirm Restore")
second.serial, second.displayMode = 4, "observed"
assert(not check(first, second, false), "a transition between samples cannot confirm Restore")
wrong = sample("window", 4)
wrong.width = 1024
check(sample("window", 3), wrong, false)
layout = {schema=2, mode="CUSTOM_REGIONS", generatedAt="layout", physicalWidth=4000, physicalHeight=2250,
    mainhandDevice="main", primaryWorkspace="workspace1", game={x=1440,y=0,width=2560,height=1440},
    workspaces={{id="workspace1",device="portrait",x=0,y=0,width=1440,height=2250}}}
first, second = sample("window", 1), sample("window", 2)
first.height, second.height = 2250, 2250
check(first, second, true, function(addon)
    assert(loadfile("Core/WorkspaceRegions.lua"))("Offhand", addon)
    local apply = addon.ApplyFullLayout
    function addon:ApplyFullLayout()
        local viewport = self.Viewport
        local accepted, status = viewport:GetCompanionTopology(2560,1440,1600,900)
        assert(status == "READY" and accepted ~= layout and accepted.primaryWorkspace == "workspace1")
        assert(select(2,viewport:GetCompanionTopology(2560,1440,1200,900)) == "MISMATCH")
        viewport.observedWrathTopology = nil
        assert(select(2,viewport:GetCompanionTopology(2560,1440,1600,900)) == "MISMATCH")
        viewport.observedWrathTopology = layout
        apply(self)
    end
end)
print("PASS: Wrath requires two advancing observations of the same window and layout")
