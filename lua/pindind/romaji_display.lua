local convert = require("pindind/romaji_convert")

local M = {}

local VOWEL_KANA = {
    ["あ"] = "a",
    ["い"] = "i",
    ["う"] = "u",
    ["え"] = "e",
    ["お"] = "o",
}

local function is_vowel_only(kana)
    return VOWEL_KANA[kana] ~= nil
end

local function group(tokens)
    local groups = {}
    local index = 1

    while index <= #tokens do
        local token = tokens[index]

        if (token.kana == "っ" or token.kana == "ん") and #groups > 0 then
            groups[#groups].text = groups[#groups].text .. token.text
            index = index + 1
        elseif is_vowel_only(token.kana) then
            local run = { token }
            local after = index + 1

            while after <= #tokens and is_vowel_only(tokens[after].kana) do
                run[#run + 1] = tokens[after]
                after = after + 1
            end

            local same_vowel = true

            for i = 2, #run do
                if VOWEL_KANA[run[i].kana] ~= VOWEL_KANA[run[1].kana] then
                    same_vowel = false
                    break
                end
            end

            if #groups > 0 and not (#run > 1 and same_vowel) then
                for _, item in ipairs(run) do
                    groups[#groups].text = groups[#groups].text .. item.text
                end
            else
                local text = {}
                for _, item in ipairs(run) do
                    text[#text + 1] = item.text
                end
                groups[#groups + 1] = { text = table.concat(text) }
            end

            index = after
        else
            groups[#groups + 1] = { text = token.text }
            index = index + 1
        end
    end

    return groups
end

local function han_characters(text)
    local chars = {}
    local count = 0

    for _, code in utf8.codes(text) do
        if not (
            (code >= 0x3400 and code <= 0x4DBF)
            or (code >= 0x4E00 and code <= 0x9FFF)
            or (code >= 0xF900 and code <= 0xFAFF)
            or (code >= 0x20000 and code <= 0x2FA1F)
            or (code >= 0x30000 and code <= 0x323AF)
        ) then
            return nil
        end

        chars[#chars + 1] = utf8.char(code)
        count = count + 1
    end

    return count > 0 and chars or nil
end

local function readings_for(env, character)
    local cached = env.kanji_reading_cache[character]
    if cached then
        return cached
    end

    local readings = {}
    local seen = {}
    local result = env.kanji_reading_lookup:lookup(character)

    if result then
        for reading in result:gmatch("%S+") do
            if not seen[reading] then
                readings[#readings + 1] = reading
                seen[reading] = true
            end
        end
    end

    env.kanji_reading_cache[character] = readings
    return readings
end

local function align_readings(env, characters, kana)
    local memo = {}

    local function find(character_index, kana_index)
        if character_index > #characters then
            if kana_index > #kana then
                return {}
            end
            return nil
        end

        local key = character_index .. ":" .. kana_index
        if memo[key] ~= nil then
            return memo[key] or nil
        end

        for _, reading in ipairs(readings_for(env, characters[character_index])) do
            if kana:sub(kana_index, kana_index + #reading - 1) == reading then
                local remainder = find(character_index + 1, kana_index + #reading)
                if remainder then
                    local aligned = { reading }
                    for _, item in ipairs(remainder) do
                        aligned[#aligned + 1] = item
                    end
                    memo[key] = aligned
                    return aligned
                end
            end
        end

        memo[key] = false
        return nil
    end

    return find(1, 1)
end

local function group_by_readings(tokens, readings)
    local groups = {}
    local token_index = 1

    for _, reading in ipairs(readings) do
        local parts = {}
        local kana = ""

        while #kana < #reading do
            local token = tokens[token_index]
            if not token or not token.kana then
                return nil
            end

            kana = kana .. token.kana
            if reading:sub(1, #kana) ~= kana then
                return nil
            end

            parts[#parts + 1] = token.text
            token_index = token_index + 1
        end

        if kana ~= reading then
            return nil
        end

        groups[#groups + 1] = { text = table.concat(parts) }
    end

    if token_index <= #tokens then
        return nil
    end

    return groups
end

function M.init(env)
    if env.display_initialized then
        return
    end
    env.display_initialized = true

    local function config_string(key)
        local value = env.engine.schema.config:get_string(key)
        if value == nil or value == "" then
            return nil
        end
        return value
    end

    local delimiter = config_string("speller/delimiter")
    env.delimiter = delimiter and delimiter:sub(1, 1) ~= "" and delimiter:sub(1, 1) or " "
    env.word_delimiter = config_string("japanese_display/word_delimiter") or "･"
    env.inner_delimiter = config_string("japanese_display/inner_delimiter") or "'"
    env.bunsetsu_delimiter = config_string("japanese_display/bunsetsu_delimiter") or " "
    env.kanji_reading_lookup = ReverseLookup("kagiroi_kanji")
    env.kanji_reading_cache = {}
end

local function format_legacy(env, tokens, candidate_text)
    local groups
    local characters = candidate_text and han_characters(candidate_text)

    if characters then
        local kana = {}
        local valid = true
        for _, token in ipairs(tokens) do
            if not token.kana then
                valid = false
                break
            end
            kana[#kana + 1] = token.kana
        end

        if valid then
            if #characters == 1 then
                local parts = {}
                for _, token in ipairs(tokens) do
                    parts[#parts + 1] = token.text
                end
                groups = { { text = table.concat(parts) } }
            else
                local readings = align_readings(env, characters, table.concat(kana))
                if readings then
                    groups = group_by_readings(tokens, readings)
                end
            end
        end
    end

    groups = groups or group(tokens)
    local chunks = {}

    for _, grp in ipairs(groups) do
        chunks[#chunks + 1] = grp.text
    end

    return table.concat(chunks, env.delimiter)
end

local function split_tokens_by_words(tokens, words)
    local result = {}
    local token_index = 1

    for _, word in ipairs(words) do
        local surface = word.surface or ""
        local parts = {}
        local kana = ""

        while #kana < #surface do
            local token = tokens[token_index]
            if not token or not token.kana then
                return nil
            end

            kana = kana .. token.kana
            if surface:sub(1, #kana) ~= kana then
                return nil
            end

            parts[#parts + 1] = token
            token_index = token_index + 1
        end

        if kana ~= surface then
            return nil
        end

        result[#result + 1] = { word = word, tokens = parts }
    end

    if token_index <= #tokens then
        return nil
    end

    return result
end

local function format_piece_chunks(env, tokens, candidate_text)
    local characters = candidate_text and han_characters(candidate_text)
    if characters and #characters > 1 then
        local kana = {}
        local valid = true

        for _, token in ipairs(tokens) do
            if not token.kana then
                valid = false
                break
            end
            kana[#kana + 1] = token.kana
        end

        if valid then
            local readings = align_readings(env, characters, table.concat(kana))
            if readings then
                local groups = group_by_readings(tokens, readings)
                if groups then
                    local chunks = {}
                    for _, grp in ipairs(groups) do
                        chunks[#chunks + 1] = grp.text
                    end
                    return chunks
                end
            end
        end
    end

    local parts = {}
    for _, token in ipairs(tokens) do
        parts[#parts + 1] = token.text
    end
    return { table.concat(parts) }
end

local function format_word(env, tokens, word)
    if word.parts and #word.parts > 0 then
        local items = split_tokens_by_words(tokens, word.parts)
        if items then
            local chunks = {}
            for _, item in ipairs(items) do
                local piece_chunks = format_piece_chunks(env, item.tokens, item.word.candidate)
                for _, chunk in ipairs(piece_chunks) do
                    chunks[#chunks + 1] = chunk
                end
            end
            if #chunks > 1 then
                return table.concat(chunks, env.inner_delimiter)
            end
            if chunks[1] then
                return chunks[1]
            end
        end
    end

    local chunks = format_piece_chunks(env, tokens, word.candidate)
    if #chunks > 1 then
        return table.concat(chunks, env.inner_delimiter)
    end
    return chunks[1] or ""
end

local function format_words(env, tokens, words)
    local items = split_tokens_by_words(tokens, words)
    if not items and #words == 1 then
        -- 单个词时不强求读音完全匹配（例如长音候选），整体当作一个词
        items = { { word = words[1], tokens = tokens } }
    end
    if not items then
        return nil
    end

    local bunsetsu = {}
    for _, item in ipairs(items) do
        local text = format_word(env, item.tokens, item.word)
        if item.word.bunsetsu_start or #bunsetsu == 0 then
            bunsetsu[#bunsetsu + 1] = text
        else
            bunsetsu[#bunsetsu] = bunsetsu[#bunsetsu] .. env.word_delimiter .. text
        end
    end

    return table.concat(bunsetsu, env.bunsetsu_delimiter)
end

function M.format(env, text, candidate_text, words)
    local tokens = convert.tokens(env, text)

    if words and #words > 0 then
        local formatted = format_words(env, tokens, words)
        if formatted then
            return formatted
        end
    end

    return format_legacy(env, tokens, candidate_text)
end

return M
