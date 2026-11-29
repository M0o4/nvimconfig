vim.lsp.enable({
  -- rust-analyzer is managed by rustaceanvim (lua/plugins/rustaceanvim.lua).
  "lua_ls",
  "angular-language-server",
  "vtsls",
  "eslint",
  "jsonls",
  "tailwindcss",
  "gopls",
  "vue_ls",
})

vim.diagnostic.config({ virtual_text = true })

-- Native :LspRestart (no lspconfig here): stop the clients attached to the
-- current buffer, wait until they have actually exited, then re-fire FileType
-- so vim.lsp.enable re-attaches fresh ones. We must wait for the old client to
-- die before re-attaching — re-triggering attach while gopls is still shutting
-- down leaves the buffer with a broken/half-dead client (the old fixed-300ms +
-- `:edit` version did exactly that). Re-firing FileType (instead of `:edit`)
-- also avoids reloading the buffer, so unsaved changes are kept.
vim.api.nvim_create_user_command("LspRestart", function()
    local bufnr = vim.api.nvim_get_current_buf()
    local clients = vim.lsp.get_clients({ bufnr = bufnr })
    if #clients == 0 then
        vim.notify("LspRestart: no LSP clients attached to this buffer", vim.log.levels.WARN)
        return
    end
    local names = {}
    for _, c in ipairs(clients) do
        names[#names + 1] = c.name
        c:stop() -- graceful shutdown (not force); we wait for it below
    end

    local timer = assert(vim.uv.new_timer())
    local waited = 0
    timer:start(50, 50, vim.schedule_wrap(function()
        waited = waited + 50
        local still_alive = false
        for _, c in ipairs(vim.lsp.get_clients()) do
            if vim.tbl_contains(names, c.name) then
                still_alive = true
                break
            end
        end
        -- Reattach once the old clients are gone (or after a 6s safety timeout).
        if not still_alive or waited >= 6000 then
            timer:stop()
            timer:close()
            if vim.api.nvim_buf_is_valid(bufnr) then
                vim.api.nvim_exec_autocmds("FileType", { buffer = bufnr, modeline = false })
            end
            vim.notify("LspRestart: " .. table.concat(names, ", "))
        end
    end))
end, { desc = "Restart LSP clients for the current buffer" })

-- Workaround for a Neovim 0.12 bug: inlay hints render as extmarks, but when
-- several LSP clients attach to one buffer (e.g. vtsls + angular-language-server
-- on a .ts file) one client's hints can be left over from an older buffer
-- version while another client bumps the shared version. The stale hint's
-- column then points past the end of a now-shorter line, and the decoration
-- provider throws "Invalid 'col': out of range" on every redraw (spam).
-- We wrap nvim_buf_set_extmark and clamp the column to the line length, but
-- ONLY for the inlay-hint namespace, so other plugins' extmarks are untouched.
-- Remove once upstream clamps this. (inlay_hint.lua does `local api = vim.api`,
-- indexing the table at call time, so replacing the table entry takes effect.)
do
    local ns_inlay = vim.api.nvim_create_namespace("nvim.lsp.inlayhint")
    local set_extmark = vim.api.nvim_buf_set_extmark
    vim.api.nvim_buf_set_extmark = function(buffer, ns, line, col, opts)
        if ns == ns_inlay and type(line) == "number" and type(col) == "number" then
            local n = vim.api.nvim_buf_line_count(buffer)
            if line >= 0 and line < n then
                local text = vim.api.nvim_buf_get_lines(buffer, line, line + 1, false)[1] or ""
                if col > #text then
                    col = #text
                end
            end
        end
        return set_extmark(buffer, ns, line, col, opts)
    end
end

-- Enable inlay hints (type/parameter hints) for servers that provide them
-- (rust-analyzer, gopls, vtsls). Toggle with <leader>ih (see keymap.lua).
vim.api.nvim_create_autocmd("LspAttach", {
    callback = function(args)
        local client = vim.lsp.get_client_by_id(args.data.client_id)
        if not client then
            return
        end
        -- angular-language-server advertises inlayHint support but its handler
        -- is broken ("languageService.ensureProjectAnalyzed is not a function"),
        -- so every inlayHint request fails with -32603. Strip the capability so
        -- Neovim never asks it for hints; TS inlay hints in Angular files come
        -- from vtsls anyway.
        if client.name == "angular-language-server" then
            client.server_capabilities.inlayHintProvider = nil
            return
        end
        if client:supports_method("textDocument/inlayHint") then
            vim.lsp.inlay_hint.enable(true, { bufnr = args.buf })
        end
    end,
})
