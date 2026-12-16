local convert = require("pindind/romaji_convert")
local long_vowel = require("pindind/long_vowel")

local M = {}

local function user_commit_count(env, reading, text)
    env.mem:user_lookup(reading .. " \t", true)
    local next_entry, iter = env.mem:iter_user()
    local count = 0

    while true do
        local entry = next_entry(iter)
        if not entry then
            break
        end
        local surface = string.match(entry.text, "^(.-)|%-?%d+ %-?%d+$") or entry.text
        if surface == text then
            count = math.max(count, entry.commit_count or 0)
        end
    end

    return count
end

function M.init(env)
    env.initial_quality = env.engine.schema.config:get_double("translator/initial_quality") or 1.2
    env.romaji_input = env.engine.schema.config:get_bool("kagiroi/translator/romaji_input") or false

    if env.romaji_input then
        convert.init(env)
        env.kana_prefix_length = convert.kana_prefix_length
    end
end

function M.run(input, seg, env, henkan, henkan_long)
    if not env.romaji_input then
        return false
    end

    env.romaji_source = input

    local kana = convert.to_hiragana(env, input)

    if not kana or kana == "" then
        return true
    end

    local long_vowel_reading, changed = long_vowel.collapse_vowels(kana)

    env.collecting = true
    env.buffered = {}

    if changed then
        henkan_long(input, long_vowel_reading, seg, env)
    end

    env.viterbi:clear()
    local raw_projected = env.mapping_projection:apply(kana, true)
    henkan(input, raw_projected, seg, env)

    env.collecting = false

    for index, item in ipairs(env.buffered) do
        item.commit_count = user_commit_count(env, item.reading, item.candidate.text)
        item.index = index
    end

    table.sort(env.buffered, function(a, b)
        if a.commit_count ~= b.commit_count then
            return a.commit_count > b.commit_count
        end
        local ac = a.cost or math.huge
        local bc = b.cost or math.huge
        if ac ~= bc then
            return ac < bc
        end
        return a.index < b.index
    end)

    for _, item in ipairs(env.buffered) do
        yield(item.candidate)
    end

    return true
end

return M
