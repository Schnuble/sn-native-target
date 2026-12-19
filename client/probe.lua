local T, cfg = NativeTarget, NativeTarget.Config

local function finite(n)
    return type(n) == 'number' and n > -math.huge and n < math.huge
end

local function valid(p)
    return p and finite(p.x) and finite(p.y) and finite(p.z)
end

function T.position(p)
    if valid(p) then return ('%.2f   %.2f   %.2f'):format(p.x, p.y, p.z) end
end

local function distance(a, b)
    return math.sqrt((a.x-b.x)^2 + (a.y-b.y)^2 + (a.z-b.z)^2)
end

-- VI:MP returns radians. Cast from the camera to keep nearby hits centered.
function T.start(ped, now)
    local p, r = GetFinalRenderedCamCoord(), GetFinalRenderedCamRot(2)
    if not valid(p) or not valid(r) then return end
    local flat = cfg.Distance * math.cos(r.x)
    local start = cfg.Synchronous and StartExpensiveSynchronousShapeTestLosProbe or StartShapeTestLosProbe
    local handle = start(p.x, p.y, p.z,
        p.x - math.sin(r.z) * flat, p.y + math.cos(r.z) * flat, p.z + math.sin(r.x) * cfg.Distance,
        cfg.Flags, ped, cfg.Options)
    if handle and handle ~= 0 then
        return {handle=handle, from=p, ped=ped, started=now}
    end
end

function T.read(ray, now)
    -- VI:MP writes a 16-byte entity reference. An int pointer would truncate it.
    local status, hit, point, normal, entity = GetShapeTestResult(ray.handle,
        Citizen.PointerValueInt(), Citizen.PointerValueVector(), Citizen.PointerValueVector(),
        Citizen.PointerValueEntity(), cfg.ResultFlag)
    local age = (now or GetGameTimer()) - ray.started
    if status == 1 and age < cfg.TimeoutMs then return end
    local sample = {status=status, ms=age}
    if status == 1 then sample.kind = 'timeout'
    elseif status ~= 2 then sample.kind = 'invalid'
    elseif hit == 0 or hit == false then sample.kind = 'none'
    elseif not hit or not valid(point) then sample.kind = 'invalid'
    else
        local meters = distance(ray.from, point)
        if meters > cfg.Distance + 0.1 then
            sample.kind = 'invalid'
        else
            sample.hit, sample.distance = T.position(point), meters
            sample.point = { x=point.x, y=point.y, z=point.z }
            sample.floor = valid(normal) and normal.z > 0.7
            if entity == ray.ped then sample.kind = 'self'
            elseif not entity or entity == 0 then sample.kind = 'world'
            else sample.entity = entity end
        end
    end
    return sample
end

-- The head is the visual start of the line. Resolve the bone index per ped
-- because different models can map the same bone tag to different indices.
local function head(state, ped, origin, now)
    if not state.bone and now >= (state.retryBone or 0) then
        state.retryBone = now + 1000
        for _, tag in ipairs(cfg.HeadBones) do
            local index = GetPedBoneIndex(ped, tag)
            if index and index >= 0 then
                local p = GetWorldPositionOfEntityBone(ped, index)
                local offset = valid(p) and distance(p, origin)
                if offset and offset > 0.08 and offset < 1.5 then
                    state.bone = index
                    return p
                end
            end
        end
    elseif state.bone then
        local p = GetWorldPositionOfEntityBone(ped, state.bone)
        if valid(p) and distance(p, origin) < 1.5 then return p end
        state.bone = nil
    end
    return {x=origin.x, y=origin.y, z=origin.z + cfg.HeadOffset}
end

function T.projectHead(state, ped, now)
    local origin = GetEntityCoords(ped, false)
    if not valid(origin) then return end
    local p = head(state, ped, origin, now)
    local visible, x, y = GetScreenCoordFromWorldCoord(p.x, p.y, p.z,
        Citizen.PointerValueFloat(), Citizen.PointerValueFloat())
    if visible and finite(x) and finite(y) and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
        return math.floor(x * 10000 + 0.5), math.floor(y * 10000 + 0.5)
    end
end
