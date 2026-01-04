-- Registered event handlers in registration order, keyed by event name
local registeredEvents = {}

-- Register a handler for an event unless the same function is already registered
Cogine_RegisterEvent = function(event, handler)
    local handlers = registeredEvents[event]

    if not handlers then
        handlers = {}
        registeredEvents[event] = handlers
    end

    for _, existing in ipairs(handlers) do
        if existing == handler then
            return
        end
    end

    table.insert(handlers, handler)
end

-- Remove a previously registered handler from an event
Cogine_UnregisterEvent = function(event, handler)
    local handlers = registeredEvents[event]

    if not handlers then
        return
    end

    for index, existing in ipairs(handlers) do
        if existing == handler then
            table.remove(handlers, index)
            return
        end
    end
end

-- Raise an event to handlers in order, returning false if any handler returns false
Cogine_RaiseEvent = function(event, ...)
    local handlers = registeredEvents[event]

    if not handlers or #handlers == 0 then
        return true
    end

    -- Iterate over a snapshot so changes during callbacks do not skip handlers
    local snapshot = {}

    for i = 1, #handlers do
        snapshot[i] = handlers[i]
    end

    for _, handler in ipairs(snapshot) do
        if handler(...) == false then
            return false
        end
    end

    return true
end
