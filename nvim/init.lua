-- Neovim config (requires Neovim >= 0.11; NixOS 25.11 ships 0.11).
-- Layout:
--   lua/config/    options, keymaps, autocmds, lazy.nvim bootstrap
--   lua/plugins/   one file per area, auto-imported by lazy.nvim
--   lua/pastel/    colourscheme (+ lua/lualine/themes/pastel.lua)

vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

if vim.fn.has("nvim-0.11") == 0 then
  vim.notify("This config needs Neovim >= 0.11", vim.log.levels.ERROR)
  return
end

require("config.options")
require("config.keymaps")
require("config.autocmds")
require("config.lazy")

vim.cmd.colorscheme("pastel")
