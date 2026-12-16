local split = require("pindind/romaji_split")

local M = {}

local SMALL_KANA = {
    ["ぁ"] = true,
    ["ぃ"] = true,
    ["ぅ"] = true,
    ["ぇ"] = true,
    ["ぉ"] = true,
    ["ゃ"] = true,
    ["ゅ"] = true,
    ["ょ"] = true,
    ["ゎ"] = true,
}

local GEMINATE = "bcdfghjklmpqrstwxyz"

local function kana_chars(text)
    local chars = {}
    for _, code in utf8.codes(text) do
        chars[#chars + 1] = utf8.char(code)
    end
    return chars
end

function M.is_mora(kana)
    local chars = kana_chars(kana)

    if #chars == 1 then
        return true
    end

    if #chars == 2 and SMALL_KANA[chars[2]] then
        return true
    end

    return false
end

function M.init(env)
    env.romaji_cache = {}
    env.romaji_xlator = Component.Translator(
        env.engine, Schema("kagiroi_romaji"), "translator", "script_translator"
    )
end

function M.lookup(env, spelling)
    local cached = env.romaji_cache[spelling]
    if cached ~= nil then
        return cached or nil
    end

    local pseudo_seg = Segment(0, #spelling)
    pseudo_seg.tags = Set {"kagiroi"}
    local xlation = env.romaji_xlator:query(spelling, pseudo_seg)

    if xlation then
        local next_cand, iter = xlation:iter()
        while true do
            local cand = next_cand(iter)
            if not cand then
                break
            end
            if cand._end == #spelling and M.is_mora(cand.text) then
                env.romaji_cache[spelling] = cand.text
                return cand.text
            end
        end
    end

    env.romaji_cache[spelling] = false
    return nil
end

function M.tokens(env, text)
    local chunks = split.tokenize(text, function(chunk)
        return M.lookup(env, chunk) ~= nil
    end)
    local tokens = {}

    for index, chunk in ipairs(chunks) do
        local kana = M.lookup(env, chunk)

        if not kana then
            local next_chunk = chunks[index + 1]

            if next_chunk
                and #chunk == 1
                and GEMINATE:find(chunk, 1, true)
                and next_chunk:sub(1, 1) == chunk then
                kana = "っ"
            elseif chunk == "t"
                and next_chunk
                and next_chunk:sub(1, 2) == "ch" then
                kana = "っ"
            end
        end

        tokens[#tokens + 1] = {
            text = chunk,
            kana = kana,
        }
    end

    return tokens
end

-- 返回 text 中对应 kana 前缀的字节长度；kana 不是 text 的前缀时返回 nil
function M.kana_prefix_length(env, text, kana_prefix)
    if not kana_prefix or kana_prefix == "" then
        return 0
    end

    local tokens = M.tokens(env, text)
    local acc = {}
    local length = 0

    for _, token in ipairs(tokens) do
        length = length + #token.text
        if token.kana then
            acc[#acc + 1] = token.kana
            if table.concat(acc) == kana_prefix then
                return length
            end
        end
    end

    return nil
end

function M.to_hiragana(env, text)
    local tokens = M.tokens(env, text)
    local out = {}

    for _, token in ipairs(tokens) do
        if not token.kana then
            return nil
        end
        out[#out + 1] = token.kana
    end

    return table.concat(out)
end

return M
