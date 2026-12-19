local T, cfg = NativeTarget, NativeTarget.Config
local players, refreshAt = {}, 0

-- IsPedAPlayer can miss local replicas of remote players.
local function playerOf(entity, now)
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

local fittings = {
    frame=true, doorframe=true, hinge=true, handle=true, knob=true, lock=true,
    doorbell=true, post=true, pillar=true, sensor=true, sign=true, control=true,
}

local function doorKind(model, name)
    local rule = cfg.Doors[model]
    if rule == nil and name then rule = cfg.Doors[name] end
    if rule ~= nil then return rule and 'door' or nil end
    if not name then return end
    local likely = false
    for part in name:lower():gmatch('[a-z0-9]+') do
        if fittings[part] then return end
        if part == 'door' or part == 'doors' or part == 'dcdoor' or part == 'resdoor'
            or part == 'gate' or part == 'gates' then likely = true end
    end
    if likely then return 'probableDoor' end
end

-- Read metadata at the panel refresh rate without scanning the entity pool.
function T.describe(entity, now)
    if not DoesEntityExist(entity) then return {kind='gone', entity=entity} end
    local model = GetEntityModel(entity)
    local name = cfg.Models[model] or T.Models[model]
    local hash = GetEntityModelNameHash and GetEntityModelNameHash(entity)
    if not hash and name and GetHashKey then hash = GetHashKey(name) end
    local info = {
        entity = entity, model = name, origin = T.position(GetEntityCoords(entity, false)),
        -- Format before JSON serialization to preserve 64-bit precision in JavaScript.
        key = model and model ~= 0 and ('0x%016X'):format(model) or nil,
        hash = hash and ('0x%08X'):format(hash & 0xffffffff) or nil
    }
    if IsEntityAPed(entity) then
        local player = playerOf(entity, now)
        if player then
            info.kind = 'player'
            info.player = ('%s · #%s'):format(GetPlayerName(player) or '—', GetPlayerServerId(player))
        else
            info.kind = IsPedAPlayer(entity) and 'player' or 'npc'
        end
    elseif IsEntityAVehicle(entity) then
        info.kind = 'vehicle'
    else
        info.kind = doorKind(model, name) or (T.isWindow(model, name) and 'window')
            or (IsEntityAnObject(entity) and 'prop' or 'entity')
        info.tint = T.readTint(entity)
        info.parent = T.parent(entity)
    end
    return info
end
