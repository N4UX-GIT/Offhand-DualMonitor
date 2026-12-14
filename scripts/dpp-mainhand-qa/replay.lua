-- Offline only. patch.py stages the reviewed DPP sources in a temporary directory.
local idle = function() end
local profile, combat, entered, callback, refit = {layout={}, layouts={}}, false
local ns = {
    CORE="core", DB={db={profile=profile}}, StyleRegistry={kit={}},
    Combat={WhenCalm=idle, InLockdown=idle},
    Compat={EditMode={OnLayouts=idle, IsReady=idle}, Minimap={OnDrawn=idle}, Systems={OnPlaced=idle}},
    Events={On=idle, Send=idle, RegisterEvent=function(_, owner, _, fn)
        if owner == "layout.mainhand" then entered = fn end
    end},
    Diag={Record=idle}, Secret={CanAccess=function() return true end},
    Scheduler={Debounce=function(_, _, key, _, fn)
        if key == "mainhand.refit" then refit = fn end
    end},
    Pure={Schema={DEFAULT_LAYOUT="centered"}},
}
local px = 1.21875
local W, H = 4000, 2560
UIParent = {
    GetSize=function() return W / px, H / px end,
    GetEffectiveScale=function() return 768 * px / H end,
}
function GetPhysicalScreenSize() return W, H end
function InCombatLockdown() return combat end
local writes = 0
function CreateFrame()
    local function write() assert(not combat) writes = writes + 1 end
    return {SetAllPoints=write, SetPoint=write, ClearAllPoints=write, SetSize=write, SetWidth=write}
end
local function loadFile(path) assert(loadfile(path .. ".lua"))("DefaultUIPlusPlus", ns) end
loadFile("Pure/LayoutMath")
loadFile("Pure/MoverMath")
for _, name in ipairs({"Base", "Classic", "Centered", "Bottom", "Focused", "Side", "Compact",
                       "RoleTank", "RoleHealer", "RoleDamage"}) do loadFile("Layout/Presets/" .. name) end
loadFile("Layout/Zones")
loadFile("Layout/Layout")
local api = {}
local file = assert(io.open("Core/Bridge.lua", "r"))
local screen = assert(file:read("*a"):match("function api:Screen%(%)%s.-\nend"))
file:close()
assert(loadstring("local api, ns = ...\n" .. screen))(api, ns)
local L, mathUI = ns.Layout, ns.Pure.LayoutMath
local Z = L.Zones
L.Scale = {GameScale=UIParent.GetEffectiveScale, PixelsPerUnit=function() return px end}
local function near(a,b) assert(math.abs(a-b)<.001, tostring(a) .. " differs from " .. tostring(b)) end
local rect
local function span(x, y)
    rect = {isSpanned=true, left=x/px, bottom=y/px, right=(x+2560)/px, top=(y+1440)/px,
        width=2560/px, height=1440/px, screenWidth=W/px, screenHeight=H/px}
end
local active = true
local provider = {BRIDGE_CONTRACT=1, IsEnabled=function() return active end, IsForeverClient=function() return true end,
    RegisterGeometryCallback=function(_, f) callback=f return true end,
    GetHUDTransferSource=function(only) assert(only) return rect and {rect=rect} end}
local function coords(p, zones)
    local r = mathUI.Resolve(zones[p.zone], p.point, p.relPoint, p.x, p.y, p.width, p.height)
    return r.left * px, r.bottom * px
