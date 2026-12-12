local addon = {db = {enabled = true}, isForever = true}
assert(loadfile(arg[1]))("Offhand", addon)
assert(loadfile(arg[2]))()
local w, h, gx, gy, wx = 4720, 1977, 1080, 322, 3640
local ww, wh, wy = 1080, 1920, 0
if arg[3] == "original" then
    w, h, gx, gy, wx = 5440, 4225, 1440, 1671, 0
    ww, wh, wy = 1440, 2560, 1665
elseif arg[3] == "secondary" then
    w, h, gx, gy, wx = 5440, 2093, 1440, 392, 0
    ww, wh, wy = 1440, 1701, 392
end
for _, scale in ipairs({1, 0.75, 0.5}) do
    UIParent = {GetWidth = function() return w*scale end, GetHeight = function() return h*scale end}
    GetPhysicalScreenSize = function() return w,h end
    local m = addon.Viewport:GetMetrics()
    assert(m.controllerAimActive == true, 'Companion must identify the padded controller span')
    assert(m.paddedDualDisplay and m.companionTopology and m.topologyStatus == "READY", tostring(m.topologyStatus))
    assert(m.gamePixelLeft == gx and m.gamePixelBottom == gy and m.gamePixelWidth == 2560 and m.gamePixelHeight == 1440)
    assert(m.workspaceLeft == wx*scale and m.workspaceBottom == wy*scale and m.workspaceWidth == ww*scale and m.workspaceHeight == wh*scale)
end
print("PASS: reporter's padded topology loaded at three UI scales: " .. arg[1])
