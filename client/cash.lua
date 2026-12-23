local T = NativeTarget

-- A model name is a display hint only. Even a traffic cone can carry an
-- explicit cash value without offering a pickup action.
local function category(name)
    if not name or name:find('_slod', 1, true) then return 'other' end
    if name:find('_till_', 1, true) then return 'till' end
    if name:find('_envelope_', 1, true) then return 'envelope' end
    if name:find('_cash_', 1, true) or name:find('_money_', 1, true) then return 'cash' end
    return 'other'
end

local function read(fn, entity, expected)
    if type(fn) ~= 'function' then return end
    local ok, value = pcall(fn, entity)
    if ok and type(value) == expected then return value end
end

-- Only inspect the object under the crosshair. This native reads the
-- override on that object, not the player's wallet or a random payout.
function T.describeCash(_, info)
    info.cash = nil
    local e = info.entity
    if info.kind ~= 'prop' or not e or e == 0 or not DoesEntityExist(e) or not IsEntityAnObject(e) then return end
    local model = GetEntityModel(e)
    if not model or model == 0 or (info.key and info.key ~= ('0x%016X'):format(model)) then return end

    local data = {kind=category(info.model), status='unavailable'}
    local raw = read(N_0xfaee8de190fd4a1a, e, 'number')
    if raw and math.tointeger(raw) and raw >= -2147483648 and raw <= 2147483647 then
        data.raw = raw
        if raw > 0 then
            data.status, data.amount = 'set', raw
        elseif raw == -1 then
            data.status = 'unset'
        elseif raw == 0 then
            -- Build 1794606036 also returns zero on a failed dynamic entity
            -- lookup. A positive physics check confirms that lookup.
            if read(DoesEntityHavePhysics, e, 'boolean') then
                data.status, data.amount = 'zero', 0
            else
                data.status = 'unknown_zero'
            end
        end
    end
    if data.kind ~= 'other' or data.amount ~= nil then
        data.looted = read(IsEntityFullyLooted, e, 'boolean')
    end
    if DoesEntityExist(e) and GetEntityModel(e) == model then info.cash = data end
end
