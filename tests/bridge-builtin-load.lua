-- Every default-anchor bridge listed in the manifests, loaded together in manifest
-- order: inert on a client with none of their addons, inert off Forever, and all
-- registered and refreshing without error when every addon is present.
local Client = dofile("tests/support/bridge-client.lua")

local TARGETS = { "Beastfinder", "BeastTrainingTracker", "EasyFishing", "ForeverLedger", "Gathercraft", "MobInfo2", "Questie", "RareScanner" }

-- The bridge files of the generic manifest, in order, without the DaylightUI
-- block (it has its own suites and needs its own mock).
local files = {}
for line in io.lines("Offhand.toc") do
    local file = line:match("^%s*(Bridges\\.-%.lua)%s*$")
    if file and not file:find("DaylightUI", 1, true) then files[#files + 1] = (file:gsub("\\", "/")) end
end
assert(files[1] == "Bridges/Shared/DefaultAnchors.lua", "the shared helper must be the first bridge file")
for _, target in ipairs(TARGETS) do
    local listed = false
    for _, file in ipairs(files) do
        if file == "Bridges/" .. target .. "/Bridge.lua" then listed = true end
    end
    assert(listed, "manifest is missing the " .. target .. " bridge")
end

-- Former core modules that keep an event frame from file load on every
-- client, so an addon loading after Offhand is still handled. Their own
-- suites cover them; here they are only scanned for forbidden strings.
local OWN_EVENT_FRAME = { ["Bridges/ProcDoc/Bridge.lua"] = true }

local function LoadAll()
    Client.LoadOffhand()                       -- loads the shared helper itself
    for index = 2, #files do
        Client.ForbiddenStrings(files[index])
        if not OWN_EVENT_FRAME[files[index]] then Client.Load(files[index]) end
    end
end

local function Registered()
    local set = {}
    for _, id in ipairs(Client.addon.Bridges:List()) do set[id] = true end
    return set
end

-- No target addon loaded: nothing is created and no default-anchor bridge registers.
Client.Reset()
LoadAll()
local frames, timers, tickers, slashes = Client.Counts()
assert(frames == 0 and timers == 0 and tickers == 0 and slashes == 0,
    "bridges must create nothing when their addons are not loaded")
for _, target in ipairs(TARGETS) do
    assert(not Registered()[target], target .. " bridge must not register without its addon")
end
Client.Tick()
assert(next(Client.Errors()) == nil, "an empty client must refresh without bridge errors")

-- Every target addon loaded, but not the Forever client: still nothing.
local loaded = {}
for _, target in ipairs(TARGETS) do loaded[target] = true end
Client.Reset({ loaded = loaded, toc = 120107 })
LoadAll()
frames, timers, tickers, slashes = Client.Counts()
assert(frames == 0 and timers == 0 and tickers == 0 and slashes == 0,
    "bridges must create nothing off the Forever client")
for _, target in ipairs(TARGETS) do
    assert(not Registered()[target], target .. " bridge must not register off the Forever client")
end

-- Every target addon loaded on Forever: all register, and every refresh reason
-- core uses runs clean even though none of the addons' frames exist yet.
Client.Reset({ loaded = loaded })
LoadAll()
for _, target in ipairs(TARGETS) do
    assert(Registered()[target], target .. " bridge must register when its addon is loaded")
    assert(Client.addon.Bridges:Get(target).catalog == nil,
        target .. " bridge must not change the learned-window catalog")
end
for _, reason in ipairs({ "tick", "layout", "map", "persistence", "something-new" }) do Client.Tick(reason) end
Client.Geometry()
Client.RunTimers()
Client.combat = true
Client.Tick()
Client.combat = false
Client.spanned = false
Client.Tick()
Client.Geometry()
assert(next(Client.Errors()) == nil, "bridges must tolerate every refresh reason, combat and an unspanned layout")
local diagnostics = Client.Diagnostics()
for _, target in ipairs(TARGETS) do
    assert(type(diagnostics) == "string" and diagnostics:find(target .. "Anchors=0/", 1, true),
        target .. " bridge must report its anchors in diagnostics")
end
_, _, _, slashes = Client.Counts()
assert(slashes == 0, "bridges must not add slash commands")

print("PASS: built-in default-anchor bridges load inert, register together and refresh cleanly")

-- The v2.1.3 alert starts hidden and reuses one click-to-dismiss button.
Client.Reset({loaded={BeastTrainingTracker=true}})
local addon = Client.LoadOffhand()
addon.db = {enabled=true, seamRedirect=true}
local toast = Client.Frame("BeastTrainingTrackerToast", UIParent, {kind="Button", shown=false})
toast:SetPoint("TOP", UIParent, "TOP", 0, -170)
local function dismiss(self) self:Hide() end
toast:SetScript("OnClick", dismiss)
Client.Load("Bridges/BeastTrainingTracker/Bridge.lua")
assert(not toast:IsShown() and Client.Point(toast) == "TOP>TOP -1280.0,-170.0")
toast:SetHeight(126)
toast:Show()
Client.RunTimers()
assert(toast:GetHeight() == 126 and toast:GetScript("OnClick") == dismiss)
toast:GetScript("OnClick")(toast)
assert(not toast:IsShown())
Client.rect = {2560, 0, 5120, 1200}
Client.Geometry()
toast:Show()
assert(Client.Point(toast) == "TOP>TOP 1280.0,-410.0")
addon.db.seamRedirect = false
Client.Tick()
assert(Client.Point(toast) == "TOP>TOP 0.0,-170.0")
addon.db.seamRedirect = true
Client.Tick()
Client.spanned = false
Client.Geometry()
assert(Client.Point(toast) == "TOP>TOP 0.0,-170.0")
Client.spanned = true
toast:ClearAllPoints()
toast:SetPoint("TOP", UIParent, "TOP", 50, -200)
Client.Tick()
assert(Client.Point(toast) == "TOP>TOP 50.0,-200.0", "keep another mover's custom anchor")
print("PASS: Beast Training Tracker reusable toast, Mainhand placement and restoration")
