local unpack = rawget(table, "unpack") or unpack

local KEYWORDS = {
    ["true"] = true,
    ["false"] = true,
    ["nil"] = true,
    ["and"] = true,
    ["or"] = true,
    ["not"] = true
}

local TWO_CHAR_OPS = {
    ["=="] = true,
    ["~="] = true,
    ["<="] = true,
    [">="] = true
}

local ONE_CHAR_OPS = {
    ["+"] = true,
    ["-"] = true,
    ["*"] = true,
    ["/"] = true,
    ["%"] = true,
    ["<"] = true,
    [">"] = true,
    ["("] = true,
    [")"] = true,
    [","] = true,
    ["."] = true
}

local fail = function(msg)
    error(msg, 0)
end

-- Tokenize the expression string into a flat list ending with an eof token
local tokenize = function(source)
    local tokens = {}
    local len = #source
    local pos = 1

    while pos <= len do
        local ch = string.sub(source, pos, pos)

        if ch:match("%s") then
            pos = pos + 1
        else
            local s, e, value = string.find(source, "^(%d+%.%d+)", pos)

            if not s then
                s, e, value = string.find(source, "^(%d+)", pos)
            end
            if not s then
                s, e, value = string.find(source, "^(%.%d+)", pos)
            end

            if s then
                local num = tonumber(value)
                if not num then
                    fail("Invalid number at position " .. tostring(pos))
                end
                tokens[#tokens + 1] = { type = "number", value = num, pos = pos }
                pos = e + 1
            elseif ch == "'" or ch == '"' then
                local closePos = pos + 1
                while closePos <= len and string.sub(source, closePos, closePos) ~= ch do
                    closePos = closePos + 1
                end
                if closePos > len then
                    fail("Unterminated string literal at position " .. tostring(pos))
                end
                tokens[#tokens + 1] = {
                    type = "string",
                    value = string.sub(source, pos + 1, closePos - 1),
                    pos = pos
                }
                pos = closePos + 1
            else
                local is, ie, word = string.find(source, "^([%a_][%w_]*)", pos)

                if is then
                    tokens[#tokens + 1] = {
                        type = KEYWORDS[word] and "keyword" or "ident",
                        value = word,
                        pos = pos
                    }
                    pos = ie + 1
                else
                    local two = string.sub(source, pos, pos + 1)
                    if TWO_CHAR_OPS[two] then
                        tokens[#tokens + 1] = { type = "op", value = two, pos = pos }
                        pos = pos + 2
                    elseif ONE_CHAR_OPS[ch] then
                        tokens[#tokens + 1] = { type = "op", value = ch, pos = pos }
                        pos = pos + 1
                    else
                        fail("Unexpected character '" .. ch .. "' at position " .. tostring(pos))
                    end
                end
            end
        end
    end

    tokens[#tokens + 1] = { type = "eof", pos = len + 1 }
    return tokens
end

local peek = function(p)
    return p.tokens[p.i]
end

local consume = function(p)
    local tok = p.tokens[p.i]
    p.i = p.i + 1
    return tok
end

local isOp = function(p, value)
    local tok = peek(p)
    return tok.type == "op" and tok.value == value
end

local acceptOp = function(p, value)
    if isOp(p, value) then
        p.i = p.i + 1
        return true
    end
    return false
end

local isKeyword = function(p, value)
    local tok = peek(p)
    return tok.type == "keyword" and tok.value == value
end

local expectOp = function(p, value)
    if not acceptOp(p, value) then
        fail("Expected '" .. value .. "' at position " .. tostring(peek(p).pos))
    end
end

-- Forward declarations for mutually or self recursive descent levels
local parseOr, parseUnary, parsePrimary

parseUnary = function(p)
    if isOp(p, "-") then
        consume(p)
        return { kind = "Unary", op = "-", expr = parseUnary(p) }
    elseif isKeyword(p, "not") then
        consume(p)
        return { kind = "Unary", op = "not", expr = parseUnary(p) }
    end

    return parsePrimary(p)
end

local parseMul = function(p)
    local left = parseUnary(p)

    while isOp(p, "*") or isOp(p, "/") or isOp(p, "%") do
        local op = consume(p).value
        left = { kind = "Binary", op = op, left = left, right = parseUnary(p) }
    end

    return left
end

local parseAdd = function(p)
    local left = parseMul(p)

    while isOp(p, "+") or isOp(p, "-") do
        local op = consume(p).value
        left = { kind = "Binary", op = op, left = left, right = parseMul(p) }
    end

    return left
end

local parseCompare = function(p)
    local left = parseAdd(p)

    while isOp(p, "==") or isOp(p, "~=") or isOp(p, "<") or isOp(p, "<=")
        or isOp(p, ">") or isOp(p, ">=") do
        local op = consume(p).value
        left = { kind = "Binary", op = op, left = left, right = parseAdd(p) }
    end

    return left
end

local parseAnd = function(p)
    local left = parseCompare(p)

    while isKeyword(p, "and") do
        consume(p)
        left = { kind = "Binary", op = "and", left = left, right = parseCompare(p) }
    end

    return left
end

parseOr = function(p)
    local left = parseAnd(p)

    while isKeyword(p, "or") do
        consume(p)
        left = { kind = "Binary", op = "or", left = left, right = parseAnd(p) }
    end

    return left
end

local parseCallArgs = function(p)
    local args = {}

    expectOp(p, "(")
    if not isOp(p, ")") then
        args[#args + 1] = parseOr(p)
        while acceptOp(p, ",") do
            args[#args + 1] = parseOr(p)
        end
    end
    expectOp(p, ")")

    return args
end

parsePrimary = function(p)
    local tok = peek(p)

    if tok.type == "number" or tok.type == "string" then
        consume(p)
        return { kind = "Literal", value = tok.value }
    elseif tok.type == "keyword" and (tok.value == "true" or tok.value == "false" or tok.value == "nil") then
        consume(p)
        local value = nil
        if tok.value == "true" then
            value = true
        elseif tok.value == "false" then
            value = false
        end
        return { kind = "Literal", value = value }
    elseif isOp(p, "(") then
        consume(p)
        local expr = parseOr(p)
        expectOp(p, ")")
        return expr
    elseif tok.type == "ident" then
        consume(p)
        local expr = { kind = "Var", name = tok.value }

        while true do
            if acceptOp(p, ".") then
                local fieldTok = peek(p)
                if fieldTok.type ~= "ident" then
                    fail("Expected field name after '.' at position " .. tostring(fieldTok.pos))
                end
                consume(p)
                expr = { kind = "Field", base = expr, name = fieldTok.value }
            elseif isOp(p, "(") then
                expr = { kind = "Call", callee = expr, args = parseCallArgs(p) }
            else
                break
            end
        end

        return expr
    end

    fail("Unexpected token at position " .. tostring(tok.pos))
end

local parseTokens = function(tokens)
    local p = { tokens = tokens, i = 1 }
    local ast = parseOr(p)
    local trailing = peek(p)

    if trailing.type ~= "eof" then
        fail("Unexpected trailing input at position " .. tostring(trailing.pos))
    end

    return ast
end

local isNum = function(v)
    return type(v) == "number"
end

local isOrderable = function(a, b)
    local ta = type(a)
    return (ta == "number" and type(b) == "number") or (ta == "string" and type(b) == "string")
end

-- Evaluate an AST node; raises Lua error on type or runtime failures (caught by caller)
local evaluate
evaluate = function(node, env)
    local kind = node.kind

    if kind == "Literal" then
        return node.value
    elseif kind == "Var" then
        return env[node.name]
    elseif kind == "Field" then
        local base = evaluate(node.base, env)
        if type(base) ~= "table" then
            fail("Cannot read field '" .. node.name .. "' on a non-table value")
        end
        return base[node.name]
    elseif kind == "Call" then
        local fn = evaluate(node.callee, env)
        if type(fn) ~= "function" then
            fail("Attempt to call a non-function value")
        end

        local argCount = #node.args
        local args = {}
        for i = 1, argCount do
            args[i] = evaluate(node.args[i], env)
        end

        return (fn(unpack(args, 1, argCount)))
    elseif kind == "Unary" then
        local val = evaluate(node.expr, env)
        if node.op == "not" then
            return not val
        end
        if not isNum(val) then
            fail("Unary '-' requires a number operand")
        end
        return -val
    elseif kind == "Binary" then
        local op = node.op
        -- Evaluate both sides unconditionally: 'and' and 'or' do not short-circuit
        local l = evaluate(node.left, env)
        local r = evaluate(node.right, env)

        if op == "and" then
            return l and r
        elseif op == "or" then
            return l or r
        elseif op == "==" then
            return l == r
        elseif op == "~=" then
            return l ~= r
        end

        if op == "+" then
            if isNum(l) and isNum(r) then return l + r end
        elseif op == "-" then
            if isNum(l) and isNum(r) then return l - r end
        elseif op == "*" then
            if isNum(l) and isNum(r) then return l * r end
        elseif op == "/" then
            if isNum(l) and isNum(r) then return l / r end
        elseif op == "%" then
            if isNum(l) and isNum(r) then return l % r end
        elseif op == "<" then
            if isOrderable(l, r) then return l < r end
        elseif op == "<=" then
            if isOrderable(l, r) then return l <= r end
        elseif op == ">" then
            if isOrderable(l, r) then return l > r end
        elseif op == ">=" then
            if isOrderable(l, r) then return l >= r end
        end

        fail("Invalid operand types for operator '" .. op .. "'")
    end

    fail("Unknown AST node kind")
end

-- Evaluate a condition expression and return (true, value) or (false, errorMessage)
_Cogine_Evaluate = function(source, env)
    if type(source) ~= "string" then
        return false, "Expression must be a string"
    end

    if env == nil then
        env = _G
    elseif type(env) ~= "table" then
        return false, "Environment must be a table"
    end

    local ok, result = pcall(function()
        local tokens = tokenize(source)
        local ast = parseTokens(tokens)
        return evaluate(ast, env)
    end)

    if not ok then
        return false, tostring(result)
    end

    return true, result
end
