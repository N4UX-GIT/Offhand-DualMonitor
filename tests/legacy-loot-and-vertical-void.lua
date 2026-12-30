-- Source-backed synthetic legacy/modern regressions. Only local Offhand code
-- executes. Native lifecycle mocks model stock 3.3.5a FrameXML, not item rolls
-- or the game's protected/taint execution rules.
local input = assert(io.open("tests/party-editmode-and-void-rescue.lua", "r"))
local fixture = input:read("*a")
input:close()
local boundary = assert(fixture:find("addon.HUD:HookFrames()\n\n-- =", 1, true))
fixture = fixture:sub(1, boundary - 1)

local function Run(name, probes)
    local env = setmetatable({}, {__index = _G})
    env._G = env
    env.loadfile = function(path)
        local chunk, message = loadfile(path)
        if chunk then setfenv(chunk, env) end
        return chunk, message
    end
    env.dofile = function(path) return assert(env.loadfile(path))() end
    local chunk = assert(loadstring(fixture .. "\n" .. probes, "@" .. name))
    setfenv(chunk, env)
    chunk()
    print("PASS: " .. name)
end

local legacy = [=[
addon.isLegacyWrath, addon.isRetail, addon.isForever = true, false, false
addon.clientBuild = "12340"
metrics.screenWidth, metrics.screenHeight = 3840, 2160
metrics.physicalWidth, metrics.physicalHeight = 3840, 2160
metrics.gameLeft, metrics.gameRight, metrics.gameBottom, metrics.gameTop = 1920, 3840, 1080, 2160
metrics.workspaceLeft, metrics.workspaceRight, metrics.workspaceBottom, metrics.workspaceTop = 0, 1920, 1080, 2160
metrics.gameWidth, metrics.gameHeight, metrics.workspaceWidth, metrics.workspaceHeight = 1920, 1080, 1920, 1080
UIParent.GetWidth = function() return 3840 end
UIParent.GetHeight = function() return 2160 end
UIParent.GetTop, UIParent.GetRight = UIParent.GetHeight, UIParent.GetWidth
-- Original Wrath uses numbered stock frames with permanent XML anchors.
-- AlertFrame_FixAnchors runs on native Show/Hide and moves dependent alerts,
-- not the native rows. Use the reviewed stock chain, not an invented container.
NUM_GROUP_LOOT_FRAMES = 4
GroupLootContainer, GroupLootContainer_Update = nil, nil
local nativeReflows, preloadAttempts, hooksInstalled = 0, 0, 0
C_AddOns.LoadAddOn = function(name)
    if name == "Blizzard_GroupLoot" then preloadAttempts = preloadAttempts + 1 end
    return nil, "MISSING"
end
local stock = {}
for i=1,4 do
    local row = CreateFrame("Frame", "GroupLootFrame"..i, UIParent)
    row:SetSize(253,84)
    row:Hide()
    stock[i] = {"BOTTOM", i==1 and UIParent or _G["GroupLootFrame"..(i-1)],
        i==1 and "BOTTOM" or "TOP", 0, i==1 and 60 or 15}
    row:SetPoint(unpack(stock[i]))
    row.GetRect = function(self) return self:GetLeft(), self:GetBottom(), self:GetWidth(), self:GetHeight() end
end
AchievementAlertFrame1 = CreateFrame("Button", "AchievementAlertFrame1", UIParent)
AchievementAlertFrame1:SetSize(300, 88)
AchievementAlertFrame1:Hide()
DungeonCompletionAlertFrame1 = CreateFrame("Button", "DungeonCompletionAlertFrame1", UIParent)
DungeonCompletionAlertFrame1:SetSize(336, 80)
DungeonCompletionAlertFrame1:Hide()
AlertFrame_FixAnchors = function()
    nativeReflows = nativeReflows + 1
    local top = UIParent
    for i=4,1,-1 do
        if _G["GroupLootFrame"..i]:IsShown() then top = _G["GroupLootFrame"..i]; break end
    end
    local function AnchorAlert(frame, relative)
        frame:ClearAllPoints()
        frame:SetPoint("BOTTOM", relative, relative==UIParent and "BOTTOM" or "TOP", 0, relative==UIParent and 128 or 10)
    end
    AnchorAlert(AchievementAlertFrame1, top)
    local later = AchievementAlertFrame2
    if later and later:IsShown() then top = later
    elseif AchievementAlertFrame1:IsShown() then top = AchievementAlertFrame1 end
    AnchorAlert(DungeonCompletionAlertFrame1, top)
end
local nativeHook = hooksecurefunc
hooksecurefunc = function(target, ...)
    if target == "AlertFrame_FixAnchors" then hooksInstalled = hooksInstalled + 1 end
    return nativeHook(target, ...)
end
local shows, hides = 0, 0
for i=1,4 do
    local row = _G["GroupLootFrame"..i]
    row:SetScript("OnShow", function() shows=shows+1; AlertFrame_FixAnchors() end)
    row:SetScript("OnHide", function() hides=hides+1; AlertFrame_FixAnchors() end)
end
local function SamePoint(frame, p)
    local a,b,c,x,y = frame:GetPoint(1)
    return a==p[1] and b==p[2] and c==p[3] and math.abs(x-p[4])<.001 and math.abs(y-p[5])<.001
end
local function Center(row)
    local point, relative, rp, x, y = row:GetPoint(1)
    assert(point=="CENTER" and relative==UIParent and rp=="BOTTOMLEFT", row:GetName().." not placed by legacy adapter")
    local s = row:GetEffectiveScale()/UIParent:GetEffectiveScale()
    x,y=x*s,y*s
    assert(x-row:GetWidth()*s/2 >= metrics.gameLeft and x+row:GetWidth()*s/2 <= metrics.gameRight)
    assert(y-row:GetHeight()*s/2 >= metrics.gameBottom and y+row:GetHeight()*s/2 <= metrics.gameTop)
    return x,y
end
local function AssertStock(i)
    assert(SamePoint(_G["GroupLootFrame"..i], stock[i]), "legacy slot "..i.." lost native anchor")
end
addon.HUD:HookFrames()
addon.HUD:PositionMainhandTransientFrames(metrics)
local ok, reason = addon.HUD:SetGroupLootMoverShown(true)
assert(ok and reason=="shown" and OffhandGroupLootMover:IsShown(), "legacy preview unavailable")
local diag=addon.HUD:GetGroupLootDiagnostics(metrics)
assert(diag.loaded and diag.presenter=="legacy-rows" and diag.rowMoverPrepared and diag.rowMoverActive
    and diag.rowsMoved==0 and diag.triggerCount==4 and not diag.conflict, "legacy presenter not prepared with no active roll")
assert(preloadAttempts==0 and hooksInstalled==1, "legacy setup must not load unavailable modern module or duplicate hooks")
assert(OffhandGroupLootMover:GetWidth()==253 and OffhandGroupLootMover:GetHeight()==84)
for i=1,4 do AssertStock(i) end
assert(shows==0 and hides==0, "preview must not show native loot rows")
local preview=OffhandGroupLootMover
preview:GetScript("OnDragStart")(preview)
preview:ClearAllPoints()
preview:SetPoint("CENTER",UIParent,"BOTTOMLEFT",3100,1600)
preview:GetScript("OnDragStop")(preview)
assert(math.abs(addon.db.groupLootPosition.x-(3100-1920)/1920)<.001)
assert(math.abs(addon.db.groupLootPosition.y-(1600-1080)/1080)<.001)
addon.HUD:SetGroupLootMoverShown(false)

local first, second, third, fourth = GroupLootFrame1, GroupLootFrame2, GroupLootFrame3, GroupLootFrame4
local nativeShow, nativeHide = first:GetScript("OnShow"), first:GetScript("OnHide")
first.rollID, first.rollTime = 101, 60000
first.NativeChoice = function() return "need" end
combatLocked=true
first:Show()
local x,y=Center(first)
assert(x==3100 and y==1600, "first in-combat roll not immediately placed")
second.rollID,second.rollTime=102,50000
second:Show()
local _,y2=Center(second)
assert(y2-y==99 and shows==2 and hides==0, "second roll must use native-height gap")
assert(first.rollID==101 and first.rollTime==60000 and first.NativeChoice()=="need")
assert(first:GetScript("OnShow")==nativeShow and first:GetScript("OnHide")==nativeHide)
assert(select(2,AchievementAlertFrame1:GetPoint(1))==second, "native alert must retain its dependency")
assert(addon.HUD:GetGroupLootDiagnostics(metrics).rowsMoved==2)
assert(not addon.HUD:SetGroupLootMoverShown(true), "preview must remain blocked in combat")
assert(not addon.HUD:ResetGroupLootPosition(), "reset must remain blocked in combat")
first:Hide()
local _,remaining=Center(second)
assert(remaining==1600 and second:IsShown() and second.rollID==102, "remaining sparse roll must compact without visibility or lifecycle changes")
AssertStock(1)
LeaveCombat()

first:Show()
third:Show()
second.scale,third.scale=1.5,.5
addon.db.groupLootPosition={x=.99,y=.99}
assert(addon.HUD:SetGroupLootStackDirection("UP"))
local x1,y1=Center(first)
local x2,y2=Center(second)
local x3,y3=Center(third)
assert(math.abs(x1-x2)<.001 and math.abs(x2-x3)<.001)
assert(y2-y1 > (84+84*1.5)/2 and y3-y2 > (84*1.5+84*.5)/2, "mixed scales must not overlap")
addon.db.groupLootPosition={x=.01,y=.01}
assert(addon.HUD:SetGroupLootStackDirection("DOWN"))
local _,d1=Center(first)
local _,d2=Center(second)
local _,d3=Center(third)
assert(d1>d2 and d2>d3, "downward layout not honored")
local beforeWrites=first.setPointCalls
addon.HUD:PositionMainhandTransientFrames(metrics)
assert(first.setPointCalls==beforeWrites and hooksInstalled==1, "idle placement must not churn")

-- Native scripts and roll payloads remain untouched, including when a vendor
-- claims a hidden row or a late protected row makes the chain ineligible.
local external=makeMockFrame("LegacyCustomMover",100,100)
first:ClearAllPoints()
first:SetPoint("BOTTOM", external,"TOP",0,22)
local custom={first:GetPoint(1)}
addon.HUD.popupTicker.callback()
assert(SamePoint(first,custom) and addon.HUD:GetGroupLootDiagnostics().conflict, "generic rescue stole a custom roll row")
AssertStock(2); AssertStock(3)
assert(not addon.HUD:SetGroupLootMoverShown(true))
first:ClearAllPoints(); first:SetPoint(unpack(stock[1]))
addon.HUD:PositionMainhandTransientFrames(metrics)
Center(first)
fourth.IsProtected=function() return true end
local protectedWrites=fourth.setPointCalls
addon.HUD:PositionMainhandTransientFrames(metrics)
assert(fourth.setPointCalls==protectedWrites and addon.HUD:GetGroupLootDiagnostics().conflict)
fourth.IsProtected=function() return false end
-- A native/custom frame can refuse a new anchor; do not leave it detached.
local originalSetPoint=third.SetPoint
third.SetPoint=function(self, point, ...) if point~="CENTER" then return originalSetPoint(self,point,...) end end
addon.HUD:PositionMainhandTransientFrames(metrics)
assert(addon.HUD:GetGroupLootDiagnostics().conflict=="legacy-anchor-rejected")
for i=1,4 do AssertStock(i) end
third.SetPoint=originalSetPoint
assert(addon.HUD:ResetGroupLootPosition())
for i=1,3 do Center(_G["GroupLootFrame"..i]) end
assert(addon.db.groupLootPosition.x==nil and addon.db.groupLootPosition.y==nil)
assert(addon.HUD:SetGroupLootMoverShown(true))
metrics.isSpanned=false
addon.HUD:PositionMainhandTransientFrames(metrics)
assert(not preview:IsShown() and not addon.HUD:GetGroupLootDiagnostics().rowMoverActive)
for i=1,4 do AssertStock(i) end
assert(first:IsShown() and second:IsShown() and third:IsShown() and not fourth:IsShown())
metrics.isSpanned=true
addon.HUD:PositionMainhandTransientFrames(metrics)
Center(first); Center(second); Center(third)
addon.db.seamRedirect=false
addon.HUD:PositionMainhandTransientFrames(metrics)
for i=1,4 do AssertStock(i) end
addon.db.seamRedirect=true
addon.HUD:PositionMainhandTransientFrames(metrics)
Center(first)
first:Hide();second:Hide();third:Hide()
for i=1,4 do AssertStock(i) end
assert(addon.HUD:ResetGroupLootPosition() and addon.HUD:SetGroupLootMoverShown(true))
assert(shows==4 and hides==4 and nativeReflows==8, "addon changed native row visibility or drove alert lifecycle")
-- Accidental UIPanel registration must not turn the roll into a workspace panel.
UIPanelWindows.GroupLootFrame1={area="center"}
addon.Canvas:TryMakeFrameDraggable(first)
assert(not first._OffhandMovable and not addon.Canvas:RescuePanelFromVoid(first,metrics))

-- Real FrameXML anchors alerts by slot number, including when a later
-- achievement is visible but its root has expired. Model those dependencies
-- independently of the generic mock's rectangle methods.
local achievement, dungeon = AchievementAlertFrame1, DungeonCompletionAlertFrame1
local function AlertBottom(alert)
    local point, relative, relativePoint, x, y = alert:GetPoint(1)
    assert(point == "BOTTOM" and relativePoint == "TOP" and x == 0)
    if relative == first or relative == second or relative == third then
        local _, center = Center(relative)
        return center + relative:GetHeight() * relative:GetEffectiveScale() / 2 + y
    end
    if relative == achievement or relative == AchievementAlertFrame2 then
        return AlertBottom(relative) + relative:GetHeight() + y
    end
    error("unexpected alert anchor")
end
local function AssertAboveRolls(alert)
    local bottom = AlertBottom(alert)
    for _, roll in ipairs({first, second, third}) do
        if roll:IsShown() then
            local _, center = Center(roll)
            assert(bottom >= center + roll:GetHeight() * roll:GetEffectiveScale() / 2,
                alert:GetName() .. " overlaps " .. roll:GetName())
        end
    end
end

second.scale, third.scale = 1, 1
assert(addon.HUD:SetGroupLootMoverShown(false))
assert(addon.HUD:SetGroupLootStackDirection("DOWN"))
first:Show()
third:Show() -- sparse slots 1 and 3
combatLocked = true
dungeon:Show()
AlertFrame_FixAnchors()
AssertAboveRolls(dungeon)
assert(SamePoint(dungeon, {"BOTTOM", first, "TOP", 0, 10}))
LeaveCombat()

achievement:Show()
AlertFrame_FixAnchors()
AssertAboveRolls(achievement)
AssertAboveRolls(dungeon)
assert(SamePoint(dungeon, {"BOTTOM", achievement, "TOP", 0, 10}), "native alert chain changed")

AchievementAlertFrame2 = CreateFrame("Button", "AchievementAlertFrame2", UIParent)
local later = AchievementAlertFrame2
later:SetSize(300, 88)
later:SetPoint("BOTTOM", achievement, "TOP", 0, -10)
later:Show()
achievement:Hide()
AlertFrame_FixAnchors()
AssertAboveRolls(later)
AssertAboveRolls(dungeon)
assert(SamePoint(dungeon, {"BOTTOM", later, "TOP", 0, 10}))
assert(SamePoint(later, {"BOTTOM", achievement, "TOP", 0, -10}))
local alertWrites = achievement.setPointCalls
addon.HUD:PositionMainhandTransientFrames(metrics)
assert(achievement.setPointCalls == alertWrites, "maintenance rewrote an owned alert anchor")

assert(addon.HUD:SetGroupLootStackDirection("UP"))
assert(SamePoint(achievement, {"BOTTOM", third, "TOP", 0, 10}), "UP must restore native alert placement")
AssertAboveRolls(later)
assert(addon.HUD:SetGroupLootStackDirection("DOWN"))
addon.db.seamRedirect = false
addon.HUD:PositionMainhandTransientFrames(metrics)
assert(SamePoint(achievement, {"BOTTOM", third, "TOP", 0, 10}), "disable must restore the native alert anchor")
AssertStock(1); AssertStock(3)
addon.db.seamRedirect = true
addon.HUD:PositionMainhandTransientFrames(metrics)
AssertAboveRolls(later)

local customAlert = {"BOTTOM", external, "TOP", 0, 23}
achievement:ClearAllPoints()
achievement:SetPoint(unpack(customAlert))
addon.HUD:PositionMainhandTransientFrames(metrics)
assert(SamePoint(achievement, customAlert), "custom alert anchor was taken over")
later:Hide()
dungeon.IsProtected = function() return true end
AlertFrame_FixAnchors()
assert(SamePoint(dungeon, {"BOTTOM", third, "TOP", 0, 10}), "protected alert was moved")
dungeon.IsProtected = function() return false end
AlertFrame_FixAnchors()
first:Hide()
assert(SamePoint(dungeon, {"BOTTOM", third, "TOP", 0, 10}), "one remaining roll must use the native anchor")
third:Hide()
assert(SamePoint(dungeon, {"BOTTOM", UIParent, "BOTTOM", 0, 128}), "no remaining rolls must use the native fallback")
]=]

