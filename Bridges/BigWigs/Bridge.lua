-- BigWigs bridge (built into Offhand).
-- BigWigs' plugins (the load-on-demand BigWigs_Plugins folder) place their anchors with one anchor
-- on UIParent's centre or top. With Offhand, UIParent spans every monitor, so those spots land on
-- the seam between monitors, or (the normal bars, 450 right of centre) on the far monitor:
-- - the bar anchors (Plugins/Bars.lua: normal CENTER 450,200, emphasized CENTER 0,-100),
-- - the message anchors (Plugins/Messages.lua: normal BOTTOM -> UIParent TOP 0,-262, emphasized
--   CENTER 0,0),
-- - the countdown anchor (Plugins/Countdown.lua: TOP 0,-300) and the info box (Plugins/InfoBox.lua:
--   CENTER -450,-40),
-- - the proximity window (Plugins/Proximity.lua plugin:RestyleWindow: CENTER 450,-20, set again on
--   every profile update).
-- The bars, messages and countdown numbers hang on those anchors, so they follow them. All of them
-- are unnamed locals made as the plugins load, so when BigWigs_Plugins loads this file looks once
-- among UIParent's children for them (by the fields and fixed frame levels BigWigs gives them) and
-- never searches again. The proximity window is made later, when its plugin is enabled
-- (Proximity.lua createAnchor), and is learned from the BigWigs_FrameCreated message BigWigs sends
-- for it. Each one still at BigWigs' default (or where this file last put it) is moved to the same
-- spot of the game rectangle. An anchor the player dragged, or set on a custom parent frame, is left
-- alone; so is a proximity window at a dragged or typed position (BigWigs applies it as TOPLEFT on
-- UIParent's BOTTOMLEFT).
-- Not handled: the full-screen flash and the pulse icon (Plugins/Flash.lua: textures of UIParent),
-- the loader's notice popups (Loader.lua, API.lua) and the AceGUI options window (Options/Options.lua).
-- LittleWigs is a boss-module pack with no frames of its own.
-- Read against BigWigs v434.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("BigWigs") then return end

local PLUGINS = "BigWigs_Plugins"
local found = {}

local function from(key)
    return function() return found[key] end
end

local fitter = Shared.NewAnchorFitter({
    ["Bars normal"] = { "CENTER", "CENTER", 450, 200, get = from("barsNormal") },       -- Plugins/Bars.lua normalPosition
    ["Bars emphasized"] = { "CENTER", "CENTER", 0, -100, get = from("barsEmph") },      -- Plugins/Bars.lua expPosition
    ["Messages normal"] = { "BOTTOM", "TOP", 0, -262, get = from("msgNormal") },        -- Plugins/Messages.lua normalPosition
    ["Messages emphasized"] = { "CENTER", "CENTER", 0, 0, get = from("msgEmph") },      -- Plugins/Messages.lua emphPosition
    ["Countdown"] = { "TOP", "TOP", 0, -300, get = from("countdown") },                 -- Plugins/Countdown.lua position
    ["InfoBox"] = { "CENTER", "CENTER", -450, -40, get = from("infoBox") },             -- Plugins/InfoBox.lua position
    ["Proximity"] = { "CENTER", "CENTER", 450, -20, refit = true, get = from("proximity") },   -- Plugins/Proximity.lua RestyleWindow
})
local bridge = {}

-- ---------------------------------------------------------------------
-- Finding the plugins' anchors
-- ---------------------------------------------------------------------

local scanned = false

local function levelOf(f)
    local ok, level = pcall(f.GetFrameLevel, f)
    return ok and level or nil
end

-- Which anchor a child of UIParent is, from what the plugins put on it.
local function classify(f)
    if type(f) ~= "table" or type(f.GetName) ~= "function" or f:GetName() ~= nil then return nil end
    if (f.IsForbidden and f:IsForbidden()) or f:GetObjectType() ~= "Frame" then return nil end
    if type(f.display2) == "table" and type(f.headerFrame) == "table" and type(f.text) == "table" then
        return "infoBox"                             -- InfoBox.lua display
    end
    if type(f.ability) == "table" and type(f.drag) == "table" and type(f.tooltip) == "table"
        and type(f.sound) == "table" then
        return "proximity"                           -- Proximity.lua createAnchor
    end
    if type(f.RefixPosition) ~= "function" then return nil end
    if f.position == "normalPosition" then return "msgNormal" end   -- Messages.lua createAnchor
    if f.position == "emphPosition" then return "msgEmph" end
    local level = levelOf(f)
    if type(f.bars) == "table" then                  -- Bars.lua createAnchor: fixed levels 10 and 15
        if level == 10 then return "barsNormal" end
        if level == 15 then return "barsEmph" end
        return nil
    end
    if f.position == nil and level == 20 then return "countdown" end   -- Countdown.lua: fixed level 20
    return nil
end

local function take(f)
    local ok, key = pcall(classify, f)
    if ok and key and not found[key] then found[key] = f end
end

-- One walk over UIParent's children, once the plugins have loaded.
local function scan()
    if scanned then return end
    scanned = true
    local ok, kids = pcall(function() return { UIParent:GetChildren() } end)
    if ok then
        for _, kid in ipairs(kids) do take(kid) end
    elseif type(EnumerateFrames) == "function" then
        -- too many children for one GetChildren() call; walk every frame instead
        pcall(function()
            local f = EnumerateFrames()
            while f do
                if f:GetParent() == UIParent then take(f) end
                f = EnumerateFrames(f)
            end
        end)
    end
    fitter:Refresh()
end

local function onEvent(self, event, name)
    if name ~= PLUGINS then return end
    self:UnregisterEvent("ADDON_LOADED")
    -- the plugins' files have run; look on the next frame, after BigWigs' own ADDON_LOADED work
    if C_Timer and C_Timer.After then
        C_Timer.After(0, function() pcall(scan) end)
    else
        pcall(scan)
    end
end

-- ---------------------------------------------------------------------
-- Bridge
-- ---------------------------------------------------------------------

function bridge:Refresh(reason)
    -- Never search from here: the search walks every UIParent child.
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    local count = 0
    for _ in pairs(found) do count = count + 1 end
    return Shared.Describe("BigWigsAnchors", fitter) .. " BigWigsFound=" .. (scanned and tostring(count) or "-")
end

if Shared.Register("BigWigs", bridge, fitter, { PLUGINS }) then
    if Shared.IsLoaded(PLUGINS) then
        pcall(scan)
    else
        local events = CreateFrame("Frame")
        events:RegisterEvent("ADDON_LOADED")
        events:SetScript("OnEvent", onEvent)
    end
    -- The proximity window is made when its plugin is enabled; BigWigs announces it (Proximity.lua
    -- createAnchor). RegisterMessage takes the owner table as its first argument.
    local loader = _G.BigWigsLoader
    if type(loader) == "table" and type(loader.RegisterMessage) == "function" then
        pcall(loader.RegisterMessage, bridge, "BigWigs_FrameCreated", function(_, frame, name)
            if name == "Proximity" and type(frame) == "table" then
                found.proximity = frame
                fitter:Watch("Proximity")
            end
        end)
    end
    Shared.Refresh(bridge, "load")
end
