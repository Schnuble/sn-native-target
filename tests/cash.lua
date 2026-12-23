-- From the resource root, run lua tests/cash.lua with Lua 5.4.
NativeTarget = {}
local model, raw, physics, looted, reads = 0x6A54FCE6354A2F0D, 137, false, false, 0
function DoesEntityExist(e) return e == 7 or e == 8 end
function IsEntityAnObject(e) return e == 7 end
function GetEntityModel(e) assert(e == 7) return model end
function DoesEntityHavePhysics(e) assert(e == 7) return physics end
function IsEntityFullyLooted(e) assert(e == 7) return looted end
function N_0xfaee8de190fd4a1a(e) assert(e == 7) reads = reads + 1 return raw end

dofile('client/cash.lua')
local info = {entity=7, kind='prop', model='prop_am_till_01a', key='0x6A54FCE6354A2F0D'}
local function inspect()
    NativeTarget.describeCash({}, info)
    return info.cash
end
local data = inspect()
assert(data.kind == 'till' and data.amount == 137 and data.status == 'set' and data.looted == false)
info.kind = 'door'
assert(inspect() == nil)
info.kind, info.entity = 'prop', 8
assert(inspect() == nil)
info.entity = 9
assert(inspect() == nil)
info.entity, info.key = 7, '0x0000000000000001'
assert(inspect() == nil and reads == 1)

info.key, info.model, raw = nil, 'prop_am_com_cash_envelope_pocket_01b', -1
data = inspect()
assert(data.kind == 'envelope' and data.status == 'unset' and data.amount == nil)
info.model, raw = 'prop_am_com_cash_roll_pocket_01b', 0
data = inspect()
assert(data.kind == 'cash' and data.status == 'unknown_zero' and data.amount == nil)
physics, looted = true, true
data = inspect()
assert(data.status == 'zero' and data.amount == 0 and data.looted == true)
info.model, raw = 'prop_am_roadcone_01a', 250
data = inspect()
assert(data.kind == 'other' and data.amount == 250)

for _, value in ipairs({1.5, false, '37', -2, 2147483648}) do
    raw = value
    data = inspect()
    assert(data.status == 'unavailable' and data.amount == nil)
end
N_0xfaee8de190fd4a1a = nil
assert(inspect().status == 'unavailable')
function N_0xfaee8de190fd4a1a() error('missing native') end
assert(inspect().status == 'unavailable')
function N_0xfaee8de190fd4a1a() model = 2 return 37 end
assert(inspect() == nil)
print('Cash inspection passed')