end
local function run(layout, x, y)
    L:SetArrangement("fixture", "layout", layout)
    L:SetArrangement("fixture", "units", layout == "classic" and "topleft" or "around")
    L:SetArrangement("fixture", "menu", layout == "classic" and "in" or "out")
    L:SetArrangement("fixture", "smallBars", "stance")
    L:SetArrangement("fixture", "gridShown", "on")
    L:SetArrangement("fixture", "meter", "classic")
    -- First solve the same template on an independent standalone display.
    rect = nil
    W, H = 2560, 1440
    local expected = Z:Compute()
    W, H = 4000, 2560
    span(x, y)
    local s = Z:Compute()
    assert(s.mainhand and s.preset == expected.preset)
    near(s.view.pixelsPerUnit, px)
    near(s.view.width, expected.view.width)
    near(s.view.height, expected.view.height)
    assert(api:Screen().width == 2560 and api:Screen().height == 1440)
    local count, center, player = 0
    for k,p in pairs(expected.placements) do
        if p.owner == "dui" and expected.zones[p.zone] and not p.hang then
            local wantX, wantY = coords(p, expected.zones)
            local q = assert(L:Placement(k), k)
            local left, bottom = coords(q, s.zones)
            near(left, x+wantX)
            near(bottom, y+wantY)
            near(q.width, p.width)
            near(q.height, p.height)
            if k == "bar.main" then center = left + q.width*px/2 end
            if k == "unit.player" then player = left end
            count = count+1
        end
    end
    assert(count >= 10 and center and player and player >= x, layout)
    near(center, x+1280)
    print(layout, count, "bar center", center, "player left", math.floor(player+.5))
end
assert(not Z:Mainhand() and api:Screen().width == 4000)
Offhand = {API=provider}
entered()
assert(callback and refit)
for _, name in ipairs({"classic","centered","bottom","side","focused","compact"}) do run(name,1440,6) end
-- StatusBars asks for status.xp even when Compact has only status.loose.
local size = L:For("fixture")
local function compactWidth()
    local width = size:Size("status.xp")
    local loose = Z:Get().placements["status.loose"]
    print("Compact XP kit width",width)
    near(width,loose.width)
    near(width,512)
    active = false
    Z:Compute()
    assert(size:Size("status.xp")==nil)
    active = true
    Z:Compute()
    assert(loose.frame.left > Z:Get().placements["bar.stance"].frame.right)
end
compactWidth()
-- Centered with two Screen anchors from the reported layout, but no stance
-- override. The upper row sits higher than the template's nominal row.
local function savedRow()
    L:SetArrangement("fixture","layout","centered")
    L:SetArrangement("fixture","units","around")
    L:SetArrangement("fixture","menu","out")
    L:SetArrangement("fixture","bar.bottomright","out")
    L:SetArrangement("fixture","smallBars","stance")
    local normal = Z:Compute()
    near(size:Size("status.xp"), normal.placements["status.xp"].width)
    local places = profile.layouts.centered
    local function saved(x,y)
        return {zone="Screen",point="BOTTOMLEFT",relPoint="BOTTOMLEFT",x=x,y=y}
    end
    local upper, main = saved(1982.795,101.923), saved(1975.795,27.7)
    places["bar.bottomleft"], places["bar.main"] = upper, main
    local bar = normal.placements["bar.bottomleft"]
    local f = CreateFrame()
    f.GetEffectiveScale, f.IsProtected, f.HookScript = UIParent.GetEffectiveScale, idle, idle
    function f:GetSize() return bar.width,bar.height end
    function f:GetRect() return upper.x,upper.y,bar.width,bar.height end
    L:Register("fixture","bar.bottomleft",f,{label="Bar 2"})
    local function check()
        local s = Z:Compute()
        assert(L:Placement("bar.bottomleft")==upper and L:Placement("bar.main")==main)
        local stance = s.placements["bar.stance"].frame
        local clearance = (stance.bottom+rect.bottom-upper.y-bar.height)*px
        print("Centered stance clearance (px)",clearance)
        assert(clearance>0, "stance covers the saved action row")
        local group = s.placements["group.raid"].frame
        assert(group.bottom > stance.top and group.top < s.view.height)
        return stance.bottom
    end
    local first = check()
    near(check(), first)
    local manual = saved(1300,300)
    places["bar.stance"] = manual
    Z:Compute()
    assert(L:Placement("bar.stance")==manual)
    places["bar.stance"] = nil
    upper.x = rect.left + 10
    near(Z:Compute().placements["bar.stance"].frame.bottom,normal.placements["bar.stance"].frame.bottom)
    upper.x,upper.y = 1982.795,500
    near(Z:Compute().placements["bar.stance"].frame.bottom,normal.placements["bar.stance"].frame.bottom)
    places["bar.bottomleft"],places["bar.main"] = nil,nil
    L:Unregister("bar.bottomleft")
    near(Z:Compute().placements["bar.stance"].frame.bottom,normal.placements["bar.stance"].frame.bottom)
    L:SetArrangement("fixture","bar.bottomright",nil)
