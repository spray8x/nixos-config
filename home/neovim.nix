{ pkgs, ... }:
{
  # Tooling for the Neovim config in ../nvim.
  # Language servers and formatters come from Nix, NOT Mason: Mason downloads generic
  # Linux binaries that usually don't run on NixOS.
  #
  # If a rebuild ever says  attribute 'xyz' missing  for one of these, delete that line.
  home.packages = with pkgs; [
    # treesitter parsers are compiled on first start
    gcc
    gnumake
    tree-sitter

    # language servers
    lua-language-server
    pyright
    gopls
    zls
    clang-tools # clangd + clang-format
    nixd
    bash-language-server
    yaml-language-server
    vscode-langservers-extracted # json, html, css

    # formatters (used by conform.nvim)
    stylua
    ruff
    gotools # goimports
    gofumpt
    shfmt
    nixfmt-rfc-style
  ];
}
