vim.pack.add({
    { src = "https://github.com/saecki/crates.nvim", version = "stable" },
})

-- Cargo.toml intelligence (RustRover-like): version/feature/crate-name
-- completion, inline "latest version" hints, outdated/yanked diagnostics.
-- Runs as an in-process LSP, so it plugs into what's already set up:
-- blink.cmp "lsp" source (completion), K (hover), <leader>ca (code actions).
require("crates").setup({
    lsp = {
        enabled = true,
        actions = true,
        completion = true,
        hover = true,
    },
    completion = {
        crates = { enabled = true }, -- complete crate names under [dependencies]
    },
    popup = { border = "rounded" },
})

vim.api.nvim_create_autocmd("BufRead", {
    pattern = "Cargo.toml",
    callback = function(ev)
        local crates = require("crates")
        local function map(lhs, rhs, desc)
            vim.keymap.set("n", lhs, rhs, { buffer = ev.buf, silent = true, desc = desc })
        end
        map("<leader>cv", crates.show_versions_popup, "Crate versions")
        map("<leader>cf", crates.show_features_popup, "Crate features")
        map("<leader>cd", crates.show_dependencies_popup, "Crate dependencies")
        map("<leader>cu", crates.upgrade_crate, "Upgrade crate")
        map("<leader>cU", crates.upgrade_all_crates, "Upgrade all crates")
        map("<leader>cD", crates.open_documentation, "Open docs.rs")
    end,
})
