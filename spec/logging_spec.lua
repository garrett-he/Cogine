describe("lib/logging.lua", function()
    local lines
    local originalPrint
    local freshDefault

    before_each(function()
        assert(loadfile("lib/logging.lua"))()
        freshDefault = Cogine_GetDefaultLogger()
        lines = {}
        originalPrint = _G.print
        _G.print = function(text)
            lines[#lines + 1] = text
        end
    end)

    after_each(function()
        _G.print = originalPrint
        Cogine_SetDefaultLogger(freshDefault)
    end)

    it("should have a default logger at info level 3 before login.", function()
        assert.is_not_nil(freshDefault)
        assert.equals(3, freshDefault.level)

        Cogine_PrintInfo("ready")
        Cogine_PrintDebug("hidden")

        assert.same({ "|cffffffff[Cogine][INFO]: ready|r" }, lines)
    end)

    it("should print four levels with their labels and colors.", function()
        Cogine_SetDefaultLogger(Cogine_CreateLogger(4))
        Cogine_PrintError("boom")
        Cogine_PrintWarning("careful")
        Cogine_PrintInfo("hello")
        Cogine_PrintDebug("trace")

        assert.same({
            "|cffff0000[Cogine][ERROR]: boom|r",
            "|cffff9900[Cogine][WARNING]: careful|r",
            "|cffffffff[Cogine][INFO]: hello|r",
            "|cff00ffff[Cogine][DEBUG]: trace|r"
        }, lines)
    end)

    it("should filter messages above the configured logger level.", function()
        local logger = Cogine_CreateLogger(2)
        logger:Error("e1")
        logger:Warning("w1")
        logger:Info("i1")
        logger:Debug("d1")

        assert.same({
            "|cffff0000[Cogine][ERROR]: e1|r",
            "|cffff9900[Cogine][WARNING]: w1|r"
        }, lines)
    end)

    it("should fall back to original text when formatting fails.", function()
        Cogine_PrintInfo("value %d is not a number", {})
        Cogine_PrintWarning("mismatch %d %d", 1)
        Cogine_PrintInfo(100, "extra")

        assert.same({
            "|cffffffff[Cogine][INFO]: value %d is not a number|r",
            "|cffff9900[Cogine][WARNING]: mismatch %d %d|r",
            "|cffffffff[Cogine][INFO]: 100|r"
        }, lines)
    end)

    it("should not interpret format placeholders when no arguments are given.", function()
        Cogine_PrintInfo("100% ready")
        assert.same({ "|cffffffff[Cogine][INFO]: 100% ready|r" }, lines)
    end)

    it("should keep logger instances independent and reject invalid levels.", function()
        local low = Cogine_CreateLogger(1)
        local high = Cogine_CreateLogger(4)
        local invalid = Cogine_CreateLogger(99)

        assert.equals(3, invalid.level)

        low:Info("filtered")
        high:Info("independent info")

        assert.equals(1, low.level)
        assert.equals(4, high.level)
        assert.same({ "|cffffffff[Cogine][INFO]: independent info|r" }, lines)
    end)

    it("should route convenience functions to a replaced default logger.", function()
        local custom = Cogine_CreateLogger(1)
        Cogine_SetDefaultLogger(custom)
        assert.equals(custom, Cogine_GetDefaultLogger())

        Cogine_PrintDebug("filtered by custom")
        Cogine_PrintError("error by custom")

        assert.same({ "|cffff0000[Cogine][ERROR]: error by custom|r" }, lines)

        Cogine_SetDefaultLogger(freshDefault)
        assert.equals(freshDefault, Cogine_GetDefaultLogger())
    end)
end)
