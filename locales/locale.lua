-- All standalone messages, shortcuts and UI labels are in locales/en.lua.
Locales = {}

function LocaleTable(key)
    local value = Locales.en
    for part in key:gmatch('[^.]+') do
        if type(value) ~= 'table' then return end
        value = value[part]
    end
    return value
end

function Locale(key, ...)
    local value = LocaleTable(key)
    if type(value) ~= 'string' then return '[' .. key .. ']' end
    if select('#', ...) == 0 then return value end
    return string.format(value, ...)
end