end
savedRow()
-- Use the real screen compositions and picture geometry. Replace only the
-- texture/font drawing with sized frames, and provide nominal kit dimensions.
local function previewReplay()
    local savedCreate, events, drawn = CreateFrame, {}, {}
    ns.Events.On = function(_, owner, event, fn)
        if owner == "style.mainhand" then events[event] = fn end
    end
    ns.L = setmetatable({}, {__index=function(_, k) return k end})
    ns.StyleRegistry.DefineFonts, ns.Diag.AddCheck = idle, idle
    ns.Style = {Widgets={}, Kit=function(_, k) if k=="group.cell" then return {} end end}
    local widgets = ns.Style.Widgets
    function CreateFrame()
        local f = {SetClipsChildren=idle,ClearAllPoints=idle,GetFrameLevel=function() return 0 end,
            IsVisible=function() return true end}
        function f:SetSize(w,h) self.w,self.h = w,h end
        function f:GetSize() return self.w,self.h end
        function f:SetScale(v) self.scale=v end
        function f:SetPoint(_, _, _, x,y) self.x,self.y=x,y end
        function f:HookScript(k,fn) self[k]=fn end
        return f
    end
    local picFile = assert(io.open("Style/Pictures.lua"))
    local src = picFile:read("*a")
    picFile:close()
    local a = assert(src:find("local function drawLayer(",1,true))
    local b = assert(src:find("-- Zones (the head",a,true))
    local stub = [[local function drawLayer(_,_,_,layer)
        local f = CreateFrame()
        local size = layer.size or {232,80}
        f:SetSize(size[1],size[2])
        if layer.kit then ns.mockDrawn[layer.kit]=f end
        return f
    end
    ]]
    ns.mockDrawn = drawn
    assert(loadstring(src:sub(1,a-1)..stub..src:sub(b)))("DefaultUIPlusPlus",ns)
    loadFile("Style/Screens")
    ns.ScreenParts.CastLayers = function(_,x,y,width)
        return {{point="TOPLEFT",x=x,y=y,size={width,18}}}
    end
    local function picture(key, sketch)
        return widgets:Picture(nil,"pack.screen."..key,{width=2100,height=1181,screen=true,aspect=16/9,sketch=sketch})
    end
    local function check(pic, frames)
        local places, pieces = widgets:PicturePlaces(pic)
        for _,id in ipairs({"player","target"}) do
            local key = "unit."..id
            local live, normal = L:Placement(key), Z:Get().placements[key]
            local left, bottom = coords({zone=live.zone,point=live.point,relPoint=live.relPoint,
                x=live.x,y=live.y,width=normal.width,height=normal.height},Z:Get().zones)
            local x,y = (left/px-rect.left)*2100/rect.width,(bottom/px-rect.bottom)*1181/rect.height
            local f = assert(frames[key])
            near(f.x*f.scale,x)
            near(f.y*f.scale,y)
            near(f.w*f.scale,normal.width*2100/rect.width)
            near(places[id].x,x)
            near(1181-places[id].y-places[id].height,y)
            local found
            for _,box in ipairs(pieces) do
                if box.x==places[id].x and box.y==places[id].y then found=true end
            end
            assert(found)
        end
        return places
    end
    for _,key in ipairs({"classic","centered","bottom","side","focused","compact"}) do
        local pic = picture(key) -- created before the hover applies
        local frames = {["unit.player"]=drawn["unit.player"],["unit.target"]=drawn["unit.target"]}
        L:SetArrangement("fixture","layout",key)
        L:SetArrangement("fixture","units",key=="classic" and "topleft" or "around")
        L:SetArrangement("fixture","menu",key=="classic" and "in" or "out")
        Z:Compute()
        events.LAYOUT_CHANGED()
        local places = check(pic,frames)
        if key=="compact" then assert(places.cast.y+places.cast.height<places.player.y) end
        if key=="side" then near(places.grid.x+places.grid.width,places.player.x+places.player.width) end
        if key=="centered" then
            local sketch = picture(key,true)
            assert(not sketch.OnShow)
            local custom = {zone="Screen", point="BOTTOMLEFT",relPoint="BOTTOMLEFT",x=1943.426,y=423.6}
            profile.layouts.centered["unit.player"]=custom
            events.LAYOUT_STORED("unit.player")
            check(pic,frames)
            assert(L:Placement("unit.player")==custom)
            pic:OnHide()
            profile.layouts.centered["unit.player"]=nil
            events.LAYOUT_STORED("unit.player")
            near(frames["unit.player"].x*frames["unit.player"].scale,
                (custom.x-rect.left)*2100/rect.width)
            pic:OnShow()
            check(pic,frames)
        end
        active=false
        Z:Compute()
        events.LAYOUT_CHANGED()
        local original=ns.ScreenParts.Spec("pack.screen."..key,{aspect=16/9})
        near(widgets:PicturePlaces(pic).player.x,original.places.player.left)
        active=true
        Z:Compute()
        events.LAYOUT_CHANGED()
        check(pic,frames)
        if key=="compact" then
            px=1.5
            span(0,1120)
            Z:Compute()
            events.LAYOUT_CHANGED()
            check(pic,frames)
            px=1.21875
            span(1440,6)
            Z:Compute()
        end
        pic:OnHide()
    end
    CreateFrame=savedCreate
    print("Player and Target miniature replay passed")
