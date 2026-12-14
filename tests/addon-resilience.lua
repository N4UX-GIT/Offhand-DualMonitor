-- Exercise the actual registry and shared anchor fitter, including a
-- simulated third-party hot reload without changing its advertised version.
local client = dofile("tests/support/bridge-client.lua")
client.Reset()
local addon = client.LoadOffhand()
local registry, api, resilience = addon.Bridges, addon.API, addon.AddonResilience
local now, lines = 100, {}
GetTime = function() return now end
C_AddOns.GetAddOnMetadata = function(_, key) assert(key=="Version"); return "v99" end
function addon:Print(fmt, ...) lines[#lines+1]=string.format(fmt,...) end
local function report(query)
    lines={}
    resilience:Report(query)
    return table.concat(lines,"\n")
end
local failed, neighbor, explicit, cleanup, follow, bags = 0,0,0,0,0,0
local broken = true
local bridge = {contract=1, addons={"VendorFolder"},
    Refresh=function(_, source)
        if source ~= "tick" then explicit=explicit+1; return end
        failed=failed+1
        if broken then error("private payload") end
    end,
    PrepareTransition=function() cleanup=cleanup+1 end,
    mapProvider={owner="Map",
        UpdateFollow=function() follow=follow+1; error("camera") end,
        Recover=function() return true,nil,"ok" end},
    bagProvider={Discover=function() bags=bags+1; error("bag") end}}
assert(api.RegisterBridge("Vendor",bridge))
assert(api.RegisterBridge("Neighbor",{contract=1, Refresh=function() neighbor=neighbor+1 end}))
assert(api.RegisterAddonData("DataOnly",{ownership={{name="A",role="test",
    detect={active=function() error("private detector") end}}}}))
assert(not registry:HasRole("test"))
assert(resilience:Registration("DataOnly")=="data")
assert(report("dataonly"):find("detector failed",1,true))
for i=1,30 do
    registry:Refresh("tick")
    registry:CallMap("Map","UpdateFollow")
end
assert(neighbor==30 and failed==3 and follow==3)
registry:Refresh("layout")
registry:PrepareTransition()
assert(explicit==1 and cleanup==1)
local ok, blank, status = registry:CallMap("Map","Recover")
assert(ok and blank==nil and status=="ok")
for i=1,4 do assert(not registry:CallBagProvider(registry:GetBagProviders()[1],"Discover")) end
assert(bags==4)
local detail=report("vendorfolder")
assert(detail:find("Refresh.tick failed retry in 5s",1,true) and detail:find("map.UpdateFollow",1,true))
assert(detail:find("bag.Discover",1,true) and not detail:find("private") and not detail:find("detector"))
now=105
registry:Refresh("tick")
assert(failed==4 and report("Vendor"):find("retry in 10s",1,true))
broken=false
now=114
registry:Refresh("tick")
assert(failed==4)
now=115
registry:Refresh("tick")
assert(failed==5 and not report("Vendor"):find("Refresh.tick",1,true))
assert(report("Vendor"):find("map.UpdateFollow",1,true), "one recovery masked an independent fault")
local provider={Read=function() end, Apply=true}
assert(not api.HasBridgeMethods("Vendor","size",provider,"Read","Apply"))
assert(report("Vendor"):find("size missing=Apply",1,true))
provider.Apply=function() end
assert(api.HasBridgeMethods("Vendor","size",provider,"Read","Apply"))
assert(not report("Vendor"):find("size missing",1,true))
assert(not api.HasBridgeMethods("Vendor","size",nil,"Read"))
assert(report("Vendor"):find("size missing=Read",1,true))

local shared=api.GetBridgeNamespace("Shared")
local f=client.Frame("VendorAlert",UIParent)
f:SetPoint("CENTER",0,20)
local fitter=shared.NewAnchorFitter({VendorAlert={"CENTER","CENTER",0,20}})
assert(shared.Register("Alert",{},fitter))
local set, attempts=f.SetPoint,0
function f:SetPoint(p, parent, rp, x, y)
    if x~=0 then
        attempts=attempts+1
        if attempts==1 then error("rejected") end
        return -- a successful call does not imply an applied anchor
    end
    set(self,p,parent,rp,x,y)
end
for i=1,20 do assert(not fitter:Fit("VendorAlert")) end
assert(attempts==3 and client.Point(f)=="CENTER>CENTER 0.0,20.0" and not fitter:Holds("VendorAlert"))
assert(report("Alert"):find("anchor.VendorAlert failed",1,true))
local replacement=client.Frame("VendorAlert",UIParent)
replacement:SetPoint("CENTER",0,20)
assert(fitter:Fit("VendorAlert") and fitter:Holds("VendorAlert"))
assert(not report("Alert"):find("failed",1,true))
local other=client.Frame("Other",UIParent)
other:SetPoint("CENTER",0,10)
function other:SetPoint() set(self,"TOP",UIParent,"TOP",45,-75) end
assert(not resilience:Anchor(other,{"CENTER",UIParent,"CENTER",50,50},{"CENTER",UIParent,"CENTER",0,10}))
assert(client.Point(other)=="TOP>TOP 45.0,-75.0","rollback overwrote a competing mover")
local panel=client.Frame("Double",UIParent)
panel:SetAllPoints(UIParent)
local original=client.Point(panel)
function panel:SetPoint(point, ...)
    if point=="TOPRIGHT" then error("rejected second point") end
    set(self,point,...)
end
local rect=shared.NewRectFitter({Overlay="Double"},"Alert")
assert(rect:Fit("Overlay")=="error" and client.Point(panel)==original and rect.fits==0)
panel.SetPoint=nil
assert(rect:Fit("Overlay")=="game" and rect.fits==1)
local first, second = {owner="One"}, {owner="Two"}
for i=1,3 do resilience:Observe(first,f,"anchor-rejected",true) end
assert(not resilience:Ready(first,f) and resilience:Ready(second,f) and resilience:Ready(first,replacement))
assert(not resilience:Problem(first,replacement))
print("PASS: per-operation retries, aliases, detector faults, capabilities, verified anchor writes and replacement roots")
