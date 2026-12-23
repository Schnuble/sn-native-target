local T, cfg = NativeTarget, NativeTarget.Config
if cfg.Enabled == false then return end
local current
local interval = math.max(10, cfg.IntervalMs)
local panelInterval = math.max(interval, cfg.PanelMs)

local function missing()
    if not StartShapeTestLosProbe and not (cfg.Synchronous and StartExpensiveSynchronousShapeTestLosProbe) then
        return 'StartShapeTestLosProbe'
    end
    for _, name in ipairs({
        'GetShapeTestResult', 'GetScreenCoordFromWorldCoord',
        'GetFinalRenderedCamCoord', 'GetFinalRenderedCamRot', 'GetPedBoneIndex',
        'GetWorldPositionOfEntityBone', 'GetEntityCoords', 'GetEntityModel', 'DoesEntityExist',
        'IsEntityAPed', 'IsEntityAVehicle', 'IsEntityAnObject', 'IsPedAPlayer'
    }) do
        if not _G[name] then return name end
    end
    for _, name in ipairs({'PointerValueEntity','PointerValueInt','PointerValueVector','PointerValueFloat'}) do
        if not Citizen or not Citizen[name] then return 'Citizen.' .. name end
    end
end

local function show(state)
    SendNUIMessage({
        type='target:show', labels=T.Labels(), range=cfg.Distance, command=cfg.Command,
        keys=cfg.Keys, clipboard=state.clip and state.clip.label, clipTint=state.clip and state.clip.tint,
        clipKind=state.clip and state.clip.kind
    })
    state.nextProbe, state.x, state.y, state.scanning = 0, nil, nil, nil
end

local function hide()
    T.highlight()
    SendNUIMessage({type='target:hide'})
end

local function panel(state, now)
    local sample = state.sample or {kind='pending', status=1}
    local info = sample.entity and T.describe(sample.entity, now) or {kind=sample.kind}
    if info.entity and info.kind ~= 'gone' then T.describeBuilding(state, info) end
    if info.kind == 'prop' then T.describeCash(state, info) end
    T.highlight(info.kind ~= 'gone' and info.entity or nil)
    info.action = T.actionLabel(state, info)
    if info.entity then
        info.canResetTint = state.tints[info.entity] ~= nil
        info.entity = tostring(info.entity)
    end
    if info.parent then info.parent = tostring(info.parent) end
    info.hit, info.distance = sample.hit, sample.distance
    info.status, info.ms, info.bone = sample.status, sample.ms, state.bone
    return info
end

local function tick(state, now)
    local ped = PlayerPedId()
    if IsPauseMenuActive() or (IsScreenFadedIn and not IsScreenFadedIn()) then
        if not state.hidden then
            hide()
            state.hidden, state.ray, state.sample = true, nil, nil
        end
        return 200
    end
    if state.hidden then
        state.hidden = false
        show(state)
    end
    if state.ped ~= ped then
        T.highlight()
        state.ped, state.bone, state.retryBone, state.nextProbe = ped, nil, nil, 0
        state.ray, state.sample = nil, nil
    end

    local x, y, due
    if not ped or ped == 0 or not DoesEntityExist(ped) then
        due = not state.sample or state.sample.kind ~= 'noPed'
        state.ray, state.sample = nil, {kind='noPed'}
    else
        -- Some builds invalidate a completed probe before the next Lua tick.
        if not state.ray and now >= state.nextProbe then
            state.ray = T.start(ped, now)
            state.nextProbe = now + panelInterval
            if not state.ray then
                state.sample, state.nextProbe, due = {kind='invalid', status=0}, now + cfg.TimeoutMs, true
            end
        end
        if state.ray then
            local sample = T.read(state.ray)
            if sample then
                state.sample, state.ray, due = sample, nil, true
                state.measured = now
                if sample.kind == 'timeout' then state.nextProbe = now + cfg.TimeoutMs end
            elseif not state.sample or (now >= state.nextProbe and state.sample.kind ~= 'pending') then
                state.sample, due = {kind='pending', status=1}, true
            end
        end
        x, y = T.projectHead(state, ped, now)
    end

    -- Update the line independently, and skip messages for unchanged positions.
    if due or x ~= state.x or y ~= state.y then
        SendNUIMessage({type='target:frame', x=x or false, y=y or false, info=due and panel(state, now) or nil})
        state.x, state.y = x, y
    end
    if state.ray then return 1 end
    return state.sample and state.sample.kind == 'noPed' and 200 or interval
end

local function run(state)
    while current == state do
        local ok, delay = pcall(tick, state, GetGameTimer())
        if not ok then
            T.highlight()
            state.error = {kind='failure', problem=tostring(delay):sub(1, 180)}
            SendNUIMessage({type='target:frame', info=state.error})
            return
        end
        Wait(delay)
    end
end

local function toggle(mode)
    if mode == 'off' or (mode == 'toggle' and current) then
        local old = current
        current = nil
        hide()
        if old then T.cleanup(old) end
        return
    end
    if current then return end
    local state = {placed={}, hides={}, doors={}, vehicles={}, tints={}, windows={}, locks={}, motions={}}
    current = state
    show(state)
    local name = missing()
    if name then
        state.error = {kind='unavailable', problem=name}
        SendNUIMessage({type='target:frame', info=state.error})
        return
    end
    CreateThread(function() run(state) end)
end

T.bindKeys(function() return current end)

RegisterNetEvent(T.Prefix .. 'toggle', function(mode)
    if tonumber(source) ~= 65535 then return end
    if mode == 'toggle' or mode == 'on' or mode == 'off' then toggle(mode) end
end)

RegisterNUICallback('targetReady', function(_, cb)
    cb({ok=true})
    if not current or current.hidden then return end
    show(current)
    if current.error then SendNUIMessage({type='target:frame', info=current.error}) end
end)

AddEventHandler('onClientResourceStop', function(name)
    if name == GetCurrentResourceName() then toggle('off') end
end)
