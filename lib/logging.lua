-- Shared default logger used by convenience print functions
local defaultLogger

-- Logger class printing formatted, color-coded messages
local Logger = { level = 3 }
Logger.__index = Logger

-- Colors and labels for each log level
local LOG_LEVELS = {
    [1] = { name = "ERROR", color = "ffff0000" },
    [2] = { name = "WARNING", color = "ffff9900" },
    [3] = { name = "INFO", color = "ffffffff" },
    [4] = { name = "DEBUG", color = "ff00ffff" },
}

-- Print a formatted message when its level is enabled
function Logger:PrintMessage(level, text, ...)
    if level > self.level then
        return
    end

    local entry = LOG_LEVELS[level]
    local message

    if select("#", ...) > 0 then
        local ok, formatted = pcall(string.format, text, ...)
        message = ok and formatted or tostring(text)
    else
        message = text
    end

    if type(message) ~= "string" then
        message = tostring(message)
    end

    print(string.format("|c%s[Cogine][%s]: %s|r", entry.color, entry.name, message))
end

-- Print an error level message
function Logger:Error(text, ...)
    self:PrintMessage(1, text, ...)
end

-- Print a warning level message
function Logger:Warning(text, ...)
    self:PrintMessage(2, text, ...)
end

-- Print an info level message
function Logger:Info(text, ...)
    self:PrintMessage(3, text, ...)
end

-- Print a debug level message
function Logger:Debug(text, ...)
    self:PrintMessage(4, text, ...)
end

-- Create a new logger instance with the given level (default 3)
Cogine_CreateLogger = function(level)
    if type(level) ~= "number" or not LOG_LEVELS[level] then
        level = 3
    end

    return setmetatable({ level = level }, Logger)
end

-- Return the shared default logger
Cogine_GetDefaultLogger = function()
    return defaultLogger
end

-- Replace the shared default logger with another logger instance
Cogine_SetDefaultLogger = function(logger)
    if getmetatable(logger) == Logger then
        defaultLogger = logger
    end
end

-- Print through the default logger at error level
Cogine_PrintError = function(text, ...)
    defaultLogger:Error(text, ...)
end

-- Print through the default logger at warning level
Cogine_PrintWarning = function(text, ...)
    defaultLogger:Warning(text, ...)
end

-- Print through the default logger at info level
Cogine_PrintInfo = function(text, ...)
    defaultLogger:Info(text, ...)
end

-- Print through the default logger at debug level
Cogine_PrintDebug = function(text, ...)
    defaultLogger:Debug(text, ...)
end

-- Create the default logger immediately so it is available before login
defaultLogger = Cogine_CreateLogger(3)
