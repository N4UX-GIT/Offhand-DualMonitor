local function entries(path)
    local result, seen = {}, {}
    for line in io.lines(path) do
        local file=line:match("^%s*(.-%.lua)%s*$")
        if file and not file:match("^#") then
            file=file:gsub("\\", "/")
            local key = file:lower()
            assert(not seen[key], "Duplicate TOC file in " .. path .. ": " .. file)
            seen[key] = true
            assert(loadfile(file), "Invalid or missing TOC file: "..file)
            result[#result+1]=file
        end
    end
    return result
end
local tocs = {"Offhand.toc", "Offhand_Mainline.toc", "Offhand_Vanilla.toc", "Offhand_Classic.toc", "Offhand_Forever.toc", "Offhand_Wrath335a.toc"}
local genericText = assert(io.open(tocs[1], "rb")):read("*a")
local releaseMarker = "## X%-Offhand%-Release:[ \t]*(beta%.%d+)[ \t]*\r?\n"
local addonReleaseMarker = "## X%-Offhand%-Addon%-Release:[ \t]*(beta%.%d+)[ \t]*\r?\n"
local release = assert(genericText:match(addonReleaseMarker), "Missing addon beta marker in Offhand.toc")
for _, toc in ipairs(tocs) do
    local text = assert(io.open(toc, "rb")):read("*a")
    assert(text:match("## LoadSavedVariablesFirst:%s*1"), "Missing early SavedVariables load: " .. toc)
    assert(text:match("## X%-Offhand%-Manifest:%s*%S+"), "Missing manifest diagnostic marker: " .. toc)
    assert(text:match("## Version:%s*2%.1%.5"), "Matching 2.1.5 addon version missing: " .. toc)
    assert(text:match(releaseMarker) == release, "Shared release marker differs from Offhand.toc: " .. toc)
    assert(text:match("## X%-Offhand%-Companion%-Version:[ \t]*2%.1%.9[ \t]*\r?\n"), "Matching Companion version marker missing: " .. toc)
    assert(text:match("## X%-Offhand%-Companion%-Release:[ \t]*beta%.11[ \t]*\r?\n"), "Companion beta release marker missing: " .. toc)
    assert(text:match("## X%-Offhand%-Companion%-Protocol:%s*1"), "Companion protocol marker missing: " .. toc)
    assert(text:match("## X%-Offhand%-Companion%-Min%-Version:%s*2%.1%.2%-beta%.19"), "Companion minimum version marker missing: " .. toc)
    assert(text:match(addonReleaseMarker) == release, "Addon release marker differs from Offhand.toc: " .. toc)
    assert(text:match("## X%-Offhand%-Max%-Workspaces:[ \t]*3[ \t]*\r?\n"),
        "Three-workspace capability missing: " .. toc)
    local guide = assert(text:find("Core\\CenterGuide.lua", 1, true), toc)
    assert(assert(text:find("Core\\Viewport.lua", 1, true), toc) < guide
        and guide < assert(text:find("Core\\SeamRedirect.lua", 1, true), toc), toc)
    local scale = assert(text:find("Core\\WorkspaceScale.lua", 1, true), toc)
    local controls = assert(text:find("UI\\WorkspaceScaleControls.lua", 1, true), toc)
    assert(scale < controls and controls < assert(text:find("UI\\Wizard.lua", 1, true), toc), toc)
end
local mainlineText = assert(io.open("Offhand_Mainline.toc", "rb")):read("*a")
local classicText = assert(io.open("Offhand_Classic.toc", "rb")):read("*a")
local wrathText = assert(io.open("Offhand_Wrath335a.toc", "rb")):read("*a")
assert(genericText:match("## Interface:%s*30300"),
    "generic manifest must lead with 30300 for the original single-value TOC parser")
assert(genericText:match("120105"),
    "generic manifest must support Retail 12.1.5 interface 120105")
assert(genericText:match("120107"),
    "generic manifest must support Retail 12.1.7 interface 120107")
assert(genericText:match("120200"),
    "generic manifest must support Retail 12.2.0 interface 120200")
assert(mainlineText:match("## Interface:%s*120200"),
    "Mainline manifest must lead with Retail 12.2.0 interface 120200")
assert(mainlineText:match("120107"),
    "Mainline manifest must retain Retail 12.1.7 interface 120107")
assert(mainlineText:match("120105"),
    "Mainline manifest must retain Retail 12.1.5 interface 120105")
assert(not genericText:match("121500") and not mainlineText:match("121500"),
    "12.1.5 must use interface 120105, not 121500")
assert(classicText:match("## Interface:%s*30300"),
    "Classic manifest must retain 30300 as its leading legacy package target")
assert(wrathText:match("## Interface:%s*30300%s*\r?\n"),
    "dedicated Wrath test manifest must target only interface 30300")
local main = entries(tocs[1])
local initIndex
local viewportIndex
local topologyDetectionIndex
local clientRuntimeIndex
local mainhandGeometryIndex
local mainhandCompatibilityIndex
local mainhandGamepadIndex
local mainhandEditModeIndex
local mainhandIndex
local hudCompatibilityIndex
local hudTransientPolicyIndex
local hudRecoveryIndex
local hudTransientFramesIndex
local seamRedirectIndex
local compatibilityIndex
local addonEscapeIndex
local frameStateIndex
local panelRegistryIndex
local canvasPersistenceIndex
local canvasBackpackStateIndex
local canvasForeverBagsIndex
local canvasForeverMapIndex
local canvasChatIndex
local canvasProfessionsIndex
local canvasPanelMotionIndex
local canvasMapPresentationIndex
local bridgesIndex
local canvasPanelLifecycleIndex
local canvasPanelPlacementIndex
local canvasIndex
local controlsIndex
local optionsActionsIndex
local optionsIndex
for index, file in ipairs(main) do
    if file == "Core/Init.lua" then initIndex = index end
    if file == "Core/Viewport.lua" then viewportIndex = index end
    if file == "Core/TopologyDetection.lua" then topologyDetectionIndex = index end
    if file == "Core/ClientRuntime.lua" then clientRuntimeIndex = index end
    if file == "Core/MainhandGeometry.lua" then mainhandGeometryIndex = index end
    if file == "Core/MainhandCompatibility.lua" then mainhandCompatibilityIndex = index end
    if file == "Core/MainhandGamepad.lua" then mainhandGamepadIndex = index end
    if file == "Core/MainhandEditMode.lua" then mainhandEditModeIndex = index end
    if file == "Core/Mainhand.lua" then mainhandIndex = index end
    if file == "Core/HUDCompatibility.lua" then hudCompatibilityIndex = index end
    if file == "Core/HUDTransientPolicy.lua" then hudTransientPolicyIndex = index end
    if file == "Core/HUDRecovery.lua" then hudRecoveryIndex = index end
    if file == "Core/HUDTransientFrames.lua" then hudTransientFramesIndex = index end
    if file == "Core/SeamRedirect.lua" then seamRedirectIndex = index end
    if file == "Core/CanvasAddonEscape.lua" then addonEscapeIndex = index end
    if file == "Core/CanvasCompatibility.lua" then compatibilityIndex = index end
    if file == "Core/CanvasFrameState.lua" then frameStateIndex = index end
    if file == "Core/CanvasPanelRegistry.lua" then panelRegistryIndex = index end
    if file == "Core/CanvasPersistence.lua" then canvasPersistenceIndex = index end
    if file == "Core/CanvasBackpackState.lua" then canvasBackpackStateIndex = index end
    if file == "Core/CanvasForeverBags.lua" then canvasForeverBagsIndex = index end
    if file == "Core/CanvasForeverMap.lua" then canvasForeverMapIndex = index end
    if file == "Core/CanvasChat.lua" then canvasChatIndex = index end
    if file == "Core/CanvasProfessions.lua" then canvasProfessionsIndex = index end
    if file == "Core/CanvasPanelMotion.lua" then canvasPanelMotionIndex = index end
    if file == "Core/CanvasMapPresentation.lua" then canvasMapPresentationIndex = index end
    if file == "Core/Bridges.lua" then bridgesIndex = index end
    if file == "Core/CanvasPanelLifecycle.lua" then canvasPanelLifecycleIndex = index end
    if file == "Core/CanvasPanelPlacement.lua" then canvasPanelPlacementIndex = index end
    if file == "Core/Canvas.lua" then canvasIndex = index end
    if file == "UI/Controls.lua" then controlsIndex = index end
    if file == "UI/OptionsActions.lua" then optionsActionsIndex = index end
    if file == "UI/Options.lua" then optionsIndex = index end
end
assert(initIndex and clientRuntimeIndex and initIndex + 1 == clientRuntimeIndex,
    "client runtime capabilities must load immediately after Init")
assert(viewportIndex and topologyDetectionIndex and optionsIndex
        and viewportIndex + 1 == topologyDetectionIndex
        and topologyDetectionIndex < optionsIndex,
    "topology detection must load after Viewport and before settings")
assert(mainhandGeometryIndex and mainhandCompatibilityIndex and mainhandGamepadIndex
        and mainhandEditModeIndex and mainhandIndex
        and mainhandGeometryIndex + 1 == mainhandCompatibilityIndex
        and mainhandCompatibilityIndex + 1 == mainhandGamepadIndex
        and mainhandGamepadIndex + 1 == mainhandEditModeIndex
        and mainhandEditModeIndex + 1 == mainhandIndex,
    "Mainhand support services must load together immediately before Mainhand")
assert(hudCompatibilityIndex and hudTransientPolicyIndex and hudRecoveryIndex
        and hudTransientFramesIndex and seamRedirectIndex
        and hudCompatibilityIndex + 1 == hudTransientPolicyIndex
        and hudTransientPolicyIndex + 1 == hudRecoveryIndex
        and hudRecoveryIndex + 1 == hudTransientFramesIndex
        and hudTransientFramesIndex + 1 == seamRedirectIndex,
    "HUD support services must load together immediately before SeamRedirect")
assert(compatibilityIndex and frameStateIndex and panelRegistryIndex and canvasPersistenceIndex
        and canvasBackpackStateIndex and canvasForeverBagsIndex and canvasForeverMapIndex
        and canvasChatIndex and canvasProfessionsIndex and canvasPanelMotionIndex
        and canvasMapPresentationIndex and canvasPanelLifecycleIndex and canvasPanelPlacementIndex and canvasIndex
        and compatibilityIndex + 1 == frameStateIndex
        and frameStateIndex + 1 == panelRegistryIndex
        and panelRegistryIndex + 1 == canvasPersistenceIndex
        and canvasPersistenceIndex + 1 == canvasBackpackStateIndex
        and canvasBackpackStateIndex + 1 == canvasForeverBagsIndex
        and canvasForeverBagsIndex + 1 == canvasForeverMapIndex
        and canvasForeverMapIndex + 1 == canvasChatIndex
        and canvasChatIndex + 1 == canvasProfessionsIndex
        and canvasProfessionsIndex + 1 == canvasPanelMotionIndex
        and canvasPanelMotionIndex + 1 == canvasMapPresentationIndex
        and canvasMapPresentationIndex + 1 == bridgesIndex
        and bridgesIndex + 1 == canvasPanelLifecycleIndex
        and canvasPanelLifecycleIndex + 1 == canvasPanelPlacementIndex
        and canvasPanelPlacementIndex + 1 == canvasIndex,
    "Canvas support services must load together immediately before Canvas")
assert(addonEscapeIndex and addonEscapeIndex + 1 == compatibilityIndex,
    "addon settings Escape adapters must load before Canvas persistence initialization")
assert(main[addonEscapeIndex - 2] == "Core/AddonResilience.lua",
    "addon resilience must load before registry and manual placement consumers")
assert(main[addonEscapeIndex - 1] == "Core/AddonWindowCatalog.lua",
    "the addon window catalog must load before the Escape adapter")
assert(main[canvasIndex + 1] == "Core/LearnedAddonWindows.lua",
    "the learned window service must load before Canvas begins its runtime refresh")
local workspaceOptionsIndex
for i,file in ipairs(main) do if file=="UI/WorkspaceOptions.lua" then workspaceOptionsIndex=i end end
assert(controlsIndex and optionsActionsIndex and workspaceOptionsIndex and optionsIndex
        and main[controlsIndex+1]=="UI/WorkspaceScaleControls.lua"
        and controlsIndex + 2 == optionsActionsIndex
        and main[optionsActionsIndex + 1] == "UI/WorkspaceZoneEditor.lua"
        and optionsActionsIndex + 2 == workspaceOptionsIndex
        and workspaceOptionsIndex + 2 == optionsIndex
        and main[optionsIndex - 1] == "UI/AddonWindowSelection.lua"
        and main[optionsIndex + 1] == "UI/SupportDiagnostics.lua",
    "shared controls and settings actions must load immediately before Options")
for i=2,#tocs do
    local flavor = entries(tocs[i])
    assert(#main==#flavor, "Client TOCs load different numbers of files: " .. tocs[i])
    for j,file in ipairs(main) do assert(file==flavor[j], "Client TOC load order mismatch: "..file) end
end
local bridgeStart = #main - 6
local expectedBridge = {
    "Bridges/DaylightUI/Core.lua",
    "Bridges/DaylightUI/Placement.lua",
    "Bridges/DaylightUI/Scenes.lua",
    "Bridges/DaylightUI/Map.lua",
    "Bridges/DaylightUI/Bags.lua",
    "Bridges/DaylightUI/Windows.lua",
    "Bridges/DaylightUI/Init.lua",
}
for i, path in ipairs(expectedBridge) do
    assert(main[bridgeStart + i - 1] == path, "Built-in DaylightUI bridge order mismatch: " .. tostring(main[bridgeStart + i - 1]))
end
-- The shared default-anchor helper loads first, then its bridges, directly
-- ahead of the DaylightUI block.
local expectedAnchorBridges = {
    "Bridges/Shared/DefaultAnchors.lua",
    "Bridges/Shared/WrathActionBars.lua",
    "Bridges/Ace3/Bridge.lua",
    "Bridges/Achievements/Bridge.lua",
    "Bridges/AdiBags/Bridge.lua",
    "Bridges/AllTheThings/Bridge.lua",
    "Bridges/AnglersJournal/Bridge.lua",
    "Bridges/Angleur/Bridge.lua",
    "Bridges/ArkInventory/Bridge.lua",
    "Bridges/ArkInventory/Bags.lua",
    "Bridges/Atlas/Bridge.lua",
    "Bridges/AtlasLoot/Bridge.lua",
    "Bridges/Attune/Bridge.lua",
    "Bridges/Auctionator/Bridge.lua",
    "Bridges/Auctioneer/Bridge.lua",
    "Bridges/Baganator/Data.lua",
    "Bridges/Baganator/Bags.lua",
    "Bridges/Bagnaros/Bridge.lua",
    "Bridges/Bagnaros/Bags.lua",
    "Bridges/Bagnon/Bridge.lua",
    "Bridges/Bagnon/Bags.lua",
    "Bridges/BagSmith/Bridge.lua",
    "Bridges/BagSmith/Bags.lua",
    "Bridges/Bartender4/Bridge.lua",
    "Bridges/Beastfinder/Bridge.lua",
    "Bridges/BeastTrainingTracker/Bridge.lua",
    "Bridges/BetterBags/Data.lua",
    "Bridges/BetterBags/Bags.lua",
    "Bridges/BetterBlizzFrames/Bridge.lua",
    "Bridges/BetterBlizzPlates/Bridge.lua",
    "Bridges/BigWigs/Bridge.lua",
    "Bridges/BlizzMove/Bridge.lua",
    "Bridges/BooksOnMap/Bridge.lua",
    "Bridges/BtWQuests/Bridge.lua",
    "Bridges/BugSack/Bridge.lua",
    "Bridges/Capping/Bridge.lua",
    "Bridges/Carbonite/Bridge.lua",
    "Bridges/Cell/Bridge.lua",
    "Bridges/Chattynator/Bridge.lua",
    "Bridges/ClassicUIForever/Bridge.lua",
    "Bridges/ConsolePort/Bridge.lua",
    "Bridges/CooldownManagerCentered/Bridge.lua",
    "Bridges/CraftersJournal/Bridge.lua",
    "Bridges/CraftProfit/Bridge.lua",
    "Bridges/DandersFrames/Bridge.lua",
    "Bridges/DandersMover/Bridge.lua",
    "Bridges/DarkMode/Bridge.lua",
    "Bridges/DBM/Bridge.lua",
    "Bridges/Decursive/Bridge.lua",
    "Bridges/Details/Bridge.lua",
    "Bridges/DialogueUI/Bridge.lua",
    "Bridges/DoesItDie/Bridge.lua",
    "Bridges/DoesItDiePlus/Bridge.lua",
    "Bridges/Dominos/Bridge.lua",
    "Bridges/DonCore/Bridge.lua",
    "Bridges/DragonUI/Layout.lua",
    "Bridges/DungeonsForever/Bridge.lua",
    "Bridges/EasyFishing/Bridge.lua",
    "Bridges/EllesmereUI/Bridge.lua",
    "Bridges/EllesmereUI/Bags.lua",
    "Bridges/Shared/HUDGeometry.lua",
    "Bridges/Shared/HUDPreview.lua",
    "Bridges/Shared/HUDProfiles.lua",
    "Bridges/EllesmereUI/Layout.lua",
    "Bridges/EllesmereUI/Preview.lua",
    "Bridges/EllesmereUI/Scale.lua",
    "Bridges/EllesmereUI/Windows.lua",
    "Bridges/DefaultUIPlusPlus/Bridge.lua",
    "Bridges/DefaultUIPlusPlus/Layout.lua",
    "Bridges/ElvUI/Bridge.lua",
    "Bridges/ElvUI/Editor.lua",
    "Bridges/ElvUI/Layout.lua",
    "Bridges/ElvUI/Bags.lua",
    "Bridges/EnhanceQoL/Bridge.lua",
    "Bridges/FlareUI/Bridge.lua",
    "Bridges/FojjiCore/Bridge.lua",
    "Bridges/ForeverAuras/Bridge.lua",
    "Bridges/ForeverCore/Bridge.lua",
    "Bridges/ForeverDungeonJournal/Bridge.lua",
    "Bridges/ForeverDungeonJournal/Anchors.lua",
    "Bridges/ForeverDungeonRoutes/Bridge.lua",
    "Bridges/ForeverLedger/Bridge.lua",
    "Bridges/ForeverLevelingBiS/Bridge.lua",
    "Bridges/ForeverPlus/Bridge.lua",
    "Bridges/ForeverThreat/Bridge.lua",
    "Bridges/ForeverXPBar/Bridge.lua",
    "Bridges/Formwise/Bridge.lua",
    "Bridges/Gargul/Bridge.lua",
    "Bridges/Gathercraft/Bridge.lua",
    "Bridges/GatherLite/Bridge.lua",
    "Bridges/GearQuest/Bridge.lua",
    "Bridges/GearscoreForever/Bridge.lua",
    "Bridges/GlowingBars/Bridge.lua",
    "Bridges/GoldScout/Bridge.lua",
    "Bridges/Grid2/Bridge.lua",
    "Bridges/Guidelime/Bridge.lua",
    "Bridges/HandyNotes/Bridge.lua",
    "Bridges/HealBot/Bridge.lua",
    "Bridges/InFlight/Bridge.lua",
    "Bridges/Inventorian/Bridge.lua",
    "Bridges/ItemRack/Bridge.lua",
    "Bridges/KerzoQuestLog/Bridge.lua",
    "Bridges/KiwiFarm/Bridge.lua",
    "Bridges/Leatrix/Maps.lua",
    "Bridges/Leatrix/Settings.lua",
    "Bridges/LFGForever/Bridge.lua",
    "Bridges/LibQTip/Bridge.lua",
    "Bridges/LibUIDropDownMenu/Bridge.lua",
    "Bridges/LibWindow/Bridge.lua",
    "Bridges/LoreForever/Bridge.lua",
    "Bridges/Manners/Bridge.lua",
    "Bridges/MapUtils/Bridge.lua",
    "Bridges/MapWise/Data.lua",
    "Bridges/MapWise/Bridge.lua",
    "Bridges/MaxDps/Bridge.lua",
    "Bridges/MiniAuras/Bridge.lua",
    "Bridges/MinimapButtonButton/Bridge.lua",
    "Bridges/MobInfo2/Bridge.lua",
    "Bridges/Mapster/Bridge.lua",
    "Bridges/MountRoutePlanner/Bridge.lua",
    "Bridges/MoveAny/Bridge.lua",
    "Bridges/MoveMyBags/Bridge.lua",
    "Bridges/MRT/Bridge.lua",
    "Bridges/Myslot/Bridge.lua",
    "Bridges/Narcissus/Bridge.lua",
    "Bridges/NorthernSkyRaidTools/Bridge.lua",
    "Bridges/NovaInstanceTracker/Bridge.lua",
    "Bridges/OneForAll/Data.lua",
    "Bridges/OneForAll/Bridge.lua",
    "Bridges/OpenMap/Data.lua",
    "Bridges/OpenMap/Contract.lua",
    "Bridges/OpenMap/Recovery.lua",
    "Bridges/OpenMap/Map.lua",
    "Bridges/OpenMap/Init.lua",
    "Bridges/OpenXP/Bridge.lua",
    "Bridges/PallyPower/Bridge.lua",
    "Bridges/Pawn/Bridge.lua",
    "Bridges/PitBull4/Bridge.lua",
    "Bridges/Plater/Bridge.lua",
    "Bridges/Platynator/Bridge.lua",
    "Bridges/Plumber/Bridge.lua",
    "Bridges/Polestar/Bridge.lua",
    "Bridges/Prat/Bridge.lua",
    "Bridges/ProcDoc/Data.lua",
    "Bridges/ProcDoc/Bridge.lua",
    "Bridges/Questie/Bridge.lua",
    "Bridges/Questie/Rules.lua",
    "Bridges/Questie/Options.lua",
    "Bridges/RareNet/Bridge.lua",
    "Bridges/RareScanner/Bridge.lua",
    "Bridges/RedIsFriend/Bridge.lua",
    "Bridges/RestedXP/Bridge.lua",
    "Bridges/SegundaPantalla/Bridge.lua",
    "Bridges/SexyMap/Bridge.lua",
    "Bridges/ShadowedUnitFrames/Bridge.lua",
    "Bridges/ShortestPathForever/Bridge.lua",
    "Bridges/SilverDragon/Bridge.lua",
    "Bridges/Simulationcraft/Bridge.lua",
    "Bridges/SkillUpForever/Bridge.lua",
    "Bridges/Skillwright/Bridge.lua",
    "Bridges/SocialDiary/Bridge.lua",
    "Bridges/SpeedyAutoLoot/Bridge.lua",
    "Bridges/SpellActivationOverlay/Bridge.lua",
    "Bridges/Spoken/Bridge.lua",
    "Bridges/TellMeWhen/Bridge.lua",
    "Bridges/ThreatClassic2/Bridge.lua",
    "Bridges/ThreatPlates/Bridge.lua",
    "Bridges/TinyTooltip/Bridge.lua",
    "Bridges/TinyTooltipReforged/Bridge.lua",
    "Bridges/TipTac/Bridge.lua",
    "Bridges/Titan/Bridge.lua",
    "Bridges/TotalRP3/Bridge.lua",
    "Bridges/TrainerSpells/Bridge.lua",
    "Bridges/Tukui/Bridge.lua",
    "Bridges/VuhDo/Bridge.lua",
    "Bridges/WaypointUI/Bridge.lua",
    "Bridges/WhatsTraining/Bridge.lua",
    "Bridges/WhisperMessenger/Bridge.lua",
    "Bridges/WIM/Bridge.lua",
    "Bridges/XPerl/Bridge.lua",
    "Bridges/ZPerl/Bridge.lua",
    "Bridges/Zygor/Bridge.lua",
}
local anchorBridgeStart = bridgeStart - #expectedAnchorBridges
for i, path in ipairs(expectedAnchorBridges) do
    assert(main[anchorBridgeStart + i - 1] == path,
        "Built-in default-anchor bridge order mismatch: " .. tostring(main[anchorBridgeStart + i - 1]))
end
local foreverText = assert(io.open("Offhand_Forever.toc", "rb")):read("*a")
assert(foreverText:match("## OptionalDeps:%s*DaylightUI"), "Forever manifest should declare OptionalDeps: DaylightUI for load order")
-- Forever 1.60.1.71346 combines repeated OptionalDeps declarations but
-- truncated a 1,204-byte ASCII line at 1,024, dropping the last 13 names.
local foreverOptionalDeps = {}
for line in foreverText:gmatch("[^\r\n]+") do
    local names = line:match("^## OptionalDeps:(.*)$")
    if names then
        assert(#line <= 1024, "Forever OptionalDeps exceeds 1024 bytes. Split it across more lines.")
        for name in names:gmatch("[^,]+") do
            foreverOptionalDeps[name:match("^%s*(.-)%s*$")] = true
        end
    end
end
for _, target in ipairs({ "AnglersJournal", "Beastfinder", "BeastTrainingTracker", "DialogueUI", "EasyFishing", "ForeverLedger", "ForeverPlus", "Gathercraft",
    "MobInfo2", "Questie", "QuestieTrace", "RareScanner", "ForeverDungeonJournal", "ForeverDungeonRoutes",
    "AllTheThings", "Atlas", "AtlasLootClassic", "AtlasLootContinued", "Attune", "Auctionator",
    "BetterBlizzFrames", "BetterBlizzPlates", "BigWigs", "BtWQuests", "CooldownManagerCentered", "DBM-Core",
    "Decursive", "EnhanceQoL", "FojjiCore", "ForeverAuras", "ForeverCore", "ForeverLevelingBiS",
    "Gargul", "GatherLite", "GearQuestForever", "GlowingBars", "HandyNotes", "HealBot",
    "LFGForever", "MRT", "MaxDps", "MiniAuras", "MinimapButtonButton", "NorthernSkyRaidTools",
    "NovaInstanceTracker", "Pawn", "Plater", "Plumber", "Polestar", "Prat-3.0",
    "ShortestPathForever", "SilverDragon", "Simulationcraft", "SkillUpForever", "SpeedyAutoLoot", "Spoken",
    "ThreatClassic2", "TidyPlates_ThreatPlates", "VuhDo", "WIM", "WhatsTraining",
    "Achievements", "Angleur", "Capping", "CraftersJournal", "CraftProfit", "DarkMode", "DoesItDie", "UsefulPlatesAndTooltips",
    "MountRoutePlanner", "Myslot", "PallyPower", "RareNet", "Skillwright", "SpellActivationOverlay", "TrainerSpells",
    "Books_on_map_Forever", "DungeonsForever", "Grid2", "Guidelime", "LoreForever", "OpenXP", "social_diary", "totalRP3", "WhisperMessenger", "Narcissus",
    "!Swatter", "Stubby", "DandersFrames", "DandersMover", "ForeverThreat", "Manners", "TellMeWhen",
    "Gearscore_Forever", "GoldScout", "InFlight", "KiwiFarm" }) do
    assert(foreverOptionalDeps[target],
        "Forever manifest should declare OptionalDeps: " .. target .. " so its bridge loads after it")
end
assert(not foreverText:match("## Dependencies:"), "Offhand must never require third-party addons via Dependencies")
assert(io.open("Core/ForeverPlusWarnings.lua", "rb") == nil,
    "Core/ForeverPlusWarnings.lua must remain retired into Bridges/ForeverPlus/Bridge.lua")
assert(io.open("Core/DialogueUICompat.lua", "rb") == nil,
    "Core/DialogueUICompat.lua must remain retired into Bridges/DialogueUI/Bridge.lua")
assert(io.open("Core/ProcDocCompatibility.lua", "rb") == nil,
    "Core/ProcDocCompatibility.lua must remain retired into Bridges/ProcDoc/Bridge.lua")
assert(io.open("Core/CanvasKerzoQuestLog.lua", "rb") == nil,
    "Core/CanvasKerzoQuestLog.lua must remain retired into Bridges/KerzoQuestLog/Bridge.lua")
assert(io.open("Core/EllesmereScaleCompatibility.lua", "rb") == nil,
    "Core/EllesmereScaleCompatibility.lua must remain retired into Bridges/EllesmereUI/Scale.lua")
assert(io.open("Core/OpenMapRecovery.lua", "rb") == nil,
    "Core/OpenMapRecovery.lua must remain retired into Bridges/OpenMap/Recovery.lua")
assert(io.open("Core/ForeverEllesmereLayout.lua", "rb") == nil,
    "Core/ForeverEllesmereLayout.lua must remain retired into Bridges/EllesmereUI/Layout.lua")
assert(io.open("UI/EllesmereLayoutPreview.lua", "rb") == nil,
    "UI/EllesmereLayoutPreview.lua must remain retired into Bridges/EllesmereUI/Preview.lua")
local bindings = assert(io.open("Bindings.xml", "rb")):read("*a")
assert(bindings:match('<Binding name="OFFHAND_TOGGLE_SETTINGS" header="OFFHAND">'),
    "Offhand settings binding is missing")
assert(bindings:match('<Binding name="OFFHAND_TOGGLE_GAMEPAD_UI_FOCUS">'),
    "Forever Gamepad UI focus binding is missing")
assert(bindings:match('Offhand_ToggleGamepadUIFocus%(%s*%)'),
    "Forever Gamepad UI focus binding does not call its safe delegate")
local _, offhandHeaderCount = bindings:gsub('header="OFFHAND"', '')
assert(offhandHeaderCount == 1,
    "the OFFHAND binding header must be declared exactly once")
local initSource = assert(io.open("Core/Init.lua", "rb")):read("*a")
local optionsSource = assert(io.open("UI/Options.lua", "rb")):read("*a")
assert(initSource:find("HEADER_OFFHAND", 1, true)
        and initSource:find("BINDING_HEADER_OFFHAND", 1, true)
        and optionsSource:find("_G.HEADER_OFFHAND", 1, true),
    "Forever and standard binding-header globals must both be initialized")
local optionsActionsSource = assert(io.open("UI/OptionsActions.lua", "rb")):read("*a")
assert(optionsActionsSource:find("AssignGamepadFocusBinding", 1, true)
        and not optionsSource:find("settings.OpenToCategory(gamepadCategoryID)", 1, true),
    "the controller focus helper must provide native binding capture instead of the unrelated settings page")
local packageSource = assert(io.open("package.ps1", "rb")):read("*a")
assert(packageSource:find('Join%-Path %$rootDir "Bindings%.xml"'),
    "release packaging must include the automatic Bindings.xml file")
print("PASS: matching client load order and loadable Lua files across all TOCs")

