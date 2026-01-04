describe("lib/error.lua", function()
    before_each(function()
        assert(loadfile("lib/error.lua"))()
    end)

    it("should return nil before any error has been recorded.", function()
        assert.is_nil(Cogine_GetLastError())
    end)

    it("should store a plain message and overwrite the previous one.", function()
        Cogine_SetLastError("first failure")
        assert.equals("first failure", Cogine_GetLastError())

        Cogine_SetLastError("second failure")
        assert.equals("second failure", Cogine_GetLastError())
    end)

    it("should format messages with arguments.", function()
        Cogine_SetLastError("Command '%s' failed with code %d", "open", 7)
        assert.equals("Command 'open' failed with code 7", Cogine_GetLastError())
    end)

    it("should fall back to the original message when formatting fails.", function()
        Cogine_SetLastError("Invalid value %d for key", {})
        assert.equals("Invalid value %d for key", Cogine_GetLastError())

        Cogine_SetLastError("Mismatch %d %d", 1)
        assert.equals("Mismatch %d %d", Cogine_GetLastError())
    end)

    it("should always store strings for non-string inputs.", function()
        Cogine_SetLastError(42)
        assert.equals("42", Cogine_GetLastError())

        Cogine_SetLastError(false)
        assert.equals("false", Cogine_GetLastError())

        local tbl = { code = 1 }
        Cogine_SetLastError(tbl, "extra")
        assert.equals("string", type(Cogine_GetLastError()))
        assert.equals(tostring(tbl), Cogine_GetLastError())
    end)
end)