end
previewReplay()
px = 1.5
run("centered",0,1120)
run("classic",1440,0)
local custom = {zone="Screen", point="BOTTOMLEFT", relPoint="BOTTOMLEFT", x=1300, y=54}
profile.layout["bar.main"] = custom
assert(L:Placement("bar.main") == custom)
-- Exercise DPP's real fallback/default path and snapped SetPoint calls.
local function mounted(key, default)
    local f = CreateFrame()
    f.GetEffectiveScale = UIParent.GetEffectiveScale
    f.GetSize = function() return 140, 104 end
    f.IsProtected, f.HookScript = idle, idle
    function f:SetPoint(point, zone, relative, x, y)
        assert(not combat and zone == Z:Frame("Screen"))
        self.x, self.y = x, y
    end
    L:Register("fixture", key, f, {label=key, default=default})
    return f
end
local map = mounted("minimap", {zone="Screen", point="TOPRIGHT", relPoint="TOPRIGHT", x=-18, y=-4})
local chat = mounted("chat.general", custom)
local imported = mounted("bar.main")
local function checkActual()
    near(map.x, -18)
    near(map.y*px, -1120 - 4*px)
    near(imported.x, custom.x)
    near(imported.y, custom.y)
    near(chat.x, custom.x)
    near(chat.y, custom.y)
end
checkActual()
L:Refresh()
checkActual()
assert(L:Anchor("tooltip.corner"))
local tooltip = mounted("tooltip", custom)
near(tooltip.x, custom.x)
near(tooltip.y, custom.y)
local shifted = Z:LocalBoxes({chat={left=0,bottom=0,width=500,height=220},
    player={left=1000,bottom=10,right=1180,top=80}})
assert(not shifted.chat)
near(shifted.player.left,40)
local before = writes
combat = true
assert(not Z:Refresh() and writes == before)
combat = false
assert(Z:Refresh() and writes > before)
active = false
refit=nil
callback()
assert(refit)()
near(map.y, -4)
assert(not Z:Get().mainhand and api:Screen().width == 4000)
assert(L:Placement("bar.main") == custom)
active = true
rect.width=math.huge
assert(not Z:Mainhand())
provider.GetHUDTransferSource=function() error("unavailable") end
assert(not Z:Mainhand())
print("DPP Mainhand QA replay passed")
