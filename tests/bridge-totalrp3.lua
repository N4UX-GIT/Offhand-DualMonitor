-- Bridges/TotalRP3/Bridge.lua: inert loads (also for the wrong folder name); the toolbar, target
-- frame (both defaults, refitted at once), dashboard windows, copy dialogs and chat link tooltip
-- moved onto the game rectangle on the left and right layouts; a window made later; Total RP 3's
-- own static popups moved while shown and put back as they hide, other popups and TOP-anchored
-- ones never touched; dragged windows left alone; unspanned goes back; the reset spot's get with
-- the frame absent.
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
Diag("TotalRP3Anchors=6/11", "diagnostics must count six moved windows")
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

-- 7. Total RP 3's own popup: moved as soon as it is re-centred, put back as it hides
local p1, p2, p3 = popups[1], popups[2], popups[3]
PopupShow(p1, "TRP3_CONFIRM")
Expect(p1, "TOP>TOP 0.0,-135.0", "a popup at Blizzard's TOP spot must be left to Offhand's popup handling")
Recentre(p1)
Expect(p1, "CENTER>CENTER 1280.0,0.0", "a re-centred TRP3_ popup must move to the game monitor at once")
PopupShow(p2, "PARTY_INVITE")
Expect(p2, "TOP>TOP 0.0,-135.0", "another dialog's TOP-anchored popup must not be touched")
Client.Tick()
Expect(p2, "TOP>TOP 0.0,-135.0", "another dialog's TOP-anchored popup must stay untouched")
PopupShow(p3, "TRP3_AUTOMATION_CREATE_PROFILE")
Client.Tick()
Expect(p3, "TOP>TOP 0.0,-135.0", "a TRP3_ popup at Blizzard's TOP spot must not be touched")
p3:Hide()
p3:ClearAllPoints()
PopupShow(p3, "OTHER_ADDON_DIALOG")
Recentre(p3)
Client.Tick()
Expect(p3, "CENTER>CENTER 0.0,0.0", "another addon's centred popup must not be touched")
p2:Hide()
p3:Hide()

-- 8. The game moves while the popup shows: it follows; then it hides and goes back at once
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()
Expect(p1, "CENTER>CENTER -1280.0,0.0", "a shown TRP3_ popup must follow the game")
p1:Hide()
Expect(p1, "CENTER>CENTER 0.0,0.0", "a hidden popup must go back to Total RP 3's CENTER 0,0")
Client.Tick()
Expect(p1, "CENTER>CENTER 0.0,0.0", "a hidden popup must stay at Total RP 3's spot")
Diag("TotalRP3Anchors=7/11", "a hidden popup must not count as moved")

-- 9. The next dialog in that popup starts from the anchor it would have without Offhand
PopupShow(p1, "PARTY_INVITE")
Expect(p1, "CENTER>CENTER 0.0,0.0 | TOP>TOP 0.0,-135.0", "a reused popup must hold the anchors it would have without Offhand")
Client.Tick()
Expect(p1, "CENTER>CENTER 0.0,0.0 | TOP>TOP 0.0,-135.0", "a reused popup must not be touched")
p1:Hide()
p1:ClearAllPoints()

-- 10. A popup hidden while this file holds it is put back by the next tick too
PopupShow(p1, "TRP3_INFO")
Recentre(p1)
Expect(p1, "CENTER>CENTER -1280.0,0.0", "a TRP3_INFO popup must move to the game monitor")
p1.shown = false                                                       -- hidden without its OnHide
Client.Tick()
Expect(p1, "CENTER>CENTER 0.0,0.0", "the next tick must put a hidden popup back")
p1:Show()
Client.Tick()
Expect(p1, "CENTER>CENTER -1280.0,0.0", "shown again with its TRP3_ dialog, the popup must move again")

-- 11. Dragged windows are left alone; unspanned puts moved windows back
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
Expect(p1, "CENTER>CENTER 0.0,0.0", "unspanned, the popup must go back to Total RP 3's spot")
Expect(currently, "CENTER>CENTER 400.0,80.0", "unspanned, a dragged frame must stay where the player put it")
Diag("TotalRP3Anchors=0/11", "unspanned, diagnostics must count no moved window")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 12. A saved (dragged) target frame spot is not touched; the reset spot's get without the frame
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
Diag("TotalRP3Anchors=0/11", "without frames, diagnostics must count none")
Diag("TotalRP3Resets=0/1", "without the target frame, the reset spot must count none")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: TotalRP3 bridge (inert loads, windows fit, target frame resets, popups, dragged, unspanned)")
