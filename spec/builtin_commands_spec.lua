describe("etc/commands.lua", function()
    local lines
    local originalPrint
    local originalMetadata

    local function printedText()
        return table.concat(lines, "\n")
    end

    before_each(function()
        _G.CogineConfig = nil
        originalPrint = _G.print
        originalMetadata = _G.GetAddOnMetadata
        lines = {}

        _G.print = function(text)
            lines[#lines + 1] = text
        end
        _G.GetAddOnMetadata = function(name, field)
            if name == "Cogine" and field == "Version" then
                return "1.2.3-test"
            end
            return nil
        end

        assert(loadfile("lib/error.lua"))()
        assert(loadfile("lib/config.lua"))()
        assert(loadfile("lib/event.lua"))()
        assert(loadfile("lib/logging.lua"))()
        assert(loadfile("lib/expression.lua"))()
        assert(loadfile("lib/command.lua"))()
        assert(loadfile("etc/events.lua"))()
        assert(loadfile("etc/commands.lua"))()
    end)

    after_each(function()
        _G.print = originalPrint
        _G.GetAddOnMetadata = originalMetadata
        _G.CogineConfig = nil
    end)

    it("should print version and sorted commands in help, including extensions.", function()
        Cogine_RegisterCommand("zzz extra", "Extra command", function() end)
        Cogine_RegisterCommand("aaa early", "Early command", function() end)

        Cogine_ExecuteString("help")

        assert.is_truthy(string.find(lines[1], "Cogine version: 1.2.3-test", 1, true))

        local names = {}
        for i = 2, #lines do
            local name = string.match(lines[i], "%[INFO%]: ([^:]+): ")
            names[#names + 1] = name
        end

        local sorted = {}
        for i, name in ipairs(names) do sorted[i] = name end
        table.sort(sorted)
        assert.same(sorted, names)
        assert.equals(6, #names)
        assert.equals("aaa early", names[1])
        assert.equals("zzz extra", names[6])
    end)

    it("should fall back to unknown version when metadata is unavailable.", function()
        _G.GetAddOnMetadata = nil
        Cogine_ExecuteString("help")
        assert.is_truthy(string.find(lines[1], "Cogine version: unknown", 1, true))
    end)

    it("should list config subcommands sorted via the parent config command.", function()
        Cogine_RegisterCommand("config reset", "Reset config", function() end)
        Cogine_RegisterCommand("unrelated", "Not a subcommand", function() end)

        Cogine_ExecuteString("config")
        local text = printedText()

        assert.is_truthy(string.find(text, "config get: Get configuration value by key", 1, true))
        assert.is_truthy(string.find(text, "config reset: Reset config", 1, true))
        assert.is_truthy(string.find(text, "config set: Set configuration value by key", 1, true))
        assert.is_falsy(string.find(text, "unrelated:", 1, true))
    end)

    it("should warn and preserve last error when config get key is missing.", function()
        Cogine_ExecuteString("config get")
        assert.equals(1, #lines)
        assert.is_truthy(string.find(lines[1], "[WARNING]", 1, true))
        assert.is_truthy(string.find(lines[1], "Missing required argument 'key'.", 1, true))
        assert.is_nil(Cogine_GetLastError())
    end)

    it("should report an error log when config get key is unassigned.", function()
        Cogine_ExecuteString("config get key=never_set")
        assert.equals(1, #lines)
        assert.is_truthy(string.find(lines[1], "[ERROR]", 1, true))
        assert.is_truthy(string.find(lines[1], "never_set", 1, true))
        assert.is_nil(Cogine_GetLastError())
    end)

    it("should store and read back strings, numbers, booleans and false.", function()
        Cogine_ExecuteString("config set key=greeting value='hi there'")
        Cogine_ExecuteString("config set key=count value=5")
        Cogine_ExecuteString("config set key=flag value=false")

        assert.equals("hi there", Cogine_GetConfig("greeting"))
        assert.equals(5, Cogine_GetConfig("count"))
        assert.is_false(Cogine_GetConfig("flag"))

        lines = {}
        Cogine_ExecuteString("config get key=flag")
        assert.equals(1, #lines)
        assert.is_truthy(string.find(lines[1], "flag = false", 1, true))
        assert.is_falsy(string.find(lines[1], "[ERROR]", 1, true))
    end)

    it("should warn without writing when config set key is missing.", function()
        Cogine_ExecuteString("config set value=orphan")

        assert.equals(1, #lines)
        assert.is_truthy(string.find(lines[1], "[WARNING]", 1, true))
        assert.is_nil(next(_G.CogineConfig))
    end)
end)
