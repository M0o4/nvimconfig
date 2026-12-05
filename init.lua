-- ~/.tmux.conf sets XDG_RUNTIME_DIR=~/.local/run, which doesn't exist on a
-- fresh machine; Neovim then fails to start its server socket and plugins
-- calling serverstart() (fzf-lua) crash. Create it before anything loads.
if vim.env.XDG_RUNTIME_DIR and vim.env.XDG_RUNTIME_DIR ~= "" then
    vim.fn.mkdir(vim.env.XDG_RUNTIME_DIR, "p", "0700")
end

require("plugins")
require("lsp")
require("autocmd")
require("config")
require("keymap")

vim.cmd.colorscheme("tokyonight")
