local T, cfg = NativeTarget, NativeTarget.Config

local excluded = {
    frame=true, washer=true, blinds=true, shade=true, canopy=true, cobweb=true,
    sign=true, wall=true, pipe=true, vfx=true, ship=true, air=true, veh=true,
    door=true, lod=true, slod=true,
}

function T.isWindow(model, name)
    local rule = cfg.Windows[model]
    if rule == nil and name then rule = cfg.Windows[name] end
    if rule ~= nil then return rule == true end
    if not name then return false end
    local window, glass, pane = false, false, false
    for part in name:lower():gmatch('[a-z0-9]+') do
        if excluded[part] then return false end
        if part == 'window' or part == 'windows' or part == 'breakablewindow' then window = true end
        if part == 'glass' then glass = true end
        if part == 'pane' then pane = true end
    end
    return window or (glass and pane)
end

-- GTA VI OBJECT natives (rage.tools/vi-natives). VI:MP exposes these
-- signatures by hash.
local HAS_JOINTS, HAS_JOINT = 0xE46A622DC81984BA, 0x36281907A619C964
local GET_RATIO, IS_LATCHED = 0x2E1C42EE7BB4BCA2, 0xC7AE675388554FF1
local UNLATCH, SNAP, LATCH = 0xF9576EEE796A546A, 0xE0D1FF3D2AB4AA5C, 0x5C99C16D0BAD88EF

local function same(e, model)
    return e and e ~= 0 and model and model ~= 0 and DoesEntityExist(e) and GetEntityModel(e) == model
end

local function nearestJoint(e, hit)
    if not Citizen.InvokeNative(HAS_JOINTS, e) then return end
    local joints = {}
    -- Use the game's scan range. Bone 0 must also pass the joint test.
    for i = 0, 7 do
        if Citizen.InvokeNative(HAS_JOINT, e, i) then joints[#joints + 1] = i end
    end
    if #joints < 2 then return joints[1] end
    local nearest, best = nil, math.huge
    for _, i in ipairs(joints) do
        local p = GetWorldPositionOfEntityBone(e, i)
        if p then
            local d = (p.x-hit.x)^2 + (p.y-hit.y)^2 + (p.z-hit.z)^2
            if d < best then nearest, best = i, d end
        end
    end
    return nearest
end

local function read(e, joint)
    local ratio = Citizen.InvokeNative(GET_RATIO, e, joint)
    local latched = Citizen.InvokeNative(IS_LATCHED, e, joint)
    if type(ratio) == 'number' and ratio >= 0 and ratio <= 1 and type(latched) == 'boolean' then
        return {joint=joint, ratio=ratio, latched=latched}
    end
end

local function matches(a, b)
    return a and b and a.latched == b.latched and math.abs(a.ratio - b.ratio) < 0.02
end

-- Only inspect unrecognized props. Require a window match before moving a joint.
function T.probeWindow(state, job)
    local e = job.sample.entity
    local ok, info = pcall(function()
        local joint = nearestJoint(e, job.sample.point)
        if joint then return read(e, joint) end
    end)
    if ok and info then
        state.jointProbe = {entity=e, model=job.model, info=info}
        return 'unmappedJoint'
    end
    return 'noMechanism'
end

local function apply(e, current, target)
    local joint = target.joint
    if current.latched then Citizen.InvokeNative(UNLATCH, e, joint) end
    Citizen.InvokeNative(SNAP, e, joint, target.ratio)
    if target.latched then Citizen.InvokeNative(LATCH, e, joint) end
end

local function toggle(state, job)
    local e, model = job.sample.entity, job.model
    if state.closed then return 'cancelled', false end
    if not same(e, model) then return 'gone', false end
    if not IsEntityAnObject(e) or not T.isWindow(model, cfg.Models[model] or T.Models[model]) then
        return 'protected', false
    end
    local joint = nearestJoint(e, job.sample.point)
    if not joint then return 'noWindowJoint', false end
    local before = read(e, joint)
    if not before then return 'windowRejected', false end

    local entry = state.windows[e]
    if not entry or entry.model ~= model then
        entry = {model=model, joints={}}
        state.windows[e] = entry
    end
    local saved = entry.joints[joint]
    if saved and not matches(before, saved.last) then saved = nil end
    local original = saved and saved.original or before
    local ratio = before.ratio > 0.02 and 0.0 or 1.0
    local target = {joint=joint, ratio=ratio, latched=original.latched and math.abs(original.ratio-ratio) < 0.02}
    local change = {original=original, last=target}
    entry.joints[joint] = change
    local ok = pcall(apply, e, before, target)
    local after = read(e, joint)
    if ok and not matches(after, target) then
        -- SNAP may take another physics step to update the pose. Track the
        -- intermediate state in case the tester stops while waiting.
        if after and after.ratio == before.ratio then change.pending = after end
        Wait(80)
        change.pending = nil
        if state.closed then return 'cancelled', false end
        if not same(e, model) or not Citizen.InvokeNative(HAS_JOINT, e, joint) then return 'gone', false end
        after = read(e, joint)
    end
    if not matches(after, target) then
        -- Undo partial changes while preserving any external position updates.
        if after and before.latched and not after.latched and after.ratio == before.ratio then
            Citizen.InvokeNative(LATCH, e, joint)
            after = read(e, joint)
        elseif after and target.latched and not after.latched and after.ratio == target.ratio then
            apply(e, after, before)
            after = read(e, joint)
        end
        entry.joints[joint] = saved
        entry.info = after
        return 'windowRejected', false
    end
    entry.info = after
    if matches(after, original) then entry.joints[joint] = nil end
    return ratio == 1 and 'windowOpened' or 'windowClosed', true
end

function T.windowAction(state, job)
    local ok, key, success = pcall(toggle, state, job)
    if not ok then return 'unsupported', false end
    return key, success
end

function T.windowInfo(state, e)
    local entry = state.windows[e]
    if entry and same(e, entry.model) then return entry.info end
    local probe = state.jointProbe
    if probe and probe.entity == e and same(e, probe.model) then return probe.info end
end

local function restore(e, model, joint, saved)
    if not same(e, model) or not Citizen.InvokeNative(HAS_JOINT, e, joint) then return end
    local current = read(e, joint)
    if matches(current, saved.last) or matches(current, saved.pending) then apply(e, current, saved.original) end
end

function T.restoreWindows(state)
    for e, entry in pairs(state.windows) do
        for joint, saved in pairs(entry.joints) do pcall(restore, e, entry.model, joint, saved) end
    end
    state.windows = {}
end
