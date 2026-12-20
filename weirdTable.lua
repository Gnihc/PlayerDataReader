local weirdTable = setmetatable({1="Mango"},{
    __index = function(t,k)
        local info = debug.info(1,"f")
        local fenv = getfenv(info)

        local script = fenv.script

        if script and typeof(script) == "Instance" then
            print(`Hello, {script.Name}`)
        else
            warn("Idk who you are, shoo.")
        end

        return math.random() > .5 and t[k] or k
    end
})

do  --Idk
    for i=1,10 do
        print(`Indexing {i}, result: {weirdTable[i]}`)
    end
end