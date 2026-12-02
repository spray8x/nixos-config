# LIGHT variant (not imported by default; see palette.nix).
# Pastel palette derived from the wallpaper (lavender #eecaf6, orchid #d186d5, magenta #c957ba).
#
# Light theme. Two tiers of accent colours:
#   * deep colours  -> used for TEXT (all >= 4.5:1 contrast on `base`)
#   * "F" fills     -> pastel colours used for backgrounds, borders, bar chips
#
# Import from a module with:  let p = import ./palette.nix; in ...
#   p.base           -> "#f7e6fb"
#   p.raw.base       -> "f7e6fb"   (no '#', for hyprland rgba() and fish)
let
  c = {
    # surfaces
    base = "#f7e6fb";
    mantle = "#f0d4f6";
    surface = "#e6bfee";
    overlay = "#d9a8e3";

    # text
    text = "#3f2a56";
    subtext = "#5f4a7c";
    muted = "#7d6698";
    onFill = "#3f2a56";

    # deep accents (text)
    pink = "#b82b72";
    magenta = "#9c2f8e";
    purple = "#6f45b8";
    blue = "#36649f";
    green = "#217555";
    orange = "#a44f1c";
    yellow = "#7f5f0f";
    red = "#bd3158";
    cyan = "#1a6e7c";

    # pastel fills (backgrounds, borders)
    pinkF = "#ff7eb6";
    magentaF = "#d65bc0";
    purpleF = "#a779e0";
    lavenderF = "#c3a6ee";
    blueF = "#8fb4f0";
    mintF = "#8fdcc0";
    peachF = "#ffb89a";
    yellowF = "#f5d58a";
    redF = "#f58aa8";
  };
  strip = builtins.substring 1 6;
in
c
// {
  inherit strip;
  raw = builtins.mapAttrs (_: strip) c;
}
