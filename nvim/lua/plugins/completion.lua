return {
  {
    "saghen/blink.cmp",
    version = "1.*",
    event = { "InsertEnter", "CmdlineEnter" },
    opts = {
      -- <CR> accepts, <C-n>/<C-p> or <Tab>/<S-Tab> move, <C-e> closes, <C-Space> opens
      keymap = { preset = "enter" },
      appearance = { nerd_font_variant = "mono" },
      completion = {
        documentation = { auto_show = true, auto_show_delay_ms = 250 },
        menu = { border = "rounded" },
      },
      signature = { enabled = true },
      sources = { default = { "lsp", "path", "snippets", "buffer" } },
      -- Lua fuzzy matcher: no prebuilt Rust binary to download, so nothing to break on NixOS.
      fuzzy = { implementation = "lua" },
    },
  },
}
