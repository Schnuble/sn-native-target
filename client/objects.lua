local T, cfg = NativeTarget, NativeTarget.Config

-- Keep 64-bit model keys in Lua. Send labels to the UI and keep entity
-- handles local to this client.
local function same(e, model)
    return DoesEntityExist(e) and GetEntityModel(e) == model
end

local function isDoor(kind)
    return kind == 'door' or kind == 'probableDoor'
end

function T.actionLabel(state, info)
    if info.kind == 'npc' or info.kind == 'player' then return 'protected' end
    if not info.entity or info.kind == 'gone' then return 'noAction' end
    if IsEntityAttached and IsEntityAttached(info.entity) then return 'protected' end
    if state.placed[info.entity] then return 'remove' end
    if isDoor(info.kind) then
        if not VimpBuildingDoor then return state.doors[info.entity] and 'closePassage' or 'passage' end
        return state.locks[info.entity] and 'release' or 'unlock'
    end
    if info.kind == 'window' then return 'windowToggle' end
    if info.kind == 'vehicle' then
        local lock = GetVehicleDoorLockStatus and GetVehicleDoorLockStatus(info.entity)
        return (lock == 0 or lock == 1) and 'lock' or 'unlock'
    end
    if not IsEntityAnObject(info.entity) then return 'protected' end
    if IsEntityAMissionEntity and IsEntityAMissionEntity(info.entity) then
        return cfg.RemoveScriptProps and 'remove' or 'protected'
    end
    return 'hideObject'
end

function T.capture(e)
    if not e or not DoesEntityExist(e) then return end
    local model = GetEntityModel(e)
    if not model or model == 0 then return end
    local info = T.describe(e, GetGameTimer())
    return {
        model = model, kind = info.kind, label = info.model or info.key,
        tint = cfg.Tint.Copy and info.tint or nil,
        rotation = GetEntityRotation(e, 2), heading = GetEntityHeading(e),
    }
end

local function occupied(e)
    return GetPedInVehicleSeat(e, -1) ~= 0 or GetVehicleNumberOfPassengers(e) > 0
end

local function removeCopy(e, model)
    if not same(e, model) then return true end
    if IsEntityAVehicle(e) then
        FreezeEntityPosition(e, false)
        if occupied(e) then return false end
        DeleteVehicle(e)
    elseif not IsEntityAPed(e) then
        DeleteObject(e)
    end
    return not DoesEntityExist(e)
end

local function countCopies(state)
    local count = 0
    for e, model in pairs(state.placed) do
        if same(e, model) then count = count + 1
        else state.placed[e] = nil end
    end
    return count
end

function T.place(state, job)
    local clip, p = job.clip, job.sample.point
    if clip.kind == 'npc' or clip.kind == 'player' then return 'noPedSpawn' end
    if countCopies(state) >= cfg.MaxPlacements then return 'limit' end
    local car = clip.kind == 'vehicle'
    local create = CreateObjectNoOffset or CreateObject
    if car then create = CreateVehicle end
    if not create then return 'unsupported' end
    local z = p.z
    -- Rest upright objects on the floor. Use the exact hit as the model
    -- origin for walls and tilted objects.
    local r = clip.rotation
    if job.sample.floor and GetModelDimensions and math.abs(r.x) < 0.05 and math.abs(r.y) < 0.05 then
        local low = GetModelDimensions(clip.model, Citizen.PointerValueVector(), Citizen.PointerValueVector())
        if low and low.z and low.z < 0 and low.z > -100 then z = z - low.z end
    end
    local e
    if car then e = create(clip.model, p.x, p.y, z, clip.heading)
    else e = create(clip.model, p.x, p.y, z, false, false, false) end
    if not e or e == 0 or not DoesEntityExist(e) then return 'spawnFailed' end
    local actual = GetEntityModel(e)
    if actual ~= clip.model then
        removeCopy(e, actual)
        return 'spawnFailed'
    end

    -- Streaming can outlive the tester or clipboard entry. Discard stale spawns.
    if state.closed or state.clip ~= clip then
        removeCopy(e, clip.model)
        return 'cancelled'
    end
    state.placed[e] = clip.model
    SetEntityRotation(e, r.x, r.y, r.z, 2, true)
    FreezeEntityPosition(e, true)
    if not car and clip.tint ~= nil and not T.applyTint(e, clip.tint) then return 'placedNoTint' end
    return 'placed', true
