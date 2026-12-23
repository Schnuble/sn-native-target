local T, cfg = NativeTarget, NativeTarget.Config
local Locale = T.Locale
local sequence = 0

local function available(state)
    return state and not state.closed and not state.hidden and not state.error
        and not IsNuiFocused() and not IsPauseMenuActive()
        and (not IsScreenFadedIn or IsScreenFadedIn())
end

local function feedback(state, result, ok)
    if state.closed or state.hidden then return end
    local message = result == 'passage' and Locale('result.passage', cfg.DoorPassageMs / 1000)
        or Locale('result.' .. result)
    SendNUIMessage({
        type='target:edit', message=message, ok=ok == true,
        clipboard=state.clip and state.clip.label or false, clipTint=state.clip and state.clip.tint,
        clipKind=state.clip and state.clip.kind
    })
end

-- Retain the hit from the key press while the server checks permission.
local function aim(state, now)
    local ped = PlayerPedId()
    if not ped or ped == 0 or ped ~= state.ped or not DoesEntityExist(ped) then return end
    if cfg.Synchronous and StartExpensiveSynchronousShapeTestLosProbe then
        local ray = T.start(ped, now)
        if ray then return T.read(ray) end
    elseif state.measured and now - state.measured <= math.max(cfg.PanelMs, cfg.IntervalMs) + 60 then
        return state.sample
    end
end

local function press(state, action)
    if action == 'scan' and state.scanning then
        state.scanning = nil
        return SendNUIMessage({type='target:scan', rows=false})
    end
    if action == 'clear' then
        state.clip, state.pending = nil, nil
        return feedback(state, 'cleared', true)
    end
    if state.pending or state.busy then return feedback(state, 'busy') end
    if action == 'place' and not state.clip then return feedback(state, 'empty') end
    local now = GetGameTimer()
    local sample = aim(state, now)
    if not sample or not sample.point or sample.kind == 'self' then return feedback(state, 'noHit') end
    if action == 'scan' then
        local rows = T.scanBillboards(sample.point)
        if #rows == 0 then return feedback(state, 'noBoards') end
        state.scanning = true
        return SendNUIMessage({type='target:scan', rows=rows})
    end
    if action == 'copy' then
        local clip = T.capture(sample.entity)
        if not clip then return feedback(state, 'noObject') end
        state.clip = clip
        return feedback(state, 'copied', true)
    end
    local e = sample.entity
    if action ~= 'place' and (not e or not DoesEntityExist(e)) then return feedback(state, 'noObject') end
    if state.nextEdit and now < state.nextEdit then return feedback(state, 'busy') end
    state.nextEdit = now + 200
    sequence = sequence + 1
    local job = {
        ticket=sequence, action=action, sample=sample, clip=state.clip,
        model=e and GetEntityModel(e), ped=state.ped
    }
    state.pending = job
    TriggerServerEvent(T.Prefix .. 'request', job.ticket, action)
    SetTimeout(2500, function()
        if state.pending ~= job then return end
        state.pending = nil
        feedback(state, 'timeout')
    end)
end

local function bind(current, action, key)
    if type(key) ~= 'string' or key == '' then return end
    local cmd = 'sn_raycast_' .. action
    RegisterCommand(cmd, function()
        if action == 'toggle' then
            if not IsNuiFocused() and not IsPauseMenuActive() then TriggerServerEvent(T.Prefix .. 'toggleRequest') end
            return
        end
        local state = current()
        if not available(state) then return end
        if not pcall(press, state, action) then feedback(state, 'failed') end
    end, false)
    cfg.Keys[action] = key:upper()
    RegisterKeyMapping(cmd, Locale('ui.' .. action), 'keyboard', cfg.Keys[action])
end

function T.bindKeys(current)
    for action, key in pairs(cfg.Keys) do bind(current, action, key) end

    RegisterNetEvent(T.Prefix .. 'approved', function(ticket, action)
        local state = current()
        local job = state and state.pending
        if tonumber(source) ~= 65535 or not job or job.ticket ~= ticket or job.action ~= action then return end
        state.pending = nil
        if not available(state) or PlayerPedId() ~= job.ped then return end
        state.busy = true
        CreateThread(function()
            local ok, reason, success = pcall(function()
                if not available(state) or PlayerPedId() ~= job.ped then return 'cancelled' end
                if action == 'place' then return T.place(state, job) end
                if action == 'building' or action == 'swing' then return T.buildingAction(state, job) end
                if action == 'tintDown' or action == 'tintUp' or action == 'tintReset' then
                    return T.changeTint(state, job)
                end
                return T.interact(state, job)
            end)
            state.busy, state.nextProbe = false, 0
            if action == 'place' and state.clip ~= job.clip then return end
            feedback(state, ok and reason or 'failed', ok and success)
        end)
    end)
end
