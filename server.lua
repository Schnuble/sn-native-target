local cfg, prefix = NativeTarget.Config, NativeTarget.Prefix
local sessions, lastToggle = {}, {}
local edits = { place=true, interact=true, building=true, swing=true, tintDown=true, tintUp=true, tintReset=true }

-- The standalone server uses connection IDs and the built-in ACE check only.
local function permitted(src)
    local rule = Config.Permissions.Raycast
    if rule.enabled == false then return true end
    return type(rule.permission) == 'string' and rule.permission ~= ''
        and IsPlayerAceAllowed(src, rule.permission) == true
end

local function set(src, mode)
    if not src or src <= 0 then return end
    local on = mode == 'on' or (mode == 'toggle' and not sessions[src])
    if on and not permitted(src) then
        if not sessions[src] then return end
        on = false
    end
    sessions[src] = on and (sessions[src] or {}) or nil
    TriggerClientEvent(prefix .. 'toggle', src, on and 'on' or 'off')
end

RegisterCommand(cfg.Command, function(src, args)
    local mode = args[1] and args[1]:lower() or 'toggle'
    if not args[2] and (mode == 'toggle' or mode == 'on' or mode == 'off') then
        set(tonumber(src), mode)
    end
end, false)

RegisterNetEvent(prefix .. 'toggleRequest', function()
    local src, now = tonumber(source), GetGameTimer()
    if not src or src <= 0 or not cfg.Keys.toggle then return end
    if lastToggle[src] and now - lastToggle[src] < 200 then return end
    lastToggle[src] = now
    set(src, 'toggle')
end)

RegisterNetEvent(prefix .. 'request', function(ticket, action)
    local src = tonumber(source)
    local session = sessions[src]
    if not session or math.type(ticket) ~= 'integer' or ticket < 1 or not edits[action] then return end
    local now = GetGameTimer()
    if session.lastEdit and now - session.lastEdit < 150 then return end
    session.lastEdit = now
    if not permitted(src) then return set(src, 'off') end
    TriggerClientEvent(prefix .. 'approved', src, ticket, action)
end)

AddEventHandler('playerDropped', function()
    local src = tonumber(source)
    sessions[src], lastToggle[src] = nil, nil
end)
