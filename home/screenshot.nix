{ pkgs, config, ... }:
let
  dir = "${config.home.homeDirectory}/Pictures/Screenshots";

  # screenshot <region|window|screen|all|edit>
  #   saves to ~/Pictures/Screenshots, copies to clipboard, sends a notification.
  #   "edit" opens the region in satty for annotation (Ctrl+C copies, Ctrl+S saves).
  screenshot = pkgs.writeShellApplication {
    name = "screenshot";
    runtimeInputs = with pkgs; [ grim slurp wl-clipboard jq libnotify satty coreutils ];
    text = ''
      mode="''${1:-region}"
      dir="${dir}"
      mkdir -p "$dir"
      file="$dir/$(date +%Y-%m-%d_%H-%M-%S).png"

      case "$mode" in
        region)
          geom="$(slurp -d)" || exit 0          # Esc cancels quietly
          grim -g "$geom" "$file" ;;
        window)
          geom="$(hyprctl -j activewindow | jq -r '"\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1])"')"
          grim -g "$geom" "$file" ;;
        screen)
          out="$(hyprctl -j monitors | jq -r '.[] | select(.focused) | .name')"
          grim -o "$out" "$file" ;;
        all)
          grim "$file" ;;
        edit)
          geom="$(slurp -d)" || exit 0
          grim -g "$geom" - | satty --filename - \
            --output-filename "$dir/%Y-%m-%d_%H-%M-%S-edit.png" \
            --copy-command wl-copy --early-exit
          exit 0 ;;
        *)
          echo "usage: screenshot <region|window|screen|all|edit>" >&2
          exit 1 ;;
      esac

      wl-copy --type image/png < "$file"
      notify-send -a screenshot -i "$file" "Screenshot saved" "Copied to clipboard\n$(basename "$file")"
    '';
  };
in
{
  home.packages = [ screenshot pkgs.satty ];

  wayland.windowManager.hyprland.settings = {
    bind = [
      ", Print, exec, screenshot region"
      "SHIFT, Print, exec, screenshot screen"
      "CTRL, Print, exec, screenshot window"
      "ALT, Print, exec, screenshot edit"
      # for keyboards without a Print key
      "$mod SHIFT, S, exec, screenshot region"
      "$mod SHIFT, A, exec, screenshot edit"
      "$mod SHIFT, W, exec, screenshot window"
    ];
    # no fade-in on the slurp selection overlay
    layerrule = [ "noanim, selection" ];
  };
}
