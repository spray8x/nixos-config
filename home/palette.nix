# Dark pastel palette: deep plum surfaces (same #1d1428 as the TTY / Ly console in
# pastel.nix) with the wallpaper's pastels as accents.
#
# The previous light theme lives in palette-light.nix (same keys). To go back to it,
# swap the file contents or change the imports to `import ./palette-light.nix`.
#
# Two tiers of accent colours:
#   * text accents  -> bright pastels used for TEXT (all >= 7:1 on `base`)
#   * "F" fills     -> pastel colours used for backgrounds, borders, bar chips
#   * onFill        -> text colour to put ON a pastel fill (dark, since fills are light)
#
# Import from a module with:  let p = import ./palette.nix; in ...
#   p.base           -> "#1d1428"
#   p.raw.base       -> "1d1428"   (no '#', for hyprland rgba() and fish)
let
  c = {
    # surfaces
    base = "#1d1428";
    mantle = "#170f20";
    surface = "#2e2140";
    overlay = "#4a3863";

    # text
    text = "#ecdff5";
    subtext = "#c9b4df";
    muted = "#9a85b3";
    onFill = "#1d1428";

    # text accents
    pink = "#ff8fc6";
    magenta = "#e58ad8";
    purple = "#c3a6ee";
    blue = "#8fb4f0";
    green = "#8fdcc0";
    orange = "#ffb89a";
    yellow = "#f5d58a";
    red = "#f58aa8";
    cyan = "#9adfe6";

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