end

local function restoreDoor(state, e, entry)
    if state.doors[e] ~= entry then return end
    if same(e, entry.model) then
        SetEntityCollision(e, true, true, false)
        if GetEntityCollisionDisabled(e) then return false end
    end
    state.doors[e] = nil
    return true
end

local function passage(state, e, model)
    -- A model key cannot identify a registered door. The standard client
    -- can only change local collision here.
    if cfg.DoorPassageMs <= 0 or not GetEntityCollisionDisabled or not SetEntityCollision then
        return 'noDoorNative'
    end
    local entry = state.doors[e]
    if entry and entry.model == model then
        if restoreDoor(state, e, entry) then return 'passageClosed', true end
        return 'restoreFailed'
    end
    if GetEntityCollisionDisabled(e) then return 'alreadyOpen' end
    entry = {model=model}
    state.doors[e] = entry
    SetEntityCollision(e, false, false, false)
    SetTimeout(cfg.DoorPassageMs, function() restoreDoor(state, e, entry) end)
    if not GetEntityCollisionDisabled(e) then state.doors[e]=nil return 'passageFailed' end
    return 'passage', true
end

local function toggleLock(state, e, model)
    if not SetVehicleDoorsLocked or not GetVehicleDoorLockStatus then return 'unsupported' end
    local lock = GetVehicleDoorLockStatus(e)
    if type(lock) ~= 'number' or lock < 0 then return 'unsupported' end
    local car = state.vehicles[e]
    if not car or car.model ~= model or car.applied ~= lock then car = {model=model, lock=lock} end
    local target = (lock == 0 or lock == 1) and 2 or 1
    SetVehicleDoorsLocked(e, target)
    if GetVehicleDoorLockStatus(e) ~= target then return target == 1 and 'unlockFailed' or 'lockFailed' end
    car.applied = target
    state.vehicles[e] = car
    return target == 1 and 'unlocked' or 'relocked', true
end

function T.interact(state, job)
    local e, model = job.sample.entity, job.model
    if not model or model == 0 or not same(e, model) then return 'gone' end
    if IsEntityAPed(e) or (IsEntityAttached and IsEntityAttached(e)) then return 'protected' end
    if state.placed[e] == model then
        if not removeCopy(e, model) then return 'removeFailed' end
        state.placed[e] = nil
        return 'removed', true
    end
    if IsEntityAVehicle(e) then return toggleLock(state, e, model) end
    local kind = T.describe(e, GetGameTimer()).kind
    if isDoor(kind) or T.isNativeDoor(e) then
        if not VimpBuildingDoor then return passage(state, e, model) end
        return T.doorAction(state, job)
    end
    if kind == 'window' then return T.windowAction(state, job) end
    if not IsEntityAnObject(e) then return 'protected' end
    if IsEntityAMissionEntity(e) then
        if not cfg.RemoveScriptProps then return 'scriptProp' end
        DeleteObject(e)
        if DoesEntityExist(e) then return 'removeFailed' end
        return 'removed', true
    end

    -- Use the same model and origin to reverse the hide request on exit.
    if not CreateModelHideExcludingScriptObjects or not RemoveModelHide then return 'unsupported' end
    local p = GetEntityCoords(e, false)
    if not T.position(p) then return 'gone' end
    local key = ('%016X:%.4f:%.4f:%.4f'):format(model, p.x, p.y, p.z)
    if state.hides[key] then return 'hidePending' end
    CreateModelHideExcludingScriptObjects(p.x, p.y, p.z, cfg.HideRadius, model, true)
    state.hides[key] = {pos=p, model=model}
    return 'hide', true
end

function T.cleanup(state)
    state.closed, state.clip, state.pending = true, nil, nil
    T.restoreTints(state)
    T.restoreWindows(state)
    T.restoreDoors(state)
    for e, model in pairs(state.placed) do pcall(removeCopy, e, model) end
    for e, entry in pairs(state.doors) do pcall(restoreDoor, state, e, entry) end
    for e, car in pairs(state.vehicles) do
        if same(e, car.model) and GetVehicleDoorLockStatus(e) == car.applied then
            pcall(SetVehicleDoorsLocked, e, car.lock)
        end
    end
    for _, hidden in pairs(state.hides) do
        local p = hidden.pos
        pcall(RemoveModelHide, p.x, p.y, p.z, cfg.HideRadius, hidden.model, false)
    end
end
