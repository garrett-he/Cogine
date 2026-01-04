-- Last error message recorded by the framework
local lastError

-- Return the last recorded error message
Cogine_GetLastError = function()
    return lastError
end

-- Format and record the last error message, always storing a string
Cogine_SetLastError = function(msg, ...)
    if select("#", ...) > 0 then
        local ok, formatted = pcall(string.format, msg, ...)
        msg = ok and formatted or tostring(msg)
    end

    lastError = tostring(msg)
end
