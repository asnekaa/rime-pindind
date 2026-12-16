local display = require("pindind/romaji_display")
local convert = require("pindind/romaji_convert")

local MARK = "､"

local Top = {}

function Top.init(env)
    local delimiter = env.engine.schema.config:get_string("speller/delimiter")
    env.delimiter = delimiter and delimiter:sub(1, 1) ~= "" and delimiter:sub(1, 1) or " "
    convert.init(env)
    env.kanji_reading_lookup = ReverseLookup("kagiroi_kanji")
    env.kanji_reading_cache = {}
end

function Top.func(input, env)
    local context = env and env.engine and env.engine.context
    local context_input = context and context.input or ""

    for cand in input:iter() do
        if cand.type == "kagiroi"
            and cand.start ~= nil and cand._end ~= nil then
            local preedit = context_input:sub(cand.start + 1, cand._end)

            if preedit ~= "" and preedit:sub(-#MARK) ~= MARK then
                local genuine = cand:get_genuine()
                local target = genuine or cand

                target.preedit = display.format(env, preedit, cand.text) .. MARK
            end
        end

        yield(cand)
    end
end

return {
    init = Top.init,
    func = Top.func,
}
