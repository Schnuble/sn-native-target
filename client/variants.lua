local T, cfg = NativeTarget, NativeTarget.Config

-- The native database infers this getter. Reject implausible values before
-- applying a tint or recording it for cleanup.
function T.readTint(e)
    if not GetObjectTintIndex or not IsEntityAnObject(e) then return end
    local ok, index = pcall(GetObjectTintIndex, e)
    if ok and math.type(index) == 'integer' and index >= 0 and index <= 255 then return index end
end

function T.applyTint(e, index)
    if not IsEntityAnObject(e) then return false end
    if T.readTint(e) == index then return true end
    if not SetObjectTintIndex or not pcall(SetObjectTintIndex, e, index) then return false end
    return T.readTint(e) == index
end

function T.changeTint(state, job)
    local e = job.sample.entity
    if not DoesEntityExist(e) or GetEntityModel(e) ~= job.model then return 'gone' end
    if IsEntityAPed(e) or IsEntityAVehicle(e) or not IsEntityAnObject(e) then return 'protected' end
    local current = T.readTint(e)
    if current == nil or not SetObjectTintIndex then return 'noTint' end
    local saved = state.tints[e]
    if saved and saved.model ~= job.model then saved, state.tints[e] = nil, nil end
    local index
    if job.action == 'tintReset' then
        if not saved then return 'noTintChange' end
        index = saved.index
    else
        local low, high = math.max(0, cfg.Tint.Min), math.min(255, cfg.Tint.Max)
        if low > high then return 'noTint' end
        index = current + (job.action == 'tintUp' and 1 or -1)
        if index > high then index = low elseif index < low then index = high end
        if not saved then state.tints[e] = {model=job.model, index=current} end
    end
    if not T.applyTint(e, index) then return 'tintRejected' end
    if job.action == 'tintReset' then state.tints[e] = nil end
    return 'tintChanged', true
end

function T.restoreTints(state)
    for e, saved in pairs(state.tints) do
        if DoesEntityExist(e) and GetEntityModel(e) == saved.model then
            pcall(T.applyTint, e, saved.index)
        end
    end
end

function T.parent(e)
    if not GetEntityAttachedTo then return end
    local ok, parent = pcall(GetEntityAttachedTo, e)
    if not ok or not parent or parent == 0 or parent == e or not DoesEntityExist(parent) then return end
    local key = GetEntityModel(parent)
    local label = cfg.Models[key] or T.Models[key] or (key and ('0x%016X'):format(key))
    return ('#%s · %s'):format(parent, label or '—')
end

-- Scan on demand. A visible billboard may lack its own collision, so report
-- catalog matches separately from objects detected at the recorded location.
function T.scanBillboards(point)
    local nearby = {}
    local limit = cfg.BillboardRadius ^ 2
    for _, row in ipairs(T.Billboards) do
        local d = (point.x-row[2])^2 + (point.y-row[3])^2 + (point.z-row[4])^2
        if d <= limit then nearby[#nearby+1] = {row=row, distance=d} end
    end
    table.sort(nearby, function(a,b) return a.distance < b.distance end)
    local hits = {}
    for i=1,math.min(3, #nearby) do
        local candidate = nearby[i]
        local row, present = candidate.row, false
        if GetModelKey and DoesObjectOfTypeExistAtCoords then
            local model = GetModelKey(row[1])
            if model and model ~= 0 then
                T.Models[model] = T.Models[model] or row[1]
                local ok, found = pcall(DoesObjectOfTypeExistAtCoords, row[2], row[3], row[4], 2.0, model, false)
                present = ok and found == true
            end
        end
        hits[i] = {name=row[1], distance=math.sqrt(candidate.distance), present=present}
    end
    return hits
end
