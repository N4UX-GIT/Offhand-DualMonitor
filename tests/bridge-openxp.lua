-- Bridges/OpenXP/Bridge.lua: inert loads, the card, arrow, flight bar, fallback button spots,
-- windows, dialog and menu moved from their default spots onto the game rectangle, the flight bar
-- refitted when the addon re-anchors it, the item button and target list put beside the moved
-- card again (and beside the default when it goes back), not in combat, not when dragged, not at
-- the fallback spot, without the saved variable or the card, unspanned and right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/OpenXP/Bridge.lua"
local ID = "OpenXP"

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

-- UI/Card.lua: 300x200 here, RIGHT -40,120 on UIParent. The mock has no layout, so the card's
-- edges are worked out from its RIGHT anchor (UIParent 5120x1440, scale 1).
local function Card()
    local f = Client.Frame("OpenXPCard", UIParent, { shown = false })
    f:SetSize(300, 200)
    f:SetPoint("RIGHT", UIParent, "RIGHT", -40, 120)
    function f:GetRight()
        local point, _, _, x = self:GetPoint(1)
        return point == "RIGHT" and 5120 + x or nil
    end
    function f:GetLeft()
        local right = self:GetRight()
        return right and right - 300 or nil
    end
    function f:GetTop()
        local point, _, _, _, y = self:GetPoint(1)
        return point == "RIGHT" and 720 + y + 100 or nil
    end
    return f
end

-- UI/ActionButtons.lua: the secure item button (36 wide) and the target list (holds secure
-- buttons), both protected.
local function Buttons()
    local item = Client.Frame("OpenXPItemButton", UIParent, { kind = "Button", protected = true })
    item:SetSize(36, 36)
    local box = Client.Frame("OpenXPTargets", UIParent, { protected = true })
    box:SetSize(190, 46)
    return item, box
end

-- UI/ActionButtons.lua BesideCard and Buttons.Place, as the addon runs them.
local function Beside(f, card, dy)
    local left, top = card:GetLeft(), card:GetTop() - dy
    f:ClearAllPoints()
    if left - 8 - f:GetWidth() >= 0 then
        f:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", left - 8, top)
    else
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", card:GetRight() + 8, top)
    end
end

local function Place(item, box, card)
    Beside(item, card, 0)
    Beside(box, card, 52)
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when OpenXP is not loaded
Inert(nil, "without OpenXP")

