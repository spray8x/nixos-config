# Now-playing widget for kew: cover art, song info, progress bar and synced lyrics.
#
#   SUPER + SHIFT + M    show / hide the widget
#   SUPER + drag         move it (SUPER + right-drag resizes); kept across hide/show
#
# Inside it:  space play/pause · n/p next/prev · ←/→ seek · +/- volume
#             l lyrics-only · ? key hints · o open kew · q hide
#             click the bar to seek, click the cover to pause, scroll for volume
#
# Lyrics: the .lrc next to the song in ~/Music, else looked up once on lrclib.net
# and cached in ~/.cache/music-widget/lyrics.
{ pkgs, ... }:
let
  py = pkgs.python3.withPackages (ps: [ ps.pillow ]);

  palette = import ./palette.nix;
  colours = builtins.removeAttrs palette [ "raw" "strip" ];

  music-widget-ui = pkgs.writeScriptBin "music-widget-ui" (
    "#!${py}/bin/python3 -I\n"
    + "PALETTE = ${builtins.toJSON colours}\n"
    + "PLAYERCTL = \"${pkgs.playerctl}/bin/playerctl\"\n"
    + "KEW = \"${pkgs.kew}/bin/kew\"\n"
    + builtins.readFile ./music/music.py
  );

  # Toggle. Hiding remembers where you dragged/resized it; showing restores that.
  music-widget = pkgs.writeShellApplication {
    name = "music-widget";
    runtimeInputs = with pkgs; [ jq kitty util-linux coreutils ];
    text = ''
      geo="''${XDG_STATE_HOME:-$HOME/.local/state}/music-widget/geometry"
      mkdir -p "$(dirname "$geo")"
      win() { hyprctl clients -j | jq -c '[.[] | select(.class == "music-widget")][0] // empty'; }

      w="$(win)"
      if [ -n "$w" ]; then
        jq -r '"\(.at[0]) \(.at[1]) \(.size[0]) \(.size[1])"' <<<"$w" > "$geo"
        hyprctl dispatch closewindow "address:$(jq -r .address <<<"$w")" >/dev/null
        exit 0
      fi

      setsid -f kitty --class music-widget --title music \
        -o font_size=11 -o background_opacity=0.78 -o window_padding_width=12 \
        -o confirm_os_window_close=0 -o remember_window_size=no \
        ${music-widget-ui}/bin/music-widget-ui >/dev/null 2>&1

      if [ -s "$geo" ]; then
        read -r x y wd ht < "$geo"
        for _ in $(seq 40); do
          w="$(win)"
          if [ -n "$w" ]; then
            a="address:$(jq -r .address <<<"$w")"
            hyprctl dispatch resizewindowpixel "exact $wd $ht,$a" >/dev/null
            hyprctl dispatch movewindowpixel "exact $x $y,$a" >/dev/null
            break
          fi
          sleep 0.05
        done
      fi
    '';
  };

  cls = "class:^(music-widget)$";
in
{
  home.packages = [ music-widget music-widget-ui ];

  wayland.windowManager.hyprland.settings = {
    bind = [ "$mod SHIFT, M, exec, music-widget" ];
    # Floating card in the bottom-right, on every workspace, never steals focus
    # when it opens (click it to use the keys).
    windowrule = [
      "float, ${cls}"
      "pin, ${cls}"
      "size 460 520, ${cls}"
      "move 100%-w-12 100%-w-12, ${cls}"
      "noinitialfocus, ${cls}"
      "noshadow, ${cls}"
      "noborder, ${cls}"
    ];
  };
}
