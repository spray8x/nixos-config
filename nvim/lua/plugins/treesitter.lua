-- nvim-treesitter had a full rewrite: the `main` branch needs Neovim >= 0.12 and
-- tree-sitter-cli >= 0.26.1, while the frozen `master` branch is for Neovim 0.11.
-- This spec picks the right one automatically, so it keeps working after nixpkgs updates.
local use_main = vim.fn.has("nvim-0.12") == 1

local parsers = {
  "bash", "c", "cpp", "cmake", "css", "diff", "dockerfile", "git_config", "gitcommit",
  "go", "gomod", "gosum", "gowork", "html", "json", "lua", "luadoc", "make", "markdown",
  "markdown_inline", "nix", "python", "query", "regex", "sql", "toml", "vim", "vimdoc",
  "yaml", "zig",
}

return {
  {
    "nvim-treesitter/nvim-treesitter",
    branch = use_main and "main" or "master",
    lazy = false, -- the plugin does not support lazy-loading
    build = ":TSUpdate",
    config = function()
      if use_main then
        require("nvim-treesitter").install(parsers)
        vim.api.nvim_create_autocmd("FileType", {
          group = vim.api.nvim_create_augroup("pastel_treesitter", { clear = true }),
          callback = function(args)
            if pcall(vim.treesitter.start, args.buf) then
              vim.bo[args.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
            end
          end,
        })
      else
        require("nvim-treesitter.configs").setup({
          ensure_installed = parsers,
          highlight = { enable = true },
          indent = { enable = true },
        })
      end
    end,
  },
}
