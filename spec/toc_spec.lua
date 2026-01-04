describe("Cogine.toc", function()
    local contents

    setup(function()
        local file = assert(io.open("Cogine.toc", "r"))
        contents = file:read("*a")
        file:close()
    end)

    it("should list main.lua and reference files that exist.", function()
        assert.is_truthy(contents:find("\nmain.lua\n", 1, true), "main.lua missing from Cogine.toc")

        for line in contents:gmatch("[^\r\n]+") do
            if not line:match("^#") and line:match("%.lua$") then
                local path = line:gsub("\\", "/")
                local file = io.open(path, "r")

                assert.is_not_nil(file, path)

                if file then
                    file:close()
                end
            end
        end
    end)

    it("should define globals before the files that use them.", function()
        local files = {}
        local positions = {}
        local defines = {}

        for line in contents:gmatch("[^\r\n]+") do
            if not line:match("^#") and line:match("%.lua$") then
                positions[line] = #files + 1
                files[#files + 1] = line
                defines[line] = {}

                local file = assert(io.open(line:gsub("\\", "/"), "r"))
                local source = file:read("*a")
                file:close()

                for codeLine in source:gmatch("[^\r\n]+") do
                    local name = codeLine:match("^%s*(_?Cogine_%w+)%s*=")
                        or codeLine:match("^%s*function%s+(_?Cogine_%w+)")

                    if name then
                        defines[line][name] = true
                    end
                end
            end
        end

        for _, path in ipairs(files) do
            local file = assert(io.open(path:gsub("\\", "/"), "r"))
            local source = file:read("*a")
            file:close()

            for line in source:gmatch("[^\r\n]+") do
                if not line:match("^%s*%-%-") then
                    for name in line:gmatch("_?Cogine_%w+") do
                        if not defines[path][name] then
                            for other, set in pairs(defines) do
                                if set[name] then
                                    assert.is_true(
                                        positions[other] < positions[path],
                                        name .. " is defined after its use in " .. path
                                    )
                                end
                            end
                        end
                    end
                end
            end
        end
    end)
end)
