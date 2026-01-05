-- Cogine add-on entry point, loaded after lib/ and etc/ files.

-- Initialize the frame used to dispatch commands queued on game events
_Cogine_InitTriggerListener()

-- Register the /cogine slash command; empty input behaves like help
_G["SLASH_COGINE1"] = "/cogine"

SlashCmdList["COGINE"] = function(str)
    local trimmed = type(str) == "string" and string.match(str, "^%s*(.-)%s*$") or ""
    if trimmed == "" then
        str = "help"
    else
        str = trimmed
    end

    Cogine_ExecuteString(str)
end

-- Frame that initializes the default logger from saved per-character settings
local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")

frame:SetScript("OnEvent", function(self, _, isInitialLogin, isReloadingUi)
    if isInitialLogin or isReloadingUi then
        self:UnregisterEvent("PLAYER_ENTERING_WORLD")

        local logger = Cogine_CreateLogger(Cogine_GetConfig("logLevel", 3))
        Cogine_SetDefaultLogger(logger)
    end
end)
