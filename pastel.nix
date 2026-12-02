# System-side (NixOS) part of the pastel setup. Import it from configuration.nix:
#
#   imports = [ ./hardware-configuration.nix ./nixos/pastel.nix ];
#
# (and `git add nixos/pastel.nix`, since flakes ignore untracked files)
{ ... }:
{
  # ------------------------------------------------------------------ dark mode
  # Lets Home Manager write the "prefer-dark" setting (home/gtk.nix) that GTK, Firefox,
  # Obsidian and the xdg-desktop-portal read.
  programs.dconf.enable = true;

  # ---------------------------------------------------------------- lock screen
  # Without this, hyprlock has no PAM service and can never accept your password.
  security.pam.services.hyprlock = { };

  # ------------------------------------------------------------------------- Ly
  # Replaces Ly's default white (foreground text, key hints, box border) with pastel pink.
  # Ly >= 1.1 takes 24-bit colours as 0xSSRRGGBB (SS = style byte, 00 = normal).
  # Check your version:  readlink -f $(which ly)   -> .../*-ly-1.1.x/bin/ly
  services.displayManager.ly.settings = {
    fg = "0x00FF7EB6";
    border_fg = "0x00FF7EB6";
  };

  # --------------------------------------------------------------- TTY palette
  # Ly runs on the raw Linux console, which can only show its 16-colour palette (truecolor
  # values are snapped to the nearest entry). Entry 13 below is exactly #ff7eb6, so Ly's pink
  # shows up as the real pastel pink instead of a nearby default colour. The rest is a dark
  # plum + pastel palette so every other TTY looks consistent.
  console.colors = [
    "1d1428" # 0  black  (deep plum, console background)
    "f58aa8" # 1  red
    "8fdcc0" # 2  green
    "f5d58a" # 3  yellow
    "8fb4f0" # 4  blue
    "c3a6ee" # 5  magenta
    "9adfe6" # 6  cyan
    "e6d6f0" # 7  white
    "5f4a7c" # 8  bright black
    "ff9cc4" # 9  bright red
    "a6e8d0" # 10 bright green
    "ffe3a0" # 11 bright yellow
    "a9c7f7" # 12 bright blue
    "ff7eb6" # 13 bright magenta = pastel pink (Ly)
    "b0e8ee" # 14 bright cyan
    "f7e6fb" # 15 bright white
  ];
}
