local opt = vim.opt

-- UI
opt.number = true
opt.relativenumber = true
opt.signcolumn = "yes"
opt.cursorline = true
opt.termguicolors = true
opt.scrolloff = 8
opt.sidescrolloff = 8
opt.wrap = false
opt.showmode = false -- lualine shows the mode
opt.laststatus = 3 -- one global statusline
opt.pumheight = 12
opt.list = true
opt.listchars = { tab = "» ", trail = "·", nbsp = "␣" }
opt.fillchars = { eob = " " }
opt.splitright = true
opt.splitbelow = true
pcall(function()
  vim.o.winborder = "rounded" -- Neovim 0.11: rounded floating windows everywhere
end)

-- editing
opt.expandtab = true
opt.shiftwidth = 2
opt.tabstop = 2
opt.softtabstop = 2
opt.smartindent = true
opt.ignorecase = true
opt.smartcase = true
opt.inccommand = "split"
opt.confirm = true
opt.virtualedit = "block"
opt.completeopt = { "menu", "menuone", "noselect" }

-- files / performance
opt.undofile = true
opt.swapfile = false
opt.updatetime = 250
opt.timeoutlen = 300
opt.clipboard = "unnamedplus" -- wl-clipboard is installed
opt.mouse = "a"

-- folds (treesitter-based, all open by default)
opt.foldmethod = "expr"
opt.foldexpr = "v:lua.vim.treesitter.foldexpr()"
opt.foldlevel = 99
opt.foldlevelstart = 99