local modern = [=[
addon.isLegacyWrath=false
-- This fixture runs separately for Retail, Forever and a modern Classic family.
addon.isRetail = CLIENT=="retail"
addon.isForever = CLIENT=="forever"
addon.isClassicEra = CLIENT=="classic"
addon.HUD:HookFrames()
addon.HUD:PositionMainhandTransientFrames(metrics)
assert(GroupLootContainer and addon.HUD:GetGroupLootDiagnostics().loaded)
assert(loadfile("Core/WorkspaceRegions.lua"))("Offhand", addon)
metrics.screenWidth,metrics.screenHeight=3840,2160
UIParent.GetWidth=function() return 3840 end
UIParent.GetHeight=function() return 2160 end
UIParent.GetTop,UIParent.GetRight=UIParent.GetHeight,UIParent.GetWidth
local function Configure(gameBottom,gameTop,workspaceLeft,workspaceRight,workspaceBottom,workspaceTop)
    metrics.gameLeft,metrics.gameRight=1920,3840
    metrics.gameBottom,metrics.gameTop=gameBottom,gameTop
    metrics.gameWidth,metrics.gameHeight=1920,gameTop-gameBottom
    metrics.workspaceLeft,metrics.workspaceRight=workspaceLeft,workspaceRight
    metrics.workspaceBottom,metrics.workspaceTop=workspaceBottom,workspaceTop
    metrics.workspaceWidth,metrics.workspaceHeight=workspaceRight-workspaceLeft,workspaceTop-workspaceBottom
    metrics.workspaceRegions=nil
end
local function Popup(name,x,top,w,h)
    local frame=makeMockFrame(name,w or 200,h or 80)
    frame:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",x,top)
    table.insert(UIParent.children,frame)
    return frame
end
local function Tick() addon.HUD.popupTicker.callback() end
local function Moved(frame)
    local p,rel,rp,x,y=frame:GetPoint(1)
    assert(p=="CENTER" and rel==UIParent and rp=="CENTER",frame:GetName().." was not rescued")
    assert(math.abs(x-((metrics.gameLeft+metrics.gameRight)/2-UIParent:GetWidth()/2))<.001)
    assert(math.abs(y-((metrics.gameBottom+metrics.gameTop)/2-UIParent:GetHeight()/2))<.001)
end
local function Unchanged(frame,writes)
    assert(frame.setPointCalls==writes,frame:GetName().." should retain its anchor")
end

-- Reported padded canvas: main display occupies top-right, lower void begins
-- below its bottom edge. Includes a partially clipped popup and a fully lost one.
Configure(1080,2160,0,1920,1080,2160)
local lower=Popup("LowerVoid",2700,500)
local clipped=Popup("LowerClipped",2700,1100)
local withinTolerance=Popup("LowerTolerance",2700,1159)
local valid=Popup("AlreadyInGame",2700,1600)
local workspace=Popup("LeftWorkspace",700,1700)
local unready=Popup("LayoutUnready",2700,500)
unready.GetTop=function() return nil end
local secret=Popup("SecretGeometry",2700,500)
local secretValue={}
secret.GetTop=function() return secretValue end
issecretvalue=function(v) return v==secretValue end
local protected=Popup("ProtectedVoid",2700,500)
protected.IsProtected=function() return true end
local forbidden=Popup("ForbiddenVoid",2700,500)
forbidden.IsForbidden=function() return true end
local restricted=Popup("RestrictedVoid",2700,500)
restricted.IsAnchoringRestricted=function() return true end
local custom=Popup("UserPlacedVoid",2700,500);custom.userPlaced=true
local stretch=Popup("StretchedVoid",2700,500)
stretch:SetPoint("BOTTOMRIGHT",UIParent,"BOTTOMLEFT",2950,300)
local unanchored=Popup("Unanchored",2700,500);unanchored:ClearAllPoints()
local guarded={withinTolerance,valid,workspace,unready,secret,protected,forbidden,restricted,custom,stretch,unanchored}
local writes={}
for _,frame in ipairs(guarded) do writes[frame]=frame.setPointCalls end
Tick()
Moved(lower); Moved(clipped)
assert(addon.HUD:GetGroupLootDiagnostics().presenter=="container")
for _,frame in ipairs(guarded) do Unchanged(frame,writes[frame]) end
issecretvalue=nil
local stable=lower.setPointCalls
Tick(); Unchanged(lower,stable)
local oversize=Popup("OversizedVoid",2700,500,200,1500)
Tick(); Moved(oversize)
stable=oversize.setPointCalls;Tick();Unchanged(oversize,stable)
local scaled=Popup("ScaledVoid",5400,1000)
scaled.scale=.5
Tick()
local p,rel,rp,x,y=scaled:GetPoint(1)
assert(p=="CENTER" and rel==UIParent and rp=="CENTER" and x==1920 and y==1080,"scaled rescue must convert UIParent offsets")
local inCombat=Popup("CombatVoid",2700,500)
combatLocked=true;Tick();Unchanged(inCombat,1);LeaveCombat();Tick();Moved(inCombat)

-- A real below-Mainhand workspace with the same X range must never be treated
-- as a void. The symmetric upper case is a regression control.
Configure(1080,2160,1920,3840,0,1080)
local below=Popup("LowerWorkspace",2700,500)
Tick();Unchanged(below,1)
Configure(0,1080,0,1920,0,1080)
local upper=Popup("UpperVoid",2700,1600)
Tick();Moved(upper)
Configure(0,1080,1920,3840,1080,2160)
local above=Popup("UpperWorkspace",2700,1600)
Tick();Unchanged(above,1)
-- A workspace bounding envelope includes a gap between disjoint regions.
Configure(1080,2160,0,3840,0,1080)
metrics.workspaceRegions={{x=0,y=0,width=1920,height=1080},{x=3100,y=0,width=740,height=1080}}
local gap=Popup("WorkspaceGap",2300,500)
local real=Popup("PhysicalLowerRegion",3200,500)
Tick();Moved(gap);Unchanged(real,1)
local suspended=Popup("SuspendedVoid",2300,500)
addon.db.seamRedirect=false;Tick();Unchanged(suspended,1)
addon.db.seamRedirect=true
metrics.isSpanned=false;Tick();Unchanged(suspended,1)
metrics.isSpanned=true
if addon.isForever then
    nativeGamepad=true;Tick();Unchanged(suspended,1);nativeGamepad=false
end
Tick();Moved(suspended)
-- Dedicated modern loot roots must retain their own anchors even if a
-- third-party moves them into the lower void.
local row=GroupLootFrame1
row:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",2300,500)
row:Show()
table.insert(UIParent.children,row)
local rowWrites=row.setPointCalls
Tick();Unchanged(row,rowWrites)
]=]

local mode=arg and arg[1]
if not mode or mode=="legacy" then Run("legacy Wrath loot lifecycle and ownership", legacy) end
if not mode or mode=="modern" then
    for _,client in ipairs({"retail","forever","classic"}) do
        Run(client.." vertical void and ownership", "CLIENT="..string.format("%q",client).."\n"..modern)
    end
end
