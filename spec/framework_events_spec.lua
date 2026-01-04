describe("etc/events.lua", function()
    local lines
    local originalPrint

    before_each(function()
        _G.CogineConfig = nil
        -- Reload modules in toc order to reset bus state and built-in listeners
        assert(loadfile("lib/error.lua"))()
        assert(loadfile("lib/config.lua"))()
        assert(loadfile("lib/event.lua"))()
        assert(loadfile("lib/logging.lua"))()
        assert(loadfile("lib/expression.lua"))()
        assert(loadfile("etc/events.lua"))()

        lines = {}
        originalPrint = _G.print
        _G.print = function(text)
            lines[#lines + 1] = text
        end
    end)

    after_each(function()
        _G.print = originalPrint
        _G.CogineConfig = nil
    end)

    it("should log and store formatted text on COGINE_ERROR.", function()
        assert.is_true(Cogine_RaiseEvent("COGINE_ERROR", "bad %s", "input"))
        assert.equals("bad input", Cogine_GetLastError())
        assert.equals(1, #lines)
        assert.is_truthy(string.find(lines[1], "[Cogine][ERROR]", 1, true))
        assert.is_truthy(string.find(lines[1], "bad input", 1, true))
    end)

    it("should safely handle formatting errors through COGINE_ERROR.", function()
        assert.is_true(Cogine_RaiseEvent("COGINE_ERROR", "code %d", {}))
        assert.equals("code %d", Cogine_GetLastError())
        assert.equals(1, #lines)
    end)

    it("should allow commands without an if condition or with if=true.", function()
        local spec = { help = "test", handler = function() end }
        assert.is_true(Cogine_RaiseEvent("COGINE_COMMAND_EXECUTE", "x", {}, spec))
        assert.is_true(Cogine_RaiseEvent("COGINE_COMMAND_EXECUTE", "x", { ["if"] = true }, spec))
    end)

    it("should veto commands when if=false or the expression is falsy.", function()
        assert.is_false(Cogine_RaiseEvent("COGINE_COMMAND_EXECUTE", "x", { ["if"] = false }, {}))
        assert.is_false(Cogine_RaiseEvent("COGINE_COMMAND_EXECUTE", "x", { ["if"] = "1 + 1 == 3" }, {}))
        assert.is_true(Cogine_RaiseEvent("COGINE_COMMAND_EXECUTE", "x", { ["if"] = "1 + 2 * 3 == 7" }, {}))
        assert.is_true(Cogine_RaiseEvent("COGINE_COMMAND_EXECUTE", "x", { ["if"] = "0" }, {}))
    end)

    it("should warn and veto invalid expressions without throwing.", function()
        assert.is_false(Cogine_RaiseEvent("COGINE_COMMAND_EXECUTE", "x", { ["if"] = "unknownFn(" }, {}))
        assert.is_true(#lines > 0)
        assert.is_truthy(string.find(lines[1], "[Cogine][WARNING]", 1, true))
        assert.is_truthy(string.find(lines[1], "Invalid condition expression", 1, true))
    end)

    it("should warn and veto non-string non-boolean if conditions.", function()
        assert.is_false(Cogine_RaiseEvent("COGINE_COMMAND_EXECUTE", "x", { ["if"] = 123 }, {}))
        assert.equals(1, #lines)
        assert.is_truthy(string.find(lines[1], "Invalid 'if' condition type: number", 1, true))
    end)
end)
