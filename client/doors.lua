local T, cfg = NativeTarget, NativeTarget.Config
local Locale = T.Locale

-- The test client resolves the door ID from the entity on every write.
-- The standard Citizen.InvokeNative wrapper truncates IDs passed as "Any".
local function doorState(e, mode, expected, target)
    if type(VimpBuildingDoor) ~= 'function' then return end
    local ok, id, locked, ratio = pcall(VimpBuildingDoor, e, mode or 'read', expected, target)
    if ok and math.type(id) == 'integer' and id ~= 0 and type(locked) == 'boolean'
        and type(ratio) == 'number' and math.abs(ratio) <= 1.01 then
        return {id=id, locked=locked, ratio=ratio}
    end
end

function T.isNativeDoor(e)
    if not Citizen or not Citizen.InvokeNative or not IsEntityAnObject(e) then return false end
    local ok, result = pcall(Citizen.InvokeNative, 0xB462B7D1CCF5FD3E, e) -- _IS_PROP_A_DOOR
    return ok and result == true
end

local function same(e, model)
    return model and model ~= 0 and DoesEntityExist(e) and GetEntityModel(e) == model
end

local function restoreMotion(state, e)
    local initial = state.motions[e]
    if not initial then return end
    if same(e, initial.model) then doorState(e, 'move', initial.id, initial.ratio) end
    state.motions[e] = nil
end

local function release(state, e, entry)
    restoreMotion(state, e)
    if same(e, entry.model) and doorState(e, 'clear', entry.id) then
        state.locks[e] = nil
        return true
    end
end

function T.restoreDoors(state)
    for e in pairs(state.motions) do pcall(restoreMotion, state, e) end
    for e, entry in pairs(state.locks) do pcall(release, state, e, entry) end
end

local function moveDoor(state, e, before)
    if before.locked then return 'doorLocked' end
    local opening = math.abs(before.ratio) < 0.02
    local target = opening and 1.0 or 0.0
    if not doorState(e, 'move', before.id, target) then return 'motionRejected' end
    SendNUIMessage({type='target:checking', message=Locale('result.checkingMotion')})
    local initial = state.motions[e]
    if not initial or initial.id ~= before.id then state.motions[e] = before end
    -- Wait for the door physics to update. A garage door can take longer.
    Wait(math.max(100, cfg.DoorMotionMs))
    if state.closed then return 'cancelled' end
    if not same(e, before.model) then return 'gone' end
    local after = doorState(e)
    if not after or after.id ~= before.id then return 'gone' end
    after.model, after.entity = before.model, e
    state.lastDoor = after
    if math.abs(after.ratio - target) < 0.02 then
        return opening and 'doorOpen' or 'doorClosed', true
    end
    if math.abs(after.ratio - target) < math.abs(before.ratio - target) - 0.01 then
        return 'doorMoved', true
    end
    return 'motionRejected'
end

function T.doorAction(state, job)
    local e, model = job.sample.entity, job.model
    if not VimpBuildingDoor then return 'doorBuild' end
    local before = doorState(e)
    if not before then return 'unregisteredDoor' end
    before.model, before.entity = model, e
    state.lastDoor = before
    if job.action == 'swing' then return moveDoor(state, e, before) end
    local entry = state.locks[e]
    if entry and (entry.id ~= before.id or entry.model ~= model) then
        state.locks[e], entry = nil, nil
    end
    if entry then
        if not release(state, e, entry) then return 'gone' end
    elseif before.locked then
        if not doorState(e, 'unlock', before.id) then return 'unlockFailed' end
        state.locks[e] = before
    else
        return 'doorAlreadyUnlocked', true
    end
    Wait(math.max(50, cfg.DoorCheckMs))
    if state.closed then return 'cancelled' end
    if not same(e, model) then return 'gone' end
    local after = doorState(e)
    if not after or after.id ~= before.id then
        if not entry then release(state, e, before) end
        state.lastDoor = nil
        return 'gone'
    end
    after.model, after.entity = model, e
    state.lastDoor = after
    if entry then return 'doorReleased', true end
    if after.locked then
        release(state, e, before)
        return 'doorRejected'
    end
    return 'doorUnlocked', true
end

-- The dedicated test key must never hide an object, delete it or change collision.
function T.buildingAction(state, job)
    local e, model = job.sample.entity, job.model
    if not same(e, model) then return 'gone' end
    if not IsEntityAnObject(e) or IsEntityAPed(e) or IsEntityAVehicle(e)
        or (IsEntityAttached and IsEntityAttached(e)) then return 'protected' end
    local kind = T.describe(e, GetGameTimer()).kind
    if kind == 'door' or kind == 'probableDoor' or T.isNativeDoor(e) then
        return T.doorAction(state, job)
    end
    if job.action ~= 'swing' then
        if kind == 'window' then return T.windowAction(state, job) end
        return T.probeWindow(state, job)
    end
    return 'noMechanism'
end

-- Display the last result. Keep registration out of the raycast loop.
function T.describeBuilding(state, info)
    local e, door = info.entity, state.lastDoor
    if door and door.entity == e and same(e, door.model) then
        info.kind = 'door'
        info.doorId = ('0x%016X'):format(door.id)
        info.mechanism = Locale(door.locked and 'ui.locked' or 'ui.unlocked', door.ratio * 100)
    elseif info.kind == 'window' or info.kind == 'prop' then
        local joint = T.windowInfo(state, e)
        if joint then
            info.mechanism = Locale(joint.latched and 'ui.latched' or 'ui.joint', joint.joint, joint.ratio * 100)
        end
    end
end
