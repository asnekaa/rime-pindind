local display = require("pindind/romaji_display")
local convert = require("pindind/romaji_convert")

local Top = {}

function Top.init(env)
    convert.init(env)
    display.init(env)
end

function Top.func(input, env)
    local context = env and env.engine and env.engine.context
    local context_input = context and context.input or ""

    for cand in input:iter() do
        if cand.type == "kagiroi"
            and cand.start ~= nil and cand._end ~= nil then
            local genuine = cand:get_genuine()
            local target = genuine or cand

            if not target.preedit or target.preedit == "" then
                local preedit = context_input:sub(cand.start + 1, cand._end)
                if preedit ~= "" then
                    target.preedit = display.format(env, preedit, cand.text)
                end
            end
        end

        yield(cand)
    end
end

return {
    init = Top.init,
    func = Top.func,
}
