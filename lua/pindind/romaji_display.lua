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

function M.format(env, text, candidate_text)
    local tokens = convert.tokens(env, text)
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

return M
