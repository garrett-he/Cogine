-- Registered commands keyed by full command name
local registeredCommands = {}

-- Queued commands per subscribed game event
local commandTriggers = {}

-- Game events already registered on the trigger frame
local subscribedEvents = {}

-- Frame that receives subscribed game events for queued commands
local triggerListener

-- Forward declaration for command execution pipeline
local executeCommand

local trim = function(s)
    return string.match(s, "^%s*(.-)%s*$")
end

-- Convert a bare unquoted value into boolean, nil, number or string
local convertBareValue = function(raw)
    if raw == "true" then
        return true
    elseif raw == "false" then
        return false
    elseif raw == "nil" then
        return nil
    elseif string.match(raw, "^%-?%d+$") then
        return tonumber(raw)
    elseif string.match(raw, "^%-?%d+%.%d+$") or string.match(raw, "^%-?%.%d+$") then
        return tonumber(raw)
    end

    return raw
end

-- Parse key=value pairs sequentially in a single pass
local parseArgs = function(rest)
    local args = {}
    local pos = 1
    local len = #rest

    while pos <= len do
        local wsStart, wsEnd = string.find(rest, "^(%s+)", pos)
        if wsStart then
            pos = wsEnd + 1
        end

        if pos <= len then
            local kStart, kEnd, key = string.find(rest, "^([%w%-]+)=", pos)
            if not kStart then
                return nil, "Expected key=value argument near position " .. tostring(pos)
            end

            pos = kEnd + 1
            if pos > len then
                return nil, "Missing value for key '" .. key .. "'"
            end

            local value
            local quote = string.sub(rest, pos, pos)

            if quote == "'" or quote == '"' then
                local closePos = pos + 1
                while closePos <= len and string.sub(rest, closePos, closePos) ~= quote do
                    closePos = closePos + 1
                end
                if closePos > len then
                    return nil, "Unclosed quote for key '" .. key .. "'"
                end
                if closePos < len and not string.sub(rest, closePos + 1, closePos + 1):match("%s") then
                    return nil, "Unexpected characters after quoted value for key '" .. key .. "'"
                end

                value = string.sub(rest, pos + 1, closePos - 1)
                pos = closePos + 1
            else
                local nextSpace = string.find(rest, "%s", pos)
                local raw = nextSpace and string.sub(rest, pos, nextSpace - 1) or string.sub(rest, pos, len)

                if raw == "" or string.find(raw, "['\"]") then
                    return nil, "Invalid bare value for key '" .. key .. "'"
                end

                value = convertBareValue(raw)
                pos = nextSpace and nextSpace or (len + 1)
            end

            args[key] = value
        end
    end

    return args
end

-- Resolve the longest registered command name that prefixes trimmed input
local resolveCommand = function(trimmed)
    local names = {}

    for name in pairs(registeredCommands) do
        names[#names + 1] = name
    end

    table.sort(names, function(a, b)
        if #a ~= #b then
            return #a > #b
        end
        return a < b
    end)

    for _, name in ipairs(names) do
        local nlen = #name
        if string.sub(trimmed, 1, nlen) == name then
            local nextChar = string.sub(trimmed, nlen + 1, nlen + 1)
            if #trimmed == nlen or nextChar:match("%s") then
                local rest = trim(string.sub(trimmed, nlen + 1))
                return name, rest
            end
        end
    end

    return nil
end

-- Run a registered command through COGINE_COMMAND_EXECUTE and its handler
executeCommand = function(name, args, ...)
    local spec = registeredCommands[name]

    if not spec then
        Cogine_RaiseEvent("COGINE_ERROR", "Command '%s' is not registered.", name)
        return false
    end

    if Cogine_RaiseEvent("COGINE_COMMAND_EXECUTE", name, args, spec, ...) then
        local ok, err = pcall(spec.handler, args, ...)
        if not ok then
            Cogine_RaiseEvent("COGINE_ERROR", "Error executing command '%s': %s", name, tostring(err))
            return false
        end
        return true
    end

    return false
end

-- Create the trigger frame once to dispatch subscribed game events to queued commands
local initTriggerListener = function()
    if triggerListener then
        return triggerListener
    end

    local frame = CreateFrame("Frame")
    frame:SetScript("OnEvent", function(_, event, ...)
        local list = commandTriggers[event]

        if not list then
            return
        end

        local snapshot = {}
        for i = 1, #list do
            snapshot[i] = list[i]
        end

        for _, entry in ipairs(snapshot) do
            executeCommand(entry.name, entry.args, event, ...)
        end
    end)

    triggerListener = frame
    return frame
end

_Cogine_InitTriggerListener = initTriggerListener

-- Register a named command with help text and handler; duplicates are rejected
Cogine_RegisterCommand = function(name, help, handler)
    if type(name) ~= "string" or name == "" or trim(name) ~= name then
        Cogine_RaiseEvent("COGINE_ERROR", "Invalid command name for registration.")
        return
    end

    if type(handler) ~= "function" then
        Cogine_RaiseEvent("COGINE_ERROR", "Handler for command '%s' must be a function.", name)
        return
    end

    if registeredCommands[name] then
        Cogine_RaiseEvent("COGINE_ERROR", "Command '%s' already registered.", name)
        return
    end

    registeredCommands[name] = {
        help = help or "",
        handler = handler
    }
end

-- Remove a registered command by name
Cogine_UnregisterCommand = function(name)
    registeredCommands[name] = nil
end

-- Return a shallow copy of the command registry
Cogine_GetAllRegisteredCommands = function()
    local copy = {}
    for name, spec in pairs(registeredCommands) do
        copy[name] = spec
    end
    return copy
end

-- Parse and run a command string immediately or queue it on a game event via on=
Cogine_ExecuteString = function(str, ...)
    if type(str) ~= "string" then
        Cogine_RaiseEvent("COGINE_ERROR", "Command input must be a string.")
        return false
    end

    local trimmed = trim(str)
    if trimmed == "" then
        Cogine_RaiseEvent("COGINE_ERROR", "Cannot execute an empty command string.")
        return false
    end

    local name, rest = resolveCommand(trimmed)
    if not name then
        Cogine_RaiseEvent("COGINE_ERROR", "Unknown command: %s", trimmed)
        return false
    end

    local args, parseErr = parseArgs(rest)
    if not args then
        Cogine_RaiseEvent("COGINE_ERROR", "Failed to parse arguments for '%s': %s", name, tostring(parseErr))
        return false
    end

    local onEvent = args["on"]
    if onEvent ~= nil then
        if type(onEvent) ~= "string" or onEvent == "" then
            Cogine_RaiseEvent("COGINE_ERROR", "Invalid game event name for 'on' argument.")
            return false
        end

        args["on"] = nil
        local listener = initTriggerListener()

        if not subscribedEvents[onEvent] then
            local ok = pcall(function()
                listener:RegisterEvent(onEvent)
            end)

            if not ok then
                Cogine_RaiseEvent("COGINE_ERROR", "Unable to register game event '%s'.", onEvent)
                return false
            end

            subscribedEvents[onEvent] = true
        end

        if not commandTriggers[onEvent] then
            commandTriggers[onEvent] = {}
        end

        table.insert(commandTriggers[onEvent], { name = name, args = args })
        return true
    end

    return executeCommand(name, args, ...)
end
