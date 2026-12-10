-- Bridges/Auctioneer/Bridge.lua: inert loads, registration on !Swatter or Stubby alone, the
-- Swatter error window, Configator help window, Enchantrix auto-disenchant prompt and the two
-- manifest warnings moved from their default spots onto the game rectangle, frames made after
-- load (Enchantrix and Informant load at PLAYER_LOGIN), the get paths with their tables absent or
-- malformed, the prompt protected in combat, dragged windows, the settings windows and
-- InformantFrame left alone, unspanned and right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/Auctioneer/Bridge.lua"
local ID = "Auctioneer"

local function Expect(frame, want, message)
    local got = Client.Point(frame)
    assert(got == want, string.format("%s: expected %s, got %s", message, want, got))
end

local function Listed()
    for _, id in ipairs(Client.addon.Bridges:List()) do
        if id == ID then return true end
    end
    return false
end

local function Inert(options, message)
    Client.Reset(options)
    Client.LoadOffhand()
    Client.Load(PATH)
    local frames, timers, tickers, slashes = Client.Counts()
    assert(frames == 0 and timers == 0 and tickers == 0 and slashes == 0,
        message .. ": the bridge must create no frame, timer, ticker or slash command")
    assert(not Listed(), message .. ": the bridge must not register")
end

local function Diag(token, message)
    local text = Client.Diagnostics() or ""
    assert(string.find(text, token, 1, true), string.format("%s: expected %s in %s", message, token, text))
end

local function Swatter()                             -- !Swatter/Swatter.lua
    local f = Client.Frame("SwatterErrorFrame", UIParent, { shown = false })
    f:SetPoint("CENTER", "UIParent", "CENTER")
    return f
end

local function Help()                                -- Libs/Configator/Configator.lua lib.help
    local f = Client.Frame("ConfigatorHelpFrame", UIParent, { shown = false })
    f:SetPoint("CENTER")
    return f
end

-- Enchantrix/EnxAutoDisenchant.lua initUI: an unnamed prompt, its named item button and the
-- secure Yes button inside it.
local function Prompt(protected)
    local f = Client.Frame(nil, UIParent, { shown = false, protected = protected })
    f:SetPoint("TOP", "UIParent", "TOP", 0, -100)
    local item = Client.Frame("AutoDisenchantPromptItem", f, { kind = "Button" })
    item:SetPoint("TOPLEFT", f, "TOPLEFT", 15, -15)
    return f
end

