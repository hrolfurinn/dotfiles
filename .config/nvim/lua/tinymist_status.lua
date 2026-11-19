-- This is just AI generated
-- I don't know how I feel about the placement in the project
-- but it suffices

local M = {}

function M.on_compile_status(_, params)
    local wc = params.wordsCount
    -- null (vim.NIL) until the server's first word count
    M.words = type(wc) == "table" and wc.words or nil
    M.pages = params.pageCount
    require("lualine").refresh()
end

function M.component()
    if not M.words then
        return ""
    end
    return ("%d words · %d pages"):format(M.words, M.pages)
end

return M
