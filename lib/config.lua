-- Per-character saved variables table, loaded by the client before this file runs
if not CogineConfig then
    CogineConfig = {}
end

-- Return a configuration value or the default when the key has never been assigned
Cogine_GetConfig = function(key, default)
    local value = CogineConfig[key]

    if value == nil then
        return default
    end

    return value
end

-- Store a configuration value; assigning nil removes the key
Cogine_SetConfig = function(key, value)
    CogineConfig[key] = value
end
