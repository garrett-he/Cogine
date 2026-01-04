describe("lib/event.lua", function()
    before_each(function()
        assert(loadfile("lib/event.lua"))()
    end)

    it("should call handlers in registration order with all arguments.", function()
        local order = {}
        local received = {}

        Cogine_RegisterEvent("TEST_EVENT", function(...)
            order[#order + 1] = "first"
            received = { ... }
            assert.equals(3, select("#", ...))
        end)
        Cogine_RegisterEvent("TEST_EVENT", function(...)
            order[#order + 1] = "second"
            local secondArgs = { ... }
            assert.equals("alpha", secondArgs[1])
            assert.is_nil(secondArgs[2])
            assert.equals(3, secondArgs[3])
        end)

        assert.is_true(Cogine_RaiseEvent("TEST_EVENT", "alpha", nil, 3))
        assert.same({ "first", "second" }, order)
        assert.same({ "alpha", [3] = 3 }, received)
    end)

    it("should ignore duplicate registration of the same function.", function()
        local count = 0
        local function handler()
            count = count + 1
        end

        Cogine_RegisterEvent("DUP_EVENT", handler)
        Cogine_RegisterEvent("DUP_EVENT", handler)
        assert.is_true(Cogine_RaiseEvent("DUP_EVENT"))
        assert.equals(1, count)
    end)

    it("should remove only the specified handler on unregister.", function()
        local calls = {}
        local function a() calls[#calls + 1] = "a" end
        local function b() calls[#calls + 1] = "b" end

        Cogine_RegisterEvent("REM_EVENT", a)
        Cogine_RegisterEvent("REM_EVENT", b)
        Cogine_UnregisterEvent("REM_EVENT", a)
        Cogine_UnregisterEvent("REM_EVENT", function() end)
        Cogine_UnregisterEvent("MISSING_EVENT", a)

        assert.is_true(Cogine_RaiseEvent("REM_EVENT"))
        assert.same({ "b" }, calls)
    end)

    it("should skip remaining handlers and return false when a handler returns false.", function()
        local calls = {}

        Cogine_RegisterEvent("STOP_EVENT", function()
            calls[#calls + 1] = "one"
        end)
        Cogine_RegisterEvent("STOP_EVENT", function()
            calls[#calls + 1] = "two"
            return false
        end)
        Cogine_RegisterEvent("STOP_EVENT", function()
            calls[#calls + 1] = "three"
        end)

        assert.is_false(Cogine_RaiseEvent("STOP_EVENT"))
        assert.same({ "one", "two" }, calls)
    end)

    it("should return true when handlers return nil or no handlers exist.", function()
        Cogine_RegisterEvent("NIL_EVENT", function() return nil end)
        assert.is_true(Cogine_RaiseEvent("NIL_EVENT"))
        assert.is_true(Cogine_RaiseEvent("NO_HANDLERS"))
    end)

    it("should not skip handlers removed during dispatch (snapshot behavior).", function()
        local calls = {}
        local second
        local first = function()
            calls[#calls + 1] = "first"
            Cogine_UnregisterEvent("SNAP_EVENT", second)
        end
        second = function()
            calls[#calls + 1] = "second"
        end

        Cogine_RegisterEvent("SNAP_EVENT", first)
        Cogine_RegisterEvent("SNAP_EVENT", second)

        assert.is_true(Cogine_RaiseEvent("SNAP_EVENT"))
        assert.same({ "first", "second" }, calls)

        assert.is_true(Cogine_RaiseEvent("SNAP_EVENT"))
        assert.same({ "first", "second", "first" }, calls)
    end)

    it("should allow a handler to unregister itself during dispatch.", function()
        local calls = {}
        local first
        first = function()
            calls[#calls + 1] = "first"
            Cogine_UnregisterEvent("SELF_EVENT", first)
        end
        local second = function()
            calls[#calls + 1] = "second"
        end

        Cogine_RegisterEvent("SELF_EVENT", first)
        Cogine_RegisterEvent("SELF_EVENT", second)

        assert.is_true(Cogine_RaiseEvent("SELF_EVENT"))
        assert.is_true(Cogine_RaiseEvent("SELF_EVENT"))
        assert.same({ "first", "second", "second" }, calls)
    end)
end)
