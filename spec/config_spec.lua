describe("lib/config.lua", function()
    before_each(function()
        _G.CogineConfig = nil
        assert(loadfile("lib/config.lua"))()
    end)

    after_each(function()
        _G.CogineConfig = nil
    end)

    it("should initialize CogineConfig when absent and keep an existing table.", function()
        assert.is_table(_G.CogineConfig)

        _G.CogineConfig = { existing = "preserved" }
        assert(loadfile("lib/config.lua"))()
        assert.equals("preserved", Cogine_GetConfig("existing"))
    end)

    it("should return default only when a key has never been assigned.", function()
        assert.is_nil(Cogine_GetConfig("theme"))
        assert.equals("default-theme", Cogine_GetConfig("theme", "default-theme"))

        Cogine_SetConfig("theme", "dark")
        assert.equals("dark", Cogine_GetConfig("theme", "default-theme"))
    end)

    it("should preserve stored false instead of returning default.", function()
        Cogine_SetConfig("enabled", false)
        assert.is_false(Cogine_GetConfig("enabled", true))
    end)

    it("should delete keys assigned to nil and return default afterwards.", function()
        Cogine_SetConfig("scale", 1.5)
        assert.equals(1.5, Cogine_GetConfig("scale", 1))

        Cogine_SetConfig("scale", nil)
        assert.is_nil(_G.CogineConfig["scale"])
        assert.equals(1, Cogine_GetConfig("scale", 1))
    end)

    it("should store and read numeric logLevel values.", function()
        assert.equals(3, Cogine_GetConfig("logLevel", 3))
        Cogine_SetConfig("logLevel", 4)
        assert.equals(4, Cogine_GetConfig("logLevel", 3))
    end)
end)
