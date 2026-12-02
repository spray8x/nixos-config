{ ... }:
let
  p = import ./palette.nix;
in
{
  programs.kitty = {
    enable = true;
    settings = {
      font_family = "JetBrainsMono Nerd Font";
      font_size = 11.5;

      window_padding_width = 12;
      background_opacity = 0.88;
      cursor_shape = "beam";
      cursor_blink_interval = 0;
      scrollback_lines = 10000;
      enable_audio_bell = false;
      confirm_os_window_close = 0;

      tab_bar_edge = "top";
      tab_bar_style = "powerline";
      tab_powerline_style = "round";
      tab_title_template = " {index} {title} ";

      # base colours
      foreground = p.text;
      background = p.base;
      selection_foreground = p.text;
      selection_background = p.surface;
      cursor = p.pink;
      cursor_text_color = p.base;
      url_color = p.blue;
      active_border_color = p.pinkF;
      inactive_border_color = p.overlay;

      # tabs
      active_tab_foreground = p.onFill;
      active_tab_background = p.pinkF;
      inactive_tab_foreground = p.subtext;
      inactive_tab_background = p.surface;
      tab_bar_background = p.mantle;

      # ANSI 0-7 (pastels, readable on the dark base) and 8-15 (brighter)
      # Matches console.colors in pastel.nix so TTYs and kitty look the same.
      color0 = p.overlay;
      color8 = "#6b5788";
      color1 = p.red;
      color9 = "#ff9cc4";
      color2 = p.green;
      color10 = "#a6e8d0";
      color3 = p.yellow;
      color11 = "#ffe3a0";
      color4 = p.blue;
      color12 = "#a9c7f7";
      color5 = p.purple;
      color13 = p.pinkF;
      color6 = p.cyan;
      color14 = "#b0e8ee";
      color7 = p.subtext;
      color15 = "#f7e6fb";
    };
  };
}
