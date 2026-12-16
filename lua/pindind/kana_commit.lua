local convert = require("pindind/romaji_convert")
local long_vowel = require("pindind/long_vowel")

local kAccepted = 1
local kNoop = 2

local KEY_U = 0x75
local KEY_I = 0x69
local KEY_O = 0x6F

local Top = {}

function Top.init(env)
    convert.init(env)
    env.hira2kata = Opencc("kagiroi_h2k.json")
    env.hira2kata_halfwidth = Opencc("kagiroi_h2kh.json")
end

function Top.func(key_event, env)
    if key_event:release()
        or key_event:alt()
        or key_event:shift()
        or not key_event:ctrl() then
        return kNoop
    end

    local keycode = key_event.keycode

    if keycode ~= KEY_U and keycode ~= KEY_I and keycode ~= KEY_O then
        return kNoop
    end

    local context = env.engine.context
    local input = context.input

    if input == "" then
        return kNoop
    end

    local kana = convert.to_hiragana(env, input)

    if not kana or kana == "" then
        return kNoop
    end

    local text = kana

    if keycode == KEY_I or keycode == KEY_O then
        local reading = long_vowel.collapse_vowels(kana)

        if keycode == KEY_I then
            text = env.hira2kata:convert(reading)
        else
            text = env.hira2kata_halfwidth:convert(reading)
        end
    end

    env.engine:commit_text(text)
    context:clear()

    return kAccepted
end

return Top
