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
      active_tab_foreground = p.text;
      active_tab_background = p.pinkF;
      inactive_tab_foreground = p.subtext;
      inactive_tab_background = p.surface;
      tab_bar_background = p.mantle;

      # ANSI 0-7 (deep, readable on the light base) and 8-15 (slightly brighter)
      color0 = "#5f4a7c";
      color8 = "#7d6698";
      color1 = p.red;
      color9 = "#d6446c";
      color2 = p.green;
      color10 = "#288c67";
      color3 = p.yellow;
      color11 = "#a07a1c";
      color4 = p.blue;
      color12 = "#4c7fc0";
      color5 = p.magenta;
      color13 = "#bf48ae";
      color6 = p.cyan;
      color14 = "#2f90a0";
      color7 = "#a58fc0";
      color15 = "#c9b4df";
    };
  };
}