-- 3. Inert on a non-Forever client
Inert({ loaded = { OpenXP = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active, game on the left half: RIGHT delta -2560, CENTER and TOP -1280; the buttons the addon
--    placed beside the card's default follow the moved card
Client.Reset({ loaded = { OpenXP = true } })
Client.LoadOffhand()
_G.OpenXPDB = { settings = {} }
local card = Card()
local item, box = Buttons()
Place(item, box, card)
Expect(item, "TOPRIGHT>BOTTOMLEFT 4772.0,940.0", "the addon places the item button beside the default card")
local arrow = Client.Frame("OpenXPArrow", UIParent, { kind = "Button", shown = false })
arrow:SetPoint("CENTER", UIParent, "CENTER", 0, 220)
local bar = Client.Frame("OpenXPFlightBar", UIParent, { kind = "StatusBar", shown = false })
bar:SetPoint("TOP", UIParent, "TOP", 0, -120)
Client.Load(PATH)
assert(Listed(), "the bridge must register when OpenXP is loaded on Forever")
Client.Tick()
Expect(card, "RIGHT>RIGHT -2600.0,120.0", "the card must move to the game monitor")
Expect(arrow, "CENTER>CENTER -1280.0,220.0", "the arrow must move to the game monitor")
Expect(bar, "TOP>TOP -1280.0,-120.0", "the flight bar must move to the game monitor")
Expect(item, "TOPRIGHT>BOTTOMLEFT 2212.0,940.0", "the item button must follow the moved card")
Expect(box, "TOPRIGHT>BOTTOMLEFT 2212.0,888.0", "the target list must follow the moved card")
Diag("OpenXPAnchors=3/12", "diagnostics must count three moved frames")
Diag("OpenXPBesideCard=2", "diagnostics must count two frames put beside the card")

-- 5. Nothing changed: the next ticks leave the buttons as they are
item:ClearAllPoints()
item:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", 2000, 900)
Client.Tick()
Expect(item, "TOPRIGHT>BOTTOMLEFT 2000.0,900.0", "the buttons are only placed again after the card moved")

-- 6. Timers.PlaceBar re-anchors the bar on every flight: refitted at once
bar:ClearAllPoints()
bar:SetPoint("TOP", UIParent, "TOP", 0, -120)
Expect(bar, "TOP>TOP -1280.0,-120.0", "the flight bar must be refitted as soon as the addon places it")

-- 7. Windows, the dialog and the menu, built on first use after load, are picked up by the next tick
local settings = Client.Frame("OpenXPSettings", UIParent)
settings:SetPoint("CENTER", 0, 40)
local confirm = Client.Frame("OpenXPConfirm", UIParent)
confirm:SetPoint("CENTER", 0, 120)
local menu = Client.Frame("OpenXPMenu", UIParent)
menu:SetPoint("CENTER")
Client.Tick()
Expect(settings, "CENTER>CENTER -1280.0,40.0", "the settings window must move to the game monitor")
Expect(confirm, "CENTER>CENTER -1280.0,120.0", "the confirm dialog must move to the game monitor")
Expect(menu, "CENTER>CENTER -1280.0,0.0", "the menu without an anchor must move to the game monitor")

-- 8. In combat the card follows the game to the right half (back at its default there); the
--    buttons wait for the end of combat and then go beside the card's default
Client.combat = true
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(card, "RIGHT>RIGHT -40.0,120.0", "on the right half the card is at the addon's own spot")
Expect(item, "TOPRIGHT>BOTTOMLEFT 2000.0,900.0", "the secure item button must not move in combat")
Expect(settings, "CENTER>CENTER 1280.0,40.0", "the settings window must follow the game to the right half")
Client.combat = false
Client.Tick()
Expect(item, "TOPRIGHT>BOTTOMLEFT 4772.0,940.0", "after combat the item button must go beside the card")
Expect(box, "TOPRIGHT>BOTTOMLEFT 4772.0,888.0", "after combat the target list must go beside the card")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()
Expect(item, "TOPRIGHT>BOTTOMLEFT 2212.0,940.0", "the item button must follow the card back to the left half")

-- 9. A dragged item button (settings.itemButtonPos) is left alone; the target list still follows
item:ClearAllPoints()
item:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", 1500, 600)
_G.OpenXPDB.settings.itemButtonPos = { "TOPRIGHT", "BOTTOMLEFT", 1500, 600 }
Client.spanned = false
Client.Tick()
Expect(card, "RIGHT>RIGHT -40.0,120.0", "unspanned, the card must go back to its default")
Expect(item, "TOPRIGHT>BOTTOMLEFT 1500.0,600.0", "a dragged item button must be left alone")
Expect(box, "TOPRIGHT>BOTTOMLEFT 4772.0,888.0", "unspanned, the target list must go beside the card's default")
Expect(arrow, "CENTER>CENTER 0.0,220.0", "unspanned, the arrow must go back to its default")
Client.spanned = true
Client.Tick()

-- 10. A dragged card is left alone, and so are the buttons beside it
card:ClearAllPoints()
card:SetPoint("RIGHT", UIParent, "RIGHT", -1000, 0)
Place(item, box, card)
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(card, "RIGHT>RIGHT -1000.0,0.0", "a dragged card must be left alone")
Expect(box, "TOPRIGHT>BOTTOMLEFT 3812.0,768.0", "the buttons beside a dragged card must be left alone")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 11. Buttons at the fallback spot (a card without a rectangle) move as plain spots, out of combat
Client.Reset({ loaded = { OpenXP = true } })
Client.LoadOffhand()
item, box = Buttons()
item:SetPoint("CENTER", UIParent, "CENTER", -200, 0)
box:SetPoint("CENTER", UIParent, "CENTER", -200, -60)
Client.combat = true
Client.Load(PATH)
Client.Tick()
Expect(item, "CENTER>CENTER -200.0,0.0", "the protected item button must not move in combat")
Client.combat = false
Client.Tick()
Expect(item, "CENTER>CENTER -1480.0,0.0", "the item button at the fallback spot must move after combat")
Expect(box, "CENTER>CENTER -1480.0,-60.0", "the target list at the fallback spot must move after combat")
Diag("OpenXPBesideCard=0", "without a card nothing is put beside it")

-- 12. The card created after load, without OpenXPDB: picked up, the buttons follow
_G.OpenXPDB = nil
card = Card()
item:ClearAllPoints()
box:ClearAllPoints()
Place(item, box, card)
Client.Tick()
Expect(card, "RIGHT>RIGHT -2600.0,120.0", "a card created after load must move on the next tick")
Expect(item, "TOPRIGHT>BOTTOMLEFT 2212.0,940.0", "without the saved variable the item button must follow the card")
_G.OpenXPDB = { settings = "not a table" }
Client.spanned = false
Client.Tick()
Expect(box, "TOPRIGHT>BOTTOMLEFT 4772.0,888.0", "a malformed saved variable must not stop the target list")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")
_G.OpenXPDB = nil

print("PASS: OpenXP bridge (inert loads, frames fit, refit, beside the moved card, combat, dragged button and card, fallback spots, late card, no saved variable, unspanned, right half)")
