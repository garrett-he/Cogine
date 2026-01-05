-- List every registered command with its help text
Cogine_RegisterCommand("help", "Show registered commands", function()
    local version = "unknown"

    if GetAddOnMetadata then
        version = GetAddOnMetadata("Cogine", "Version") or version
    end

    Cogine_PrintInfo("Cogine version: %s", tostring(version))

    local all = Cogine_GetAllRegisteredCommands()
    local names = {}

    for name in pairs(all) do
        names[#names + 1] = name
    end
    table.sort(names)

    for _, name in ipairs(names) do
        Cogine_PrintInfo("%s: %s", name, tostring(all[name].help))
    end
end)

-- Print configuration subcommands
Cogine_RegisterCommand("config", "Show configuration subcommands", function()
    Cogine_PrintInfo("Cogine configuration subcommands:")

    local all = Cogine_GetAllRegisteredCommands()
    local names = {}

    for name in pairs(all) do
        if string.sub(name, 1, 7) == "config " then
            names[#names + 1] = name
        end
    end
    table.sort(names)

    for _, name in ipairs(names) do
        Cogine_PrintInfo("%s: %s", name, tostring(all[name].help))
    end
end)

-- Print a configuration value by key
Cogine_RegisterCommand("config get", "Get configuration value by key", function(args)
    local key = args["key"]

    if key == nil then
        Cogine_PrintWarning("Missing required argument 'key'.")
        return
    end

    local value = Cogine_GetConfig(key)

    if value == nil then
        Cogine_PrintError("Configuration with key '%s' not assigned yet.", key)
        return
    end

    Cogine_PrintInfo("Configuration: %s = %s", tostring(key), tostring(value))
end)

-- Store a configuration value by key
Cogine_RegisterCommand("config set", "Set configuration value by key", function(args)
    if args["key"] == nil then
        Cogine_PrintWarning("Missing required argument 'key'.")
        return
    end

    Cogine_SetConfig(args["key"], args["value"])
end)
