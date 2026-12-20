-- All approved selection paths must give chat providers a chance to queue
-- their suspension before the synchronous layout event, then finish it.
local addon = {isForever=true,Mainhand={},MainhandGeometry={},MainhandCompatibility={},Bridges={}}
local calls = {}
local function log(value) calls[#calls+1] = value end
function addon.Bridges:GetRoleOwners(role)
    assert(role=="hud.chat")
    return {}, {{beforeLayoutRestore=function() error("unavailable") end},
        {beforeLayoutRestore=function()
            log("prepare")
            return function() log("finish") end
        end}}
end
C_EditMode={SetActiveLayout=function(id)
    log("select"..id)
    if id==7 then error("native error") end
    return id~=9
end}
assert(loadfile("Core/MainhandEditMode.lua"))("Offhand",addon)
for _,id in ipairs({8,7,9}) do
    calls={}
    local ok,result=addon.Mainhand:ActivateNativeLayout(id)
    assert(ok==(id~=7))
    if ok then assert(result==(id==8)) end
    assert(table.concat(calls," ")=="prepare select"..id.." finish")
end
addon.isForever=false
calls={}
assert(addon.Mainhand:ActivateNativeLayout(8))
assert(table.concat(calls," ")=="select8")
print("PASS: synchronous chat handoff, native failures, isolation and non-Forever selection")