-- EnxManifest.lua and InfManifest.lua manifest.ShowMessage: CreateFrame("Frame", "", UIParent).
local function Message()
    local f = Client.Frame(nil, UIParent)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 150)
    return f
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when neither !Swatter nor Stubby is loaded (Enchantrix alone cannot load without Stubby)
Inert(nil, "without !Swatter or Stubby")
Inert({ loaded = { Enchantrix = true, Informant = true, Auctioneer = true } }, "without !Swatter or Stubby, the rest loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { ["!Swatter"] = true, Stubby = true }, toc = 120107 }, "on a non-Forever client")

-- 4. !Swatter alone: registers and moves the error window (game on the left half: delta -1280,0)
Client.Reset({ loaded = { ["!Swatter"] = true } })
Client.LoadOffhand()
local swatter = Swatter()
Client.Load(PATH)
assert(Listed(), "the bridge must register when !Swatter is loaded on Forever")
Client.Tick()
Expect(swatter, "CENTER>CENTER -1280.0,0.0", "the Swatter error window must move to the game monitor")
Diag("AuctioneerAnchors=1/5", "diagnostics must count the moved error window")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 5. Stubby, with every get path absent or malformed: nothing to do, no error
Client.Reset({ loaded = { Stubby = true, Auctioneer = true } })
Client.LoadOffhand()
Client.Load(PATH)
assert(Listed(), "the bridge must register when Stubby is loaded on Forever")
Client.Tick()
Enchantrix_Manifest = { messageFrame = "not a frame" }
Informant = { Manifest = 5 }
Client.Tick()
Informant = { Manifest = { messageFrame = { GetPoint = 1 } } }
local orphan = Client.Frame("AutoDisenchantPromptItem", UIParent)   -- its parent is UIParent itself
orphan:SetPoint("TOP", UIParent, "TOP", 0, -100)
Client.Tick()
Expect(orphan, "TOP>TOP 0.0,-100.0", "an item button parented to UIParent must not make UIParent a spot")
Expect(UIParent, "none", "UIParent must never be moved")
Diag("AuctioneerAnchors=0/5", "diagnostics must count no moved window")
assert(next(Client.Errors()) == nil, "malformed tables must raise no error")

-- 6. Stubby loads Enchantrix and Informant at PLAYER_LOGIN, after the bridge: their frames are
--    picked up by the next tick, as are the help window and windows shown later
Client.Reset({ loaded = { Stubby = true, ["Auc-Advanced"] = true } })
Client.LoadOffhand()
Client.Load(PATH)
assert(#Client.addon.Bridges:ListForAddon("Auc-Advanced") == 1, "the installed core folder must resolve to its bridge")
Client.Tick()
local help, prompt = Help(), Prompt(false)
local dialog = Client.Frame("ConfigatorDialog_1", UIParent, { shown = false })   -- Configator.lua lib:Create
dialog:SetPoint("CENTER", "UIParent", "CENTER")
local informantFrame = Client.Frame("InformantFrame", UIParent, { shown = false })   -- Informant.xml
informantFrame:SetPoint("CENTER")
Client.loaded.Enchantrix, Client.loaded.Informant = true, true
Client.Tick()
Expect(help, "CENTER>CENTER -1280.0,0.0", "the Configator help window must move to the game monitor")
Expect(prompt, "TOP>TOP -1280.0,-100.0", "the auto-disenchant prompt must move to the game monitor")
Expect(dialog, "CENTER>CENTER 0.0,0.0", "a Configator settings window must be left where the addon put it")
Expect(informantFrame, "CENTER>CENTER 0.0,0.0", "InformantFrame must be left where the addon put it")
Enchantrix_Manifest = { messageFrame = Message() }
Informant = { Manifest = { messageFrame = Message() } }
local enxMessage, infMessage = Enchantrix_Manifest.messageFrame, Informant.Manifest.messageFrame
Client.Tick()
Expect(enxMessage, "CENTER>CENTER -1280.0,150.0", "the Enchantrix warning must move to the game monitor")
Expect(infMessage, "CENTER>CENTER -1280.0,150.0", "the Informant warning must move to the game monitor")
local swatterLate = Swatter()
Client.Tick()
Expect(swatterLate, "CENTER>CENTER -1280.0,0.0", "the error window made later must move to the game monitor")
Diag("AuctioneerAnchors=5/5", "diagnostics must count five moved windows")

-- 7. The game on the right half: delta 1280,0
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(help, "CENTER>CENTER 1280.0,0.0", "the help window must follow the game to the right half")
Expect(prompt, "TOP>TOP 1280.0,-100.0", "the prompt must follow the game to the right half")
Expect(enxMessage, "CENTER>CENTER 1280.0,150.0", "the Enchantrix warning must follow the game to the right half")
Expect(infMessage, "CENTER>CENTER 1280.0,150.0", "the Informant warning must follow the game to the right half")
Expect(swatterLate, "CENTER>CENTER 1280.0,0.0", "the error window must follow the game to the right half")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 8. The table path gone (a reload of the addon's tables): the frame is forgotten, no error
Informant = nil
Client.Tick()
Diag("AuctioneerAnchors=4/5", "a warning no longer reachable must not be counted")
Informant = { Manifest = { messageFrame = infMessage } }
Client.Tick()
Expect(infMessage, "CENTER>CENTER -1280.0,150.0", "the warning reachable again must still be held")

-- 9. A dragged window is left alone; unspanned puts moved windows back
prompt:ClearAllPoints()
prompt:SetPoint("TOP", UIParent, "TOP", -900, -300)
help:ClearAllPoints()
help:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 200, 1000)
Client.Tick()
Expect(prompt, "TOP>TOP -900.0,-300.0", "a dragged prompt must be left alone")
Expect(help, "TOPLEFT>BOTTOMLEFT 200.0,1000.0", "a dragged help window must be left alone")
Client.spanned = false
Client.Tick()
Expect(enxMessage, "CENTER>CENTER 0.0,150.0", "unspanned, the Enchantrix warning must go back to its default")
Expect(infMessage, "CENTER>CENTER 0.0,150.0", "unspanned, the Informant warning must go back to its default")
Expect(swatterLate, "CENTER>CENTER 0.0,0.0", "unspanned, the error window must go back to its default")
Expect(prompt, "TOP>TOP -900.0,-300.0", "unspanned, a dragged prompt must stay where the player put it")
Expect(dialog, "CENTER>CENTER 0.0,0.0", "unspanned, a settings window must stay untouched")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 10. A protected prompt (its secure Yes button) is not moved in combat, and is once combat ends
Client.Reset({ loaded = { Stubby = true, Enchantrix = true } })
Client.LoadOffhand()
-- A non-secure parent can contain the secure Yes button.
prompt = Prompt(false)
local yes = Client.Frame("AutoDEPromptYes", prompt, { protected = true })
yes:SetPoint("CENTER")
Client.combat = true
Client.Load(PATH)
Client.Tick()
Expect(prompt, "TOP>TOP 0.0,-100.0", "a protected prompt must not move in combat")
Client.combat = false
Client.Tick()
Expect(prompt, "TOP>TOP -1280.0,-100.0", "a protected prompt must move once combat ends")

-- 11. Diagnostics and errors
Diag("AuctioneerAnchors=1/5", "diagnostics must count the moved prompt")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: Auctioneer bridge (inert loads, Swatter or Stubby, windows fit, late frames, get paths, combat, dragged, left alone, unspanned, right half)")
