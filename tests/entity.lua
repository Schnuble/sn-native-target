-- From the resource root, run lua tests/entity.lua with Lua 5.4.
local envelope = 0xE80FA4F45C021B76
NativeTarget = {
    Config = {
        Models = {[envelope]='custom_door'},
        Doors = {[envelope]=true, [9]=true, [10]=true, [11]=false},
        CashModels = {[10]='till'},
    },
    Models = {
        [envelope]='prop_am_com_cash_envelope_pocket_01a',
        [7]='prop_shop_door_01', [8]='prop_shop_door_frame', [9]='custom',
        [10]='custom_door', [11]='prop_gate', [12]='prop_till_door',
    },
    position = function() return 'pos' end,
    isWindow = function(id) return id == 13 end,
    readTint = function() end,
    parent = function() end,
}
local replica, net, scans = 2, 27, 0
function DoesEntityExist(e) return e > 0 end
function GetEntityModel(e) return e == 6 and envelope or e end
function GetEntityModelNameHash() return -1 end
function GetEntityCoords() return {} end
function IsEntityAPed(e) return e <= 4 end
function IsEntityAVehicle(e) return e == 5 end
function IsEntityAnObject(e) return e > 5 and e < 14 end
function IsPedAPlayer(e) return e == 4 end
function GetPlayerFromServerId(id) return id == 27 and 1027 or -1 end
function GetActivePlayers() scans = scans + 1 return {0, 1027} end
function GetPlayerPed(index) return index == 0 and 1 or replica end
function GetPlayerServerId(index) return index == 0 and 51 or 27 end
function GetPlayerName(index) return index == 0 and 'Local' or 'Remote' end
function NetworkGetNetworkIdFromEntity(e) return e == 2 and net or 0 end

dofile('client/entity.lua')
local describe = NativeTarget.describe
local player = describe(2, 0)
assert(player.kind == 'player' and player.player == 'Remote · #27' and player.networkId == 27)
assert(scans == 0)
assert(describe(1, 0).player == 'Local · #51')
assert(describe(2, 0).kind == 'player')
replica = 3
assert(describe(2, 100).kind == 'npc') -- stale network ID and cached handle
NetworkGetNetworkIdFromEntity = nil
assert(describe(3, 300).kind == 'player' and scans == 2)
assert(describe(4, 300).kind == 'player')
assert(describe(5, 300).kind == 'vehicle')
local cash = describe(6, 300)
assert(cash.kind == 'prop' and cash.key == '0xE80FA4F45C021B76' and cash.hash == '0xFFFFFFFF')
assert(describe(7, 300).kind == 'probableDoor' and describe(9, 300).kind == 'door')
for _, handle in ipairs({8, 10, 11, 12}) do
    assert(describe(handle, 300).kind == 'prop')
end
assert(describe(13, 300).kind == 'window')
assert(describe(14, 300).kind == 'entity')
assert(describe(0, 300).kind == 'gone')
print('entity checks passed')
