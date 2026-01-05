describe("lib/command.lua", function()
    local originalCreateFrame
    local originalPrint
    local frames
    local triggerFrame

    local function newMockFrame()
        local frame = { events = {}, scripts = {} }

        frame.RegisterEvent = function(self, event)
            if event == "INVALID_EVENT_NAME" then
                error("Invalid event name", 2)
            end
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

    local function fireGameEvent(event, ...)
        assert(triggerFrame and triggerFrame.scripts["OnEvent"], "Trigger frame not initialized")
        triggerFrame.scripts["OnEvent"](triggerFrame, event, ...)
    end

    before_each(function()
        originalCreateFrame = _G.CreateFrame
        originalPrint = _G.print
        _G.CogineConfig = nil
        _G.__cogineLevel = nil
        frames = {}

        _G.CreateFrame = function()
            local f = newMockFrame()
            frames[#frames + 1] = f
            return f
        end
        _G.print = function() end

        assert(loadfile("lib/error.lua"))()
        assert(loadfile("lib/config.lua"))()
        assert(loadfile("lib/event.lua"))()
        assert(loadfile("lib/logging.lua"))()
        assert(loadfile("lib/expression.lua"))()
        assert(loadfile("lib/command.lua"))()
        assert(loadfile("etc/events.lua"))()

        _Cogine_InitTriggerListener()
        triggerFrame = frames[1]
    end)

    after_each(function()
        _G.CreateFrame = originalCreateFrame
        _G.print = originalPrint
        _G.CogineConfig = nil
        _G.__cogineLevel = nil
    end)

    it("should register, inspect and unregister commands with a safe registry view.", function()
        local function handler() end
        Cogine_RegisterCommand("alpha", "first command", handler)

        local all = Cogine_GetAllRegisteredCommands()
        assert.equals("first command", all["alpha"].help)
        assert.equals(handler, all["alpha"].handler)

        all["injected"] = { help = "bad" }
        assert.is_nil(Cogine_GetAllRegisteredCommands()["injected"])

        Cogine_UnregisterCommand("alpha")
        Cogine_UnregisterCommand("missing")
        assert.is_nil(Cogine_GetAllRegisteredCommands()["alpha"])
    end)

    it("should reject duplicate command names without overwriting.", function()
        local firstCalls, secondCalls = 0, 0
        Cogine_RegisterCommand("dup", "first", function() firstCalls = firstCalls + 1 end)
        Cogine_RegisterCommand("dup", "second", function() secondCalls = secondCalls + 1 end)

        Cogine_ExecuteString("dup")
        assert.equals(1, firstCalls)
        assert.equals(0, secondCalls)
        assert.is_truthy(string.find(Cogine_GetLastError(), "already registered", 1, true))
        assert.equals("first", Cogine_GetAllRegisteredCommands()["dup"].help)
    end)

    it("should report empty and unregistered commands via COGINE_ERROR without throwing.", function()
        assert.has_no.errors(function()
            Cogine_ExecuteString("")
            Cogine_ExecuteString("   ")
            assert.is_not_nil(Cogine_GetLastError())

            Cogine_SetLastError("")
            Cogine_ExecuteString("not-registered a=1")
        end)
        assert.is_truthy(string.find(Cogine_GetLastError(), "Unknown command", 1, true))
    end)

    it("should resolve longest command names with word boundaries and no parent required.", function()
        local hits = {}
        Cogine_RegisterCommand("config get", "nested", function(args) hits[#hits + 1] = "get:" .. args.key end)

        Cogine_ExecuteString("config get key=x")
        assert.same({ "get:x" }, hits)

        -- Unregistered prefix siblings must not match "config get"
        Cogine_ExecuteString("config getall key=y")
        assert.same({ "get:x" }, hits)

        Cogine_RegisterCommand("config", "parent", function() hits[#hits + 1] = "parent" end)
        Cogine_ExecuteString("config get key=z")
        Cogine_ExecuteString("config key=w")
        assert.same({ "get:x", "get:z", "parent" }, hits)
    end)

    it("should parse quoted and bare arguments with type conversion in a single pass.", function()
        local captured
        Cogine_RegisterCommand("inspect", "inspect args", function(args) captured = args end)

        Cogine_ExecuteString([[inspect s1='hello world' s2="a b=c" empty="" qstr="true" ]]
            .. [[b1=true b2=false n=nil pos=12 neg=-7 dec=3.14 negdec=-0.5 dot=.5 str=hello-z42 h-2=v2]])

        assert.equals("hello world", captured.s1)
        assert.equals("a b=c", captured.s2)
        assert.equals("", captured.empty)
        assert.equals("true", captured.qstr)
        assert.equals("string", type(captured.qstr))
        assert.is_true(captured.b1)
        assert.is_false(captured.b2)
        assert.is_nil(captured.n)
        assert.equals(12, captured.pos)
        assert.equals(-7, captured.neg)
        assert.equals(3.14, captured.dec)
        assert.equals(-0.5, captured.negdec)
        assert.equals(0.5, captured.dot)
        assert.equals("hello-z42", captured.str)
        assert.equals("v2", captured["h-2"])
    end)

    it("should abort on malformed arguments and report through COGINE_ERROR.", function()
        local calls = 0
        Cogine_RegisterCommand("strict", "strict", function() calls = calls + 1 end)

        Cogine_ExecuteString('strict key="unclosed')
        assert.is_truthy(string.find(Cogine_GetLastError(), "Unclosed quote", 1, true))

        Cogine_ExecuteString("strict noequals")
        assert.is_truthy(string.find(Cogine_GetLastError(), "Expected key=value", 1, true))

        assert.equals(0, calls)
    end)

    it("should forward extra execution arguments to the handler.", function()
        local extra1, extra2
        Cogine_RegisterCommand("ctx", "ctx", function(_, a, b) extra1, extra2 = a, b end)
        Cogine_ExecuteString("ctx", "unit", 99)
        assert.equals("unit", extra1)
        assert.equals(99, extra2)
    end)

    it("should queue on=<EVENT> commands and run them in order on every event occurrence.", function()
        local runs = {}
        Cogine_RegisterCommand("notify", "notify", function(args)
            runs[#runs + 1] = args.tag
        end)

        Cogine_ExecuteString("notify tag=first on=PLAYER_ENTERING_WORLD")
        Cogine_ExecuteString("notify tag=second on=PLAYER_ENTERING_WORLD")

        assert.same({}, runs)
        assert.is_true(triggerFrame.events["PLAYER_ENTERING_WORLD"])

        fireGameEvent("OTHER_EVENT")
        assert.same({}, runs)

        fireGameEvent("PLAYER_ENTERING_WORLD")
        assert.same({ "first", "second" }, runs)

        fireGameEvent("PLAYER_ENTERING_WORLD")
        assert.same({ "first", "second", "first", "second" }, runs)
    end)

    it("should evaluate if conditions at game event trigger time.", function()
        local runs = 0
        local receivedEvent
        Cogine_RegisterCommand("gated", "gated", function(_, eventName)
            runs = runs + 1
            receivedEvent = eventName
        end)

        _G.__cogineLevel = 5
        Cogine_ExecuteString([[gated on=PLAYER_REGEN_ENABLED if="__cogineLevel >= 10"]])
        assert.equals(0, runs)

        fireGameEvent("PLAYER_REGEN_ENABLED")
        assert.equals(0, runs)

        _G.__cogineLevel = 20
        fireGameEvent("PLAYER_REGEN_ENABLED")
        assert.equals(1, runs)
        assert.equals("PLAYER_REGEN_ENABLED", receivedEvent)

        -- Bare unquoted expressions without spaces also work; both queued tasks now run
        Cogine_ExecuteString('gated on=PLAYER_REGEN_ENABLED if=__cogineLevel>=10')
        fireGameEvent("PLAYER_REGEN_ENABLED")
        assert.equals(3, runs)
    end)

    it("should reject invalid game event names without throwing.", function()
        local runs = 0
        Cogine_RegisterCommand("watch", "watch", function() runs = runs + 1 end)

        assert.has_no.errors(function()
            Cogine_ExecuteString("watch on=INVALID_EVENT_NAME")
        end)
        assert.is_truthy(string.find(Cogine_GetLastError(), "INVALID_EVENT_NAME", 1, true))
        assert.equals(0, runs)
        assert.is_nil(triggerFrame.events["INVALID_EVENT_NAME"])
    end)

    it("should catch handler errors and report them through COGINE_ERROR.", function()
        Cogine_RegisterCommand("crash", "crash", function()
            error("boom inside handler")
        end)

        assert.has_no.errors(function()
            Cogine_ExecuteString("crash")
        end)
        assert.is_truthy(string.find(Cogine_GetLastError(), "boom inside handler", 1, true))
    end)
end)
