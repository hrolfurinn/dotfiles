-- This is just AI generated
-- I don't know how I feel about the placement in the project
-- but it suffices
-- Shows both file and document word counts

-- Extras for tinymist (Typst LSP):
--   * statusline word counts (whole document + current file's source)
--   * the compiled document follows the current buffer
--   * <leader>tp opens the document's PDF in Skim
local M = {}

local docs = {} -- client_id -> latest tinymist/compileStatus

local function on_compile_status(_, params, ctx)
    local wc = params.wordsCount
    docs[ctx.client_id] = {
        -- null (vim.NIL) until the server's first word count
        words = type(wc) == "table" and wc.words or nil,
        path = params.path,
    }
    require("lualine").refresh()
end

local function on_exit(_, _, client_id)
    docs[client_id] = nil
end

-- Absolute path of the document tinymist is compiling, falling back to the buffer.
local function document_path(client, bufnr, callback)
    local buf_path = vim.api.nvim_buf_get_name(bufnr)
    local doc = docs[client.id]
    if not (doc and type(doc.path) == "string" and doc.path ~= "") then
        return callback(buf_path)
    end
    client:exec_cmd({
        title = "Get server info",
        command = "tinymist.getServerInfo",
        arguments = {},
    }, { bufnr = bufnr }, function(err, res)
        local _, info = next(type(res) == "table" and res or {})
        if err or type(info) ~= "table" or type(info.root) ~= "string" then
            return callback(buf_path)
        end
        callback(info.root .. doc.path) -- doc.path is root-relative and starts with "/"
    end)
end

local function open_in_skim(client, bufnr)
    document_path(client, bufnr, function(main)
        client:exec_cmd({
            title = "Export PDF",
            command = "tinymist.exportPdf",
            arguments = { main },
        }, { bufnr = bufnr }, function(err, res)
            if err then
                return vim.notify(err.message, vim.log.levels.ERROR)
            end
            local path = type(res) == "table" and res.path
            if type(path) ~= "string" then
                return vim.notify("tinymist returned no PDF path", vim.log.levels.WARN)
            end
            vim.system({ "open", "-a", "Skim", path })
        end)
    end)
end

local function focus(client, bufnr)
    client:exec_cmd({
        title = "Focus main file",
        command = "tinymist.focusMain",
        arguments = { vim.api.nvim_buf_get_name(bufnr) },
    }, { bufnr = bufnr })
end

vim.api.nvim_create_autocmd("LspAttach", {
    group = vim.api.nvim_create_augroup("config.tinymist", { clear = true }),
    callback = function(args)
        local client = vim.lsp.get_client_by_id(args.data.client_id)
        if not client or client.name ~= "tinymist" then
            return
        end
        local bufnr = args.buf

        focus(client, bufnr) -- BufEnter has already fired by the time LSP attaches
        vim.api.nvim_create_autocmd("BufEnter", {
            group = vim.api.nvim_create_augroup("config.tinymist.focus." .. bufnr, { clear = true }),
            buffer = bufnr,
            callback = function() focus(client, bufnr) end,
        })

        vim.keymap.set("n", "<leader>tp", function() open_in_skim(client, bufnr) end,
            { buffer = bufnr, desc = "Open document PDF in Skim" })
    end,
})

M.lsp_config = {
    settings = {
        formatterMode = "typstyle",
        exportPdf = "onSave",
        semanticTokens = "disable",
        compileStatus = "enable",
        projectResolution = "lockDatabase",
    },
    handlers = {
        ["tinymist/compileStatus"] = on_compile_status,
    },
    on_exit = on_exit,
}

-- I was unable to also retreive per-file word count
function M.statusline()
    local client = vim.lsp.get_clients({ bufnr = 0, name = "tinymist" })[1]
    local doc = client and docs[client.id]
    if not (doc and doc.words) then
        return ""
    end
    return ("%d words"):format(doc.words)
end

return M
