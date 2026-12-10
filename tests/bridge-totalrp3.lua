-- Bridges/TotalRP3/Bridge.lua: inert loads (also for the wrong folder name); the toolbar, target
-- frame (both defaults, refitted at once), dashboard windows, copy dialogs and chat link tooltip
-- moved onto the game rectangle on the left and right layouts; a window made later; native
-- StaticPopups left untouched (handled by core without hooks); dragged windows left alone;
-- unspanned goes back; the reset spot's get with the frame absent.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/TotalRP3/Bridge.lua"
local ID = "TotalRP3"
local LOADED = { loaded = { totalRP3 = true } }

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

local function Window(name, point, x, y)
    local f = Client.Frame(name, UIParent, { shown = false })
    f:SetPoint(point, UIParent, point, x, y)
    return f
end

-- Blizzard's pooled static popups, hidden until used.
local function Popups()
    local list = {}
    for i = 1, 4 do list[i] = Client.Frame("StaticPopup" .. i, UIParent, { shown = false }) end
    return list
end

-- StaticPopup_Show: which, StaticPopup_SetUpPosition's TOP anchor (added without clearing), Show.
local function PopupShow(f, which)
    f.which = which
    f:SetPoint("TOP", UIParent, "TOP", 0, -135)
    f:Show()
end

-- UI/Popup.lua show*Popup, right after StaticPopup_Show.
local function Recentre(f)
    f:ClearAllPoints()
    f:SetPoint("CENTER", UIParent, "CENTER")
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Total RP 3 is not loaded, under another folder name, or on a non-Forever client
Inert(nil, "without totalRP3")
Inert({ loaded = { TotalRP3 = true } }, "with only a TotalRP3 folder")
Inert({ loaded = { totalRP3 = true }, toc = 120107 }, "on a non-Forever client")

-- 3. Active, game on the left half: TOP, BOTTOM and CENTER delta -1280,0
Client.Reset(LOADED)
Client.LoadOffhand()
local toolbar = Window("TRP3_ToolbarFrame", "TOP", 0, -30)                -- ToolbarFrame.lua LoadPosition
local target = Window("TRP3_TargetFrame", "BOTTOM", 0, 200)               -- TargetFrame.lua reposition
local currently = Window("TRP3_CurrentlyFrame", "CENTER", 0, 0)           -- Currently.xml
local npc = Window("TRP3_NPCTalkFrame", "CENTER", 0, 0)                   -- Dashboard.xml
local link = Window("TRP3_LinkCopyDialog", "CENTER", 0, 30)               -- LinkCopyDialog.xml
local ref = Window("TRP3_RefTooltip", "BOTTOM", 0, 80)                    -- ChatLinks.xml
local popups = Popups()
Client.Load(PATH)
assert(Listed(), "the bridge must register when totalRP3 is loaded on Forever")
assert(Client.addon.Bridges:Get(ID).addons[1] == "totalRP3", "the bridge must cover the totalRP3 folder")
Client.Tick()
Expect(toolbar, "TOP>TOP -1280.0,-30.0", "the toolbar must move to the game monitor")
Expect(target, "BOTTOM>BOTTOM -1280.0,200.0", "the target frame must move to the game monitor")
Expect(currently, "CENTER>CENTER -1280.0,0.0", "the currently frame must move to the game monitor")
Expect(npc, "CENTER>CENTER -1280.0,0.0", "the NPC talk frame must move to the game monitor")
Expect(link, "CENTER>CENTER -1280.0,30.0", "the link copy dialog must move to the game monitor")
Expect(ref, "BOTTOM>BOTTOM -1280.0,80.0", "the chat link tooltip must move to the game monitor")
Diag("TotalRP3Anchors=6/7", "diagnostics must count six moved windows")
Diag("TotalRP3Resets=0/1", "diagnostics must count no moved reset spot")

-- 4. The copy popup, created on first use, is picked up by the next tick
local copy = Window("TRP3_StaticPopUpCopyDropdown", "CENTER", 0, 30)      -- Popup.lua GetCopyTextPopup
Client.Tick()
Expect(copy, "CENTER>CENTER -1280.0,30.0", "the copy popup created later must move to the game monitor")

