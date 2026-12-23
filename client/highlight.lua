local T = NativeTarget
local active, model

-- One local selection. The engine retains the effect until explicitly cleared.
function T.highlight(entity)
    local apply = N_0xd770cef9b796c4af
    if type(apply) ~= 'function' then return end
    if not T.Config.Highlight or not entity or entity == 0 or entity == PlayerPedId()
        or not DoesEntityExist(entity) then entity = nil end
    local nextModel = entity and GetEntityModel(entity)
    if active == entity and model == nextModel then return end

    -- A streamed-out handle may already refer to a different object.
    if active and DoesEntityExist(active) and GetEntityModel(active) == model then
        pcall(apply, active, false, 0.0, 0.0, 0.0)
    end
    active, model = nil, nil
    if entity and nextModel and nextModel ~= 0 then
        local ok, result = pcall(apply, entity, true, 6.0, 0.08, 0.08)
        if ok and result ~= false then active, model = entity, nextModel end
    end
end
