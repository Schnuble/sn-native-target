-- Run lua tests/doors.lua from the resource root using Lua 5.4.
NativeTarget = {
    Config = {Models={}, Doors={}, DoorMotionMs=300, DoorCheckMs=50},
    Models = {
        [1]='prop_shop_door_01', [2]='prop_cash_envelope_01',
        [3]='prop_cash_register_01', [4]='prop_gate_frame',
    },
    Locale = function(key) return key end,
    isWindow = function() return false end,
    position = function() end,
    readTint = function() end,
    parent = function() end,
    windowInfo = function() end,
}
local T = NativeTarget
local model, doorId = 1, 0xFE121120AF12ABCD
local typed, locked, originalLock, ratio = true, true, true, 0
local probes, reads, writes = 0, 0, 0
function DoesEntityExist(e) return e == 42 end
function GetEntityModel() return model end
function IsEntityAnObject() return true end
function IsEntityAPed() return false end
function IsEntityAVehicle() return false end
function GetEntityCoords() return {} end
function GetGameTimer() return 0 end
function SendNUIMessage() end
function Wait() end
function N_0xb462b7d1ccf5fd3e()
    probes = probes + 1
    return typed
end
function VimpBuildingDoor(_, action, expected, target)
    reads = reads + 1
    if expected and expected ~= doorId then return end
    if action ~= 'read' then
        writes = writes + 1
        assert(expected == doorId)
    end
    if action == 'move' then
        assert(not locked)
        ratio = target
    elseif action == 'lock' then locked, ratio = true, 0
    elseif action == 'unlock' then locked = false
    elseif action == 'clear' then locked = originalLock end
    return doorId, locked, ratio
end
dofile('client/entity.lua')
dofile('client/doors.lua')

local state = {locks={}, motions={}, placed={}}
local function panel()
    local info = T.describe(42, 0)
    T.describeBuilding(state, info)
    return info
end
local function press(action)
    return T.buildingAction(state, {action=action, sample={entity=42}, model=model})
end

for i = 2, 4 do
    model = i
    assert(panel().kind == 'prop' and press('swing') == 'noMechanism')
    assert(not T.isNativeDoor(42))
end
assert(probes == 0 and reads == 0)
model, typed = 1, false
assert(panel().kind == 'probableDoor' and press('swing') == 'unregisteredDoor')
typed = true
state.placed[42] = model
assert(panel().kind == 'probableDoor' and press('swing') == 'unregisteredDoor')
assert(reads == 0)
state.placed[42] = nil

local door = panel()
assert(door.doorId == '0xFE121120AF12ABCD' and door.buildingAction == 'unlock')
assert(not door.swingAction and press('swing') == 'doorLocked' and writes == 0)
assert(press('building') == 'doorUnlocked' and panel().swingAction == 'openDoor')
assert(press('swing') == 'doorOpen' and panel().swingAction == 'closeDoor')
assert(press('swing') == 'doorClosed' and ratio == 0)
assert(press('swing') == 'doorOpen' and press('building') == 'doorReleased')
assert(locked and ratio == 0 and not next(state.locks) and not next(state.motions))

locked, originalLock, ratio = false, false, 0.4
assert(press('building') == 'doorRelocked' and locked and ratio == 0)
T.restoreDoors(state)
assert(not locked and ratio == 0.4)

-- The handle now references another door with the same model.
assert(press('swing') == 'doorClosed')
doorId = doorId + 1
local previous = writes
T.restoreDoors(state)
assert(writes == previous)

-- Streaming out during movement must not pass a new prop into the bridge.
local lastRead
function Wait() model, lastRead = 2, reads end
assert(press('swing') == 'gone')
T.restoreDoors(state)
assert(reads == lastRead)
print('door checks passed')
