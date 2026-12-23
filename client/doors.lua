local T, cfg = NativeTarget, NativeTarget.Config
local Locale = T.Locale

-- The bridge calls GetDoorFromEntity even on a read. Never use it to identify
-- an arbitrary prop. A native access violation is not caught by Lua's pcall.
function T.isNativeDoor(e)
    if not e or e == 0 or not DoesEntityExist(e) or not IsEntityAnObject(e)
        or IsEntityAPed(e) or IsEntityAVehicle(e) or (IsEntityAttached and IsEntityAttached(e))
        or not T.doorKind(GetEntityModel(e)) or type(N_0xb462b7d1ccf5fd3e) ~= 'function' then
        return false
    end
    local ok, result = pcall(N_0xb462b7d1ccf5fd3e, e)
    return ok and result == true
end

-- Recheck on delayed reads and cleanup writes. Keep the 64-bit ID in Lua
-- and have the bridge compare it before modifying the door.
local function doorState(e, mode, expected, target)
    if type(VimpBuildingDoor) ~= 'function' or not T.isNativeDoor(e) then return end
    local ok, id, locked, ratio = pcall(VimpBuildingDoor, e, mode or 'read', expected, target)
    if ok and math.type(id) == 'integer' and id ~= 0 and (not expected or id == expected) and type(locked) == 'boolean'
        and type(ratio) == 'number' and math.abs(ratio) <= 1.01 then
        return {id=id, locked=locked, ratio=ratio}
    end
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
    -- Restore a moved leaf while the test's unlock is still active. If we
    -- locked an unlocked door, release the lock before reopening it.
    if entry.locked then restoreMotion(state, e) end
    if same(e, entry.model) and doorState(e, 'clear', entry.id) then
        state.locks[e] = nil
        restoreMotion(state, e)
        return true
    end
end

function T.restoreDoors(state)
    for e, entry in pairs(state.locks) do pcall(release, state, e, entry) end
    for e in pairs(state.motions) do pcall(restoreMotion, state, e) end
end

local function rememberMotion(state, e, before)
    local initial = state.motions[e]
    if not initial or initial.id ~= before.id or initial.model ~= before.model then
        state.motions[e] = before
    end
end

local function moveDoor(state, e, before)
    if before.locked then return 'doorLocked' end
    local opening = math.abs(before.ratio) < 0.02
    local target = opening and 1.0 or 0.0
    if not doorState(e, 'move', before.id, target) then return 'motionRejected' end
    SendNUIMessage({type='target:checking', message=Locale('result.checkingMotion')})
    rememberMotion(state, e, before)
    -- Let ordinary doors finish quickly but allow slower garage doors time.
    local after
    for elapsed = 0, math.max(100, cfg.DoorMotionMs) - 1, 100 do
        Wait(100)
        if state.closed then return 'cancelled' end
        if not same(e, before.model) then return 'gone' end
        after = doorState(e, 'read', before.id)
        if not after then return 'gone' end
        if math.abs(after.ratio - target) < 0.02 then
            return opening and 'doorOpen' or 'doorClosed', true
        end
    end
    if math.abs(after.ratio - target) < math.abs(before.ratio - target) - 0.01 then
        return 'doorMoved', true
    end
    return 'motionRejected'
end

function T.doorAction(state, job)
    local e, model = job.sample.entity, job.model
    if not same(e, model) then return 'gone' end
    if state.placed[e] == model then return 'unregisteredDoor' end
    if not VimpBuildingDoor then return 'doorBuild' end
    local before = doorState(e)
    if not before then return 'unregisteredDoor' end
    before.model = model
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
    elseif job.action == 'building' then
        if not doorState(e, 'lock', before.id) then return 'lockFailed' end
        state.locks[e] = before
        rememberMotion(state, e, before) -- locking also closes the door
    else
        return 'doorAlreadyUnlocked', true
    end
    Wait(math.max(50, cfg.DoorCheckMs))
    if state.closed then return 'cancelled' end
    if not same(e, model) then return 'gone' end
    local after = doorState(e, 'read', before.id)
    if not after then
        if not entry then release(state, e, before) end
        return 'gone'
    end
    if entry then return 'doorReleased', true end
    if after.locked == before.locked then
        release(state, e, before)
        return before.locked and 'doorRejected' or 'lockFailed'
    end
    return after.locked and 'doorRelocked' or 'doorUnlocked', true
end

-- The dedicated test key must never hide an object, delete it or change collision.
function T.buildingAction(state, job)
    local e, model = job.sample.entity, job.model
    if not same(e, model) then return 'gone' end
    if not IsEntityAnObject(e) or IsEntityAPed(e) or IsEntityAVehicle(e)
        or (IsEntityAttached and IsEntityAttached(e)) then return 'protected' end
    local kind = T.describe(e, GetGameTimer()).kind
    if kind == 'door' or kind == 'probableDoor' then
        return T.doorAction(state, job)
    end
    if job.action ~= 'swing' then
        if kind == 'window' then return T.windowAction(state, job) end
        return T.probeWindow(state, job)
    end
    return 'noMechanism'
end

-- Inspect the current hit without registering a door or changing its state.
function T.describeBuilding(state, info)
    local e = info.entity
    if info.kind == 'door' or info.kind == 'probableDoor' then
        local door = not state.placed[e] and doorState(e)
        if not door then
            info.kind = 'probableDoor'
            return
        end
        info.kind, info.locked, info.openRatio = 'door', door.locked, door.ratio
        info.doorId = ('0x%016X'):format(door.id)
        info.mechanism = Locale(door.locked and 'ui.locked' or 'ui.unlocked', door.ratio * 100)
        local entry = state.locks[e]
        info.buildingAction = entry and entry.id == door.id and 'release'
            or (door.locked and 'unlock' or 'lock')
        if not door.locked then
            info.swingAction = math.abs(door.ratio) < 0.02 and 'openDoor' or 'closeDoor'
        end
    elseif info.kind == 'window' or info.kind == 'prop' then
        local joint = T.windowInfo(state, e)
        if joint then
            info.mechanism = Locale(joint.latched and 'ui.latched' or 'ui.joint', joint.joint, joint.ratio * 100)
        end
    end
end
