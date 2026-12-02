-- mini.nvim: icons, pairs, surround, text objects, indent guide, file explorer, small helpers.
return {
  {
    "echasnovski/mini.nvim",
    version = false,
    lazy = false,
    config = function()
      -- icons (also stands in for nvim-web-devicons, which lualine/telescope look for)
      require("mini.icons").setup()
      MiniIcons.mock_nvim_web_devicons()

      require("mini.pairs").setup()
      require("mini.surround").setup() -- sa / sd / sr
      require("mini.ai").setup({ n_lines = 500 }) -- better a/i text objects
      require("mini.cursorword").setup()
      require("mini.trailspace").setup()

      require("mini.indentscope").setup({
        symbol = "│",
        options = { try_as_border = true },
        draw = { animation = require("mini.indentscope").gen_animation.none() },
      })
      vim.api.nvim_create_autocmd("FileType", {
        pattern = { "help", "lazy", "mason", "minifiles", "terminal", "markdown" },
        callback = function()
          vim.b.miniindentscope_disable = true
        end,
      })

      require("mini.files").setup({
        windows = { preview = true, width_focus = 30, width_preview = 40 },
      })
      vim.keymap.set("n", "<leader>e", function()
        local name = vim.api.nvim_buf_get_name(0)
        require("mini.files").open(name ~= "" and name or nil)
      end, { desc = "File explorer" })

      vim.keymap.set("n", "<leader>cw", function()
        MiniTrailspace.trim()
      end, { desc = "Trim trailing whitespace" })
    end,
  },
}
