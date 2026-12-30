# nixos-config

NixOS flake for my laptop: system configuration, home-manager modules and a few custom tools.

![Desktop](screenshots/desktop.png)

![Launcher](screenshots/launcher.png)

## Stack

- NixOS 25.11 with flakes and home-manager
- Hyprland (Wayland compositor), Waybar, wofi, hyprlock, mako
- kitty terminal, fish shell, Neovim configured in Lua with LSP, Treesitter and Telescope
- One shared colour palette (`home/palette.nix`) used by every component, with a light variant

## Layout

```
flake.nix                 inputs and system definition
configuration.nix         system: boot, users, services, power management
home.nix                  home-manager entry point
home/                     one module per component (hyprland, waybar, keybinds, shell, ...)
home/tasks/tasks.py       task sync tool
home/music/music.py       now-playing widget
nvim/                     Neovim configuration
```

## Custom tools

**tasks** - Reads tasks and recurring blocks from a Markdown file and syncs them to Google Calendar through the Calendar API (OAuth). Includes a terminal week view and a live "today" widget. Credentials are stored outside the repository.

**music widget** - Terminal now-playing panel for the kew music player over MPRIS. Shows cover art through the kitty graphics protocol, synced lyrics from local `.lrc` files or lrclib.net, and supports seeking and volume control with keyboard and mouse.

Both are packaged by their Nix modules (`home/tasks.nix`, `home/music.nix`) and bound to Hyprland keybinds.

## Rebuilding

```bash
sudo nixos-rebuild switch --flake .#nixos
```

Press `SUPER + /` for a searchable list of keybinds.
