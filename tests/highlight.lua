-- Run from the repository root with Lua 5.4.
NativeTarget = {Config = {Highlight=true}}
local objects, calls = {[1]=101, [2]=202, [3]=303}, {}
function PlayerPedId() return 1 end
function DoesEntityExist(e) return objects[e] ~= nil end
function GetEntityModel(e) return objects[e] end
function N_0xd770cef9b796c4af(e, on, r, g, b)
    assert(objects[e] and e ~= 1)
    if on then assert(r > g and r > b)
    else assert(r == 0 and g == 0 and b == 0) end
    calls[#calls+1] = on and e or -e
end
dofile('client/highlight.lua')
local selectTarget = NativeTarget.highlight
selectTarget(2)
selectTarget(2)
selectTarget(3)
selectTarget()
selectTarget(1)
selectTarget(0)
assert(table.concat(calls, ',') == '2,-2,3,-3')
selectTarget(2)
objects[2] = 404
selectTarget(2)
objects[2] = nil
selectTarget()
assert(table.concat(calls, ',') == '2,-2,3,-3,2,2')
selectTarget(3)
NativeTarget.Config.Highlight = false
selectTarget(3)
assert(calls[#calls] == -3)
NativeTarget.Config.Highlight = true
N_0xd770cef9b796c4af = function() error('unavailable') end
selectTarget(3)
N_0xd770cef9b796c4af = nil
selectTarget(3)
print('highlight checks passed')
