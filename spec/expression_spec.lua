describe("lib/expression.lua", function()
    before_each(function()
        assert(loadfile("lib/expression.lua"))()
    end)

    local function evalOk(expr, env)
        local ok, value = _Cogine_Evaluate(expr, env)
        assert.is_true(ok, "Expected expression to succeed, got error: " .. tostring(value))
        return value
    end

    local function evalFail(expr, env)
        local ok, err = _Cogine_Evaluate(expr, env)
        assert.is_false(ok, "Expected expression to fail: " .. tostring(expr))
        assert.equals("string", type(err))
        assert.is_true(#err > 0)
    end

    it("should reject non-string sources and non-table env.", function()
        evalFail(nil)
        evalFail(42)
        evalFail(true)
        assert.is_false((_Cogine_Evaluate("true", 123)))
    end)

    it("should evaluate literals and preserve quoted strings.", function()
        assert.equals(123, evalOk("123"))
        assert.equals(3.25, evalOk("3.25"))
        assert.equals(0.5, evalOk(".5"))
        assert.equals("123", evalOk('"123"'))
        assert.equals("hello world", evalOk("'hello world'"))
        assert.is_true(evalOk("true"))
        assert.is_false(evalOk("false"))
        assert.is_nil(evalOk("nil"))

        local ok = _Cogine_Evaluate("nil")
        assert.is_true(ok)
        assert.equals(2, select("#", _Cogine_Evaluate("nil")))
    end)

    it("should respect arithmetic precedence, grouping and associativity.", function()
        assert.equals(7, evalOk("1 + 2 * 3"))
        assert.equals(9, evalOk("(1 + 2) * 3"))
        assert.equals(2.5, evalOk("10 / 4"))
        assert.equals(1, evalOk("7 % 3"))
        assert.equals(10, evalOk("-2 * -3 + 4"))
        assert.equals(5, evalOk("10 - 2 - 3"))
        assert.equals(0.75, evalOk(".5 + .5 / 2"))
        assert.equals(0.5, evalOk("(.5 + .5) / 2"))
        assert.equals(5, evalOk("- -5"))
    end)

    it("should evaluate unary not and comparison operators.", function()
        assert.is_false(evalOk("not true"))
        assert.is_true(evalOk("not nil"))
        assert.is_false(evalOk("not -1"))
        assert.is_true(evalOk("1 == 1"))
        assert.is_true(evalOk("1 ~= 2"))
        assert.is_true(evalOk("3 < 4"))
        assert.is_true(evalOk("4 <= 4"))
        assert.is_false(evalOk("5 > 6"))
        assert.is_true(evalOk("6 >= 5"))
        assert.is_true(evalOk("'alpha' < 'beta'"))
        assert.is_true(evalOk("not (1 < 2 and 3 > 4) == true"))
    end)

    it("should resolve identifiers, dotted fields and function calls in env.", function()
        local callArgs
        local env = {
            Player = {
                Class = "WARRIOR",
                Meta = { Level = 60 },
                GetInfo = function(name) return "hero:" .. name end
            },
            UnitClass = function(unit)
                assert.equals("player", unit)
                return "Warrior", "WARRIOR", 1
            end,
            Add = function(a, b, c) callArgs = { a, b, c }; return a + b + (c or 0) end,
            GetMulti = function() return 10, 20, 30 end
        }

        assert.equals("WARRIOR", evalOk("Player.Class", env))
        assert.equals(60, evalOk("Player.Meta.Level", env))
        assert.equals("Warrior", evalOk('UnitClass("player")', env))
        assert.equals("hero:mage", evalOk('Player.GetInfo("mage")', env))
        assert.equals(6, evalOk("Add(1, 2, 3)", env))
        assert.same({ 1, 2, 3 }, callArgs)
        assert.equals(5, evalOk("Add(2, 3)", env))
        assert.equals(10, evalOk("GetMulti() + 0", env))

        local ok, value = _Cogine_Evaluate("GetMulti()", env)
        assert.is_true(ok)
        assert.equals(10, value)
    end)

    it("should evaluate both sides of and/or without short-circuiting.", function()
        local calls = 0
        local env = {
            side = function() calls = calls + 1; return true end,
            boom = function() error("right side boom") end
        }

        assert.is_false(evalOk("false and side()", env))
        assert.equals(1, calls)
        assert.is_true(evalOk("true or side()", env))
        assert.equals(2, calls)
        assert.equals(2, evalOk("1 and 2"))
        assert.equals("fallback", evalOk("false or 'fallback'"))

        evalFail("false and boom()", env)
        evalFail("true or boom()", env)
    end)

    it("should fail cleanly on syntax errors without throwing.", function()
        local badInputs = {
            "",
            "   ",
            "1 2",
            "(1 + 2",
            "1 +",
            "f(1,)",
            "'unclosed",
            '"unclosed',
            "a; b",
            "x = 1",
            "a && b",
            "1 $ 2",
            "Player.",
            "()"
        }

        for _, expr in ipairs(badInputs) do
            evalFail(expr)
        end
    end)

    it("should fail cleanly on runtime and type errors without throwing.", function()
        local env = {
            num = 5,
            str = "text",
            tbl = { x = 1 }
        }

        evalFail("'1' + 1", env)
        evalFail("true + 1", env)
        evalFail("1 < '2'", env)
        evalFail("num.Name", env)
        evalFail("str.Name", env)
        evalFail("num()", env)
        evalFail("MissingFunction('player')", env)
        evalFail("undefinedGlobal.deepField", env)
        evalFail("'a' - 'b'", env)
    end)
end)
