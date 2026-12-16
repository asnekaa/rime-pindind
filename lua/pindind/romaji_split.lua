local M = {}

local MAX_ROMAJI_LENGTH = 4

function M.tokenize(text, matches)
    local chunks = {}
    local index = 1
    local length = #text
    local lower = text:lower()

    while index <= length do
        local matched = false

        for size = math.min(MAX_ROMAJI_LENGTH, length - index + 1), 1, -1 do
            local chunk = lower:sub(index, index + size - 1)
            if matches(chunk) then
                chunks[#chunks + 1] = text:sub(index, index + size - 1)
                index = index + size
                matched = true
                break
            end
        end

        if not matched then
            local char = text:sub(index, index)

            if char == "'" or char:match("%s") then
                index = index + 1
            else
                chunks[#chunks + 1] = char
                index = index + 1
            end
        end
    end

    return chunks
end

return M
