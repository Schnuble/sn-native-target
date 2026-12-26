-- Exercise the standalone server, hotkeys and client together in Lua 5.4.
local events, commands, threads, messages = {}, {}, {}, {}
local time, target, paused, selected = 500, 2, false, nil
local model = 0x6A54FCE6354A2F0D
local objects = {[1]=101, [2]=model}
local function noop() end
local function no() return false end
local function position() return {x=0, y=0, z=0} end
function RegisterCommand(name, fn) commands[name] = fn end
function RegisterNetEvent(name, fn) events[name] = fn end
AddEventHandler = RegisterNetEvent
RegisterKeyMapping, RegisterNUICallback, SetTimeout = noop, noop, noop
local function deliver(src, name, ...)
    local old = source
    source = src
    events[name](...)
    source = old
end
function TriggerServerEvent(name, ...) deliver(1, name, ...) end
function TriggerClientEvent(name, id, ...)
    assert(id == 1)
    deliver(65535, name, ...)
end
function SendNUIMessage(message) messages[message.type] = message end
function CreateThread(fn)
    local co = coroutine.create(fn)
    assert(coroutine.resume(co))
    if coroutine.status(co) ~= 'dead' then threads[#threads+1] = co end
end
Wait = coroutine.yield
local function tick()
    time = time + 300
    for _, co in ipairs(threads) do
        if coroutine.status(co) ~= 'dead' then assert(coroutine.resume(co)) end
    end
end
function GetCurrentResourceName() return 'sn-native-target' end
function GetGameTimer() return time end
function PlayerPedId() return 1 end
function IsPauseMenuActive() return paused end
IsNuiFocused, IsEntityAVehicle, IsPedAPlayer, IsEntityAMissionEntity = no, no, no, no
function DoesEntityExist(e) return objects[e] ~= nil end
function GetEntityModel(e) return objects[e] end
function IsEntityAPed(e) return e == 1 end
function IsEntityAnObject(e) return e > 1 end
GetEntityCoords, GetEntityRotation, GetFinalRenderedCamCoord, GetFinalRenderedCamRot = position, position, position, position
function GetEntityHeading() return 0 end
function GetPedBoneIndex() return -1 end
GetWorldPositionOfEntityBone = noop
function GetScreenCoordFromWorldCoord() return true, 0.3, 0.6 end
Citizen = {PointerValueInt=noop, PointerValueEntity=noop, PointerValueVector=noop, PointerValueFloat=noop}
function StartExpensiveSynchronousShapeTestLosProbe() return 99 end
function GetShapeTestResult()
    return 2, 1, {x=0, y=2, z=0}, {x=0, y=0, z=1}, target
end
function N_0xfaee8de190fd4a1a(e) return e == 2 and 125 or -1 end
function N_0xd770cef9b796c4af(e, on) selected = on and e or nil end
function CreateObjectNoOffset(key) objects[3] = key return 3 end
function DeleteObject(e) objects[e] = nil end
FreezeEntityPosition, SetEntityRotation = noop, noop

dofile('locales/locale.lua')
dofile('locales/en.lua')
dofile('config.lua')
local rights
function exports(name, fn)
    assert(name == 'GetGamePermissions')
    rights = fn()
end
dofile('config/permissions.lua')
dofile('server.lua')
NativeTarget.Models = {[model]='prop_am_till_01a'}
for _, module in ipairs({'variants','windows','entity','doors','cash','highlight','probe','objects','editor','main'}) do
    dofile('client/' .. module .. '.lua')
end

local function key(action) commands['sn_raycast_' .. action]() end
assert(rights.Raycast.enabled == false)
rights.Raycast.enabled = true
function IsPlayerAceAllowed(src, key)
    assert(src == 1 and key == rights.Raycast.permission)
    return false
end
commands.raycast(1, {'on'})
assert(not messages['target:show'])
rights.Raycast.enabled = false
deliver(1, 'sn-native-target:toggle', 'on')
assert(not messages['target:show'])
key('toggle')
local frame = messages['target:frame']
assert(frame.x == 3000 and frame.y == 6000 and selected == 2)
assert(frame.info.kind == 'prop' and frame.info.cash.amount == 125 and frame.info.entity == '2')
key('copy')
assert(messages['target:edit'].clipboard == 'prop_am_till_01a')
target = 0
tick()
assert(not selected and messages['target:frame'].info.kind == 'world')
key('place')
assert(objects[3] == model and messages['target:edit'].ok)
target = 3
tick()
assert(selected == 3 and messages['target:frame'].info.cash.status == 'unset')
paused = true
tick()
assert(not selected and messages['target:hide'])
paused = false
tick()
assert(selected == 3)
key('toggle')
assert(not selected and not objects[3] and objects[2] == model)
tick()
target = 2
commands.raycast(1, {'on'})
assert(selected == 2)
events.onClientResourceStop(GetCurrentResourceName())
assert(not selected)
print('session checks passed')
