-- Language servers are installed by Nix (home/neovim.nix), not Mason.
-- nvim-lspconfig only supplies the default server definitions; Neovim 0.11's built-in
-- vim.lsp.config()/vim.lsp.enable() does the rest.
return {
  {
    "neovim/nvim-lspconfig",
    event = { "BufReadPre", "BufNewFile" },
    dependencies = { "saghen/blink.cmp" },
    config = function()
      vim.diagnostic.config({
        severity_sort = true,
        update_in_insert = false,
        underline = true,
        virtual_text = { prefix = "●", spacing = 2 },
        float = { border = "rounded", source = true },
        signs = {
          text = {
            [vim.diagnostic.severity.ERROR] = "E",
            [vim.diagnostic.severity.WARN] = "W",
            [vim.diagnostic.severity.INFO] = "I",
            [vim.diagnostic.severity.HINT] = "H",
          },
        },
      })

      -- completion capabilities for every server
      vim.lsp.config("*", {
        capabilities = require("blink.cmp").get_lsp_capabilities(),
      })

      vim.lsp.config("lua_ls", {
        settings = {
          Lua = {
            runtime = { version = "LuaJIT" },
            diagnostics = { globals = { "vim" } },
            workspace = { checkThirdParty = false, library = { vim.env.VIMRUNTIME } },
            telemetry = { enable = false },
            hint = { enable = true },
          },
        },
      })

      vim.lsp.config("gopls", {
        settings = {
          gopls = {
            gofumpt = true,
            staticcheck = true,
            analyses = { unusedparams = true, shadow = true },
            hints = { parameterNames = true, assignVariableTypes = true },
          },
        },
      })

      vim.lsp.config("pyright", {
        settings = { python = { analysis = { typeCheckingMode = "standard" } } },
      })

      vim.lsp.config("yamlls", {
        settings = { yaml = { keyOrdering = false } },
      })

      vim.lsp.enable({
        "lua_ls", -- lua-language-server
        "pyright",
        "gopls",
        "zls",
        "clangd",
        "nixd",
        "bashls", -- bash-language-server
        "yamlls", -- yaml-language-server (k8s / compose / CI files)
        "jsonls", -- vscode-langservers-extracted
      })
    end,
  },
}
