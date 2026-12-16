local M = {}

local VOWEL_GROUPS = {
    a = "あかさたなはまやらわがざだばぱゃゎ",
    i = "いきしちにひみりぎじぢびぴゐ",
    u = "うくすつぬふむゆるぐずづぶぷゅゔ",
    e = "えけせてねへめれげぜでべぺゑ",
    o = "おこそとのほもよろをごぞどぼぽょを",
}

local KANA_VOWEL = {}

for vowel, kana_list in pairs(VOWEL_GROUPS) do
    for _, code in utf8.codes(kana_list) do
        KANA_VOWEL[utf8.char(code)] = vowel
    end
end

local VOWEL_KANA = {
    ["あ"] = "a",
    ["い"] = "i",
    ["う"] = "u",
    ["え"] = "e",
    ["お"] = "o",
}

local function split_chars(s)
    local chars = {}
    for _, code in utf8.codes(s) do
        chars[#chars + 1] = utf8.char(code)
    end
    return chars
end

function M.collapse_vowels(s)
    local chars = split_chars(s)
    local out = {}
    local changed = false
    local index = 1

    while index <= #chars do
        local current = chars[index]
        local following = chars[index + 1]
        local following_vowel = VOWEL_KANA[following]

        if following
            and following_vowel
            and KANA_VOWEL[current] == following_vowel then
            out[#out + 1] = current
            out[#out + 1] = "ー"
            changed = true
            index = index + 2
        else
            out[#out + 1] = current
            index = index + 1
        end
    end

    return table.concat(out), changed
end

return M
