describe("integration", function()
    local savedGlobals = {}
    local watchedGlobals = {
        "CreateFrame", "SlashCmdList", "SLASH_COGINE1", "GetAddOnMetadata",
        "UnitClass", "UnitName", "print", "CogineConfig"
    }

    local lines
    local createdFrames

    local function newMockFrame()
        local frame = { events = {}, scripts = {} }

        frame.RegisterEvent = function(self, event)
            self.events[event] = true
        end

        frame.UnregisterEvent = function(self, event)
            self.events[event] = nil
        end

        frame.SetScript = function(self, name, handler)
            self.scripts[name] = handler
        end

        return frame
    end

    local function fireFrame(frame, event, ...)
        assert.is_not_nil(frame.scripts["OnEvent"])
        frame.scripts["OnEvent"](frame, event, ...)
    end

    local function findFrameWithEvent(event)
        for _, frame in ipairs(createdFrames) do
            if frame.events[event] then
                return frame
            end
        end
        return nil
    end

    local function loadAddonFromToc()
        local file = assert(io.open("Cogine.toc", "r"))
        local files = {}

        for line in file:lines() do
            local trimmed = line:match("^%s*(.-)%s*$")
            if trimmed ~= "" and trimmed:sub(1, 1) ~= "#" then
                files[#files + 1] = (trimmed:gsub("\\", "/"))
            end
        end
        file:close()

        assert.is_true(#files > 1)
        for _, path in ipairs(files) do
            assert(loadfile(path))()
        end
    end

    before_each(function()
        for _, key in ipairs(watchedGlobals) do
            savedGlobals[key] = _G[key]
        end

        lines = {}
        createdFrames = {}
        _G.CogineConfig = {}
        _G.print = function(text)
            lines[#lines + 1] = text
        end
        _G.CreateFrame = function()
            local frame = newMockFrame()
            createdFrames[#createdFrames + 1] = frame
            return frame
        end
        _G.SlashCmdList = {}
        _G.GetAddOnMetadata = function(name, field)
            if name == "Cogine" and field == "Version" then
                return "test-version"
            end
            return nil
        end
        _G.UnitClass = function() return "Warrior", "WARRIOR" end
        _G.UnitName = function() return "Tester" end

        loadAddonFromToc()
    end)

    after_each(function()
        for _, key in ipairs(watchedGlobals) do
            _G[key] = savedGlobals[key]
        end
    end)

    it("should route empty /cogine and /cogine help to the help listing.", function()
        assert.equals("/cogine", _G.SLASH_COGINE1)

        SlashCmdList["COGINE"]("")
        local firstText = table.concat(lines, "\n")
        assert.is_truthy(string.find(firstText, "Cogine version: test-version", 1, true))
        assert.is_truthy(string.find(firstText, "config get", 1, true))

        lines = {}
        SlashCmdList["COGINE"]("   ")
        assert.equals(firstText, table.concat(lines, "\n"))

        lines = {}
        SlashCmdList["COGINE"]("help")
        assert.equals(firstText, table.concat(lines, "\n"))
    end)

    it("should set and get config values through /cogine and initialize logLevel on entering world.", function()
        local defaultLogger = Cogine_GetDefaultLogger()
        Cogine_PrintDebug("before login debug")
        assert.equals(0, #lines)

        SlashCmdList["COGINE"]("config set key=logLevel value=4")
        assert.equals(4, _G.CogineConfig["logLevel"])

        local lifecycle = findFrameWithEvent("PLAYER_ENTERING_WORLD")
        assert.is_not_nil(lifecycle)
        fireFrame(lifecycle, "PLAYER_ENTERING_WORLD", true, true)

        assert.equals(4, Cogine_GetDefaultLogger().level)
        assert.is_nil(lifecycle.events["PLAYER_ENTERING_WORLD"])

        Cogine_PrintDebug("debug now visible")
        assert.is_truthy(string.find(lines[#lines], "debug now visible", 1, true))
        assert.is_true(Cogine_GetDefaultLogger() ~= defaultLogger)

        -- Once unregistered, a later non-login event must not reset a replaced logger
        local customLogger = Cogine_CreateLogger(1)
        Cogine_SetDefaultLogger(customLogger)
        fireFrame(lifecycle, "PLAYER_ENTERING_WORLD", false, false)
        assert.equals(customLogger, Cogine_GetDefaultLogger())

        -- Restore info-level logger for reading back config output
        Cogine_SetDefaultLogger(Cogine_CreateLogger(3))
        lines = {}
        SlashCmdList["COGINE"]("config get key=logLevel")
        assert.equals(1, #lines)
        assert.is_truthy(string.find(lines[1], "4", 1, true))
    end)

    it("should default logger level to 3 when logLevel is unset on entering world.", function()
        local lifecycle = findFrameWithEvent("PLAYER_ENTERING_WORLD")
        fireFrame(lifecycle, "PLAYER_ENTERING_WORLD", true, true)
        assert.equals(3, Cogine_GetDefaultLogger().level)
    end)

    it("should evaluate immediate and game-event command conditions end to end.", function()
        local executed = {}
        Cogine_RegisterCommand("mark", "Record a marker", function(args)
            executed[#executed + 1] = args.id
        end)

        Cogine_ExecuteString([[mark id=now if='UnitName("player") == "Tester"']])
        Cogine_ExecuteString([[mark id=blocked if='UnitName("player") == "Other"']])
        assert.same({ "now" }, executed)

        Cogine_ExecuteString([[mark id=cls on=MOCK_WORLD_EVENT if='UnitClass("player") == "Warrior"']])
        Cogine_ExecuteString("mark id=always on=MOCK_WORLD_EVENT")

        local triggerFrame
        for _, frame in ipairs(createdFrames) do
            if frame.events["MOCK_WORLD_EVENT"] then
                triggerFrame = frame
                break
            end
        end
        assert.is_not_nil(triggerFrame)
        assert.same({ "now" }, executed)

        fireFrame(triggerFrame, "MOCK_WORLD_EVENT")
        assert.same({ "now", "cls", "always" }, executed)

        _G.UnitClass = function() return "Mage", "MAGE" end
        fireFrame(triggerFrame, "MOCK_WORLD_EVENT")
        assert.same({ "now", "cls", "always", "always" }, executed)
    end)

    it("should report unknown and empty commands through COGINE_ERROR without throwing.", function()
        assert.has_no.errors(function()
            SlashCmdList["COGINE"]("totally-unknown key=1")
        end)
        assert.is_truthy(string.find(Cogine_GetLastError(), "Unknown command", 1, true))

        assert.has_no.errors(function()
            Cogine_ExecuteString("")
        end)
        assert.is_truthy(string.find(Cogine_GetLastError(), "empty command", 1, true))
    end)
end)