-- 5. The game on the right half
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(toolbar, "TOP>TOP 1280.0,-30.0", "the toolbar must follow the game to the right half")
Expect(target, "BOTTOM>BOTTOM 1280.0,200.0", "the target frame must follow the game to the right half")
Expect(copy, "CENTER>CENTER 1280.0,30.0", "the copy popup must follow the game to the right half")
Expect(ref, "BOTTOM>BOTTOM 1280.0,80.0", "the chat link tooltip must follow the game to the right half")

-- 6. The target frame: its button update keeps its own offsets; both resets are refitted at once
target:Show()
local anchor, _, _, tfX, tfY = target:GetPoint(1)                        -- TargetFrame.lua button update
target:ClearAllPoints()
target:SetPoint(anchor, tfX, tfY)
Expect(target, "BOTTOM>BOTTOM 1280.0,200.0", "a button update must keep the moved target frame")
target:ClearAllPoints()                                                  -- options reset button
target:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
Expect(target, "CENTER>CENTER 1280.0,0.0", "the reset button's spot must be refitted at once")
Diag("TotalRP3Resets=1/1", "diagnostics must count the moved reset spot")
target:ClearAllPoints()                                                  -- TRP3_API.target.reset
target:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 200)
Expect(target, "BOTTOM>BOTTOM 1280.0,200.0", "the /trp3 reset spot must be refitted at once")
Diag("TotalRP3Resets=0/1", "the reset spot must no longer count once the frame left it")

-- 7. Native StaticPopup frames remain untouched and unhooked by this bridge (handled in core)
local p1 = popups[1]
PopupShow(p1, "TRP3_CONFIRM")
Recentre(p1)
Client.Tick()
Expect(p1, "CENTER>CENTER 0.0,0.0", "TotalRP3 bridge must leave StaticPopup1 for core handling")
assert(#(p1.hooks.OnShow or {}) == 0 and #(p1.hooks.OnHide or {}) == 0 and rawget(p1, "SetPoint") == nil,
    "TotalRP3 bridge must not install hooks or scripts on native StaticPopup1")
p1:Hide()
p1:ClearAllPoints()
Diag("TotalRP3Anchors=7/7", "diagnostics must count the 7 TRP3_ windows")

-- 8. Dragged windows are left alone; unspanned puts moved windows back
toolbar:ClearAllPoints()
toolbar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 300, 900)          -- ToolbarFrame.lua OnDragStop
currently:ClearAllPoints()
currently:SetPoint("CENTER", UIParent, "CENTER", 400, 80)
Client.Tick()
Expect(toolbar, "TOPLEFT>BOTTOMLEFT 300.0,900.0", "a dragged toolbar must be left alone")
Expect(currently, "CENTER>CENTER 400.0,80.0", "a dragged currently frame must be left alone")
Client.spanned = false
Client.Tick()
Expect(target, "BOTTOM>BOTTOM 0.0,200.0", "unspanned, the target frame must go back to its default")
Expect(npc, "CENTER>CENTER 0.0,0.0", "unspanned, the NPC talk frame must go back to its default")
Expect(currently, "CENTER>CENTER 400.0,80.0", "unspanned, a dragged frame must stay where the player put it")
Diag("TotalRP3Anchors=0/7", "unspanned, diagnostics must count no moved window")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 9. A saved (dragged) target frame spot is not touched; the reset spot's get without the frame
Client.Reset(LOADED)
Client.LoadOffhand()
target = Window("TRP3_TargetFrame", "BOTTOMLEFT", 120, 340)
Client.Load(PATH)
Client.Tick()
Expect(target, "BOTTOMLEFT>BOTTOMLEFT 120.0,340.0", "a saved target frame spot must be left alone")
Client.Reset(LOADED)
Client.LoadOffhand()
Client.Load(PATH)
Client.Tick()
Diag("TotalRP3Anchors=0/7", "without frames, diagnostics must count none")
Diag("TotalRP3Resets=0/1", "without the target frame, the reset spot must count none")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: TotalRP3 bridge (inert loads, windows fit, target frame resets, popups, dragged, unspanned)")
