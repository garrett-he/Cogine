-- Log and record errors raised through COGINE_ERROR
Cogine_RegisterEvent("COGINE_ERROR", function(text, ...)
    Cogine_PrintError(text, ...)
    Cogine_SetLastError(text, ...)
    return true
end)

-- Evaluate the command 'if' condition and veto command execution on failure
Cogine_RegisterEvent("COGINE_COMMAND_EXECUTE", function(_, args)
    local condition = args["if"]

    if condition == nil then
        return true
    end
    if type(condition) == "boolean" then
        return condition
    end
    if type(condition) ~= "string" then
        Cogine_PrintWarning("Invalid 'if' condition type: %s", type(condition))
        return false
    end

    local ok, result = _Cogine_Evaluate(condition)
    if not ok then
        Cogine_PrintWarning("Invalid condition expression '%s': %s", tostring(condition), tostring(result))
        return false
    end

    return result and true or false
end)
