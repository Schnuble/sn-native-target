local T, cfg = NativeTarget, NativeTarget.Config
local players, refreshAt = {}, 0
local cashModels = cfg.CashModels or {}

-- VI:MP replicas may fail IsPedAPlayer. A player's network ID is their
-- server ID. Verify the actual ped to exclude owned NPCs and stale IDs.
local function playerOf(entity, net, now)
    if net and GetPlayerFromServerId then
        local index = GetPlayerFromServerId(net)
        if index and index >= 0 and GetPlayerPed(index) == entity then return index end
    end
    -- Retain the in-scope list for builds without entity IDs and for
    -- players whose replacement ped has not received its network ID yet.
    if now >= refreshAt then
        players, refreshAt = {}, now + 250
        for _, player in ipairs(GetActivePlayers()) do
            local ped = GetPlayerPed(player)
            if ped and ped ~= 0 then players[ped] = player end
        end
    end
    local player = players[entity]
    if player and GetPlayerPed(player) == entity then return player end
end

local nonDoors = {
    frame=true, doorframe=true, hinge=true, handle=true, knob=true, lock=true,
    doorbell=true, post=true, pillar=true, sensor=true, sign=true, control=true,
    batch=true, batchslod=true, cabinet=true, cupboard=true, fridge=true, locker=true,
    car=true, truck=true, scrap=true, overheadbin=true, oxygenmask=true, policetape=true,
    chime=true, garageswitch=true, rollerswitch=true, peephole=true, defenderlock=true,
    cash=true, money=true, till=true, envelope=true, register=true,
}

-- Name matches are hints. Never probe arbitrary props with door natives.
-- A custom display name must not override a known cash prop or a fitting.
function T.doorKind(model)
    if not model or model == 0 then return end
    local original = T.Models[model]
    local name = cfg.Models[model] or original
    if cashModels[model] or cashModels[name] or cashModels[original] then return end
    local rule = cfg.Doors[model]
    if rule == nil and name then rule = cfg.Doors[name] end
    if rule == false then return end
    local likely = false
    for part in (original or name or ''):lower():gmatch('[a-z0-9]+') do
        if nonDoors[part] or part:match('^s?lod%d*$') or part:match('frame$') then return end
        if part == 'door' or part == 'doors' or part == 'dcdoor' or part == 'resdoor'
            or part == 'gate' or part == 'gates' then likely = true end
    end
    if rule == true then return 'door' end
    if likely then return 'probableDoor' end
end

-- Read metadata at the panel refresh rate without scanning the entity pool.
function T.describe(entity, now)
    if not DoesEntityExist(entity) then return {kind='gone', entity=entity} end
    local model = GetEntityModel(entity)
    local name = cfg.Models[model] or T.Models[model]
    local hash = GetEntityModelNameHash and GetEntityModelNameHash(entity)
    if not hash and name and GetHashKey then hash = GetHashKey(name) end
    local net = NetworkGetNetworkIdFromEntity and NetworkGetNetworkIdFromEntity(entity)
    local info = {
        entity = entity, model = name, origin = T.position(GetEntityCoords(entity, false)),
        networkId = net and net > 0 and net or nil,
        -- Format before JSON serialization to preserve 64-bit precision in JavaScript.
        key = model and model ~= 0 and ('0x%016X'):format(model) or nil,
        hash = hash and ('0x%08X'):format(hash & 0xffffffff) or nil
    }
    if IsEntityAPed(entity) then
        local player = playerOf(entity, info.networkId, now)
        if player then
            info.kind = 'player'
            info.player = ('%s · #%s'):format(GetPlayerName(player) or '—', GetPlayerServerId(player))
        else
            info.kind = IsPedAPlayer(entity) and 'player' or 'npc'
        end
    elseif IsEntityAVehicle(entity) then
        info.kind = 'vehicle'
    else
        info.kind = T.doorKind(model) or (T.isWindow(model, name) and 'window')
            or (IsEntityAnObject(entity) and 'prop' or 'entity')
        info.tint = T.readTint(entity)
        info.parent = T.parent(entity)
    end
    return info
end
