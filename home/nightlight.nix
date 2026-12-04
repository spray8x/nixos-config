# Yellow light filter (hyprsunset), driven from the keyboard.
#
#   SUPER + Y            toggle on / off
#   SUPER + SHIFT + Y    warmer / stronger   (hold to repeat, down to 1000K = max)
#   SUPER + ALT + Y      cooler / weaker     (hold to repeat, up to 6500K)
#
# Shell:  nightlight toggle | on | off | warmer | cooler | set <K> | status
# The last temperature and on/off state survive reboots (~/.local/state/nightlight).
{ pkgs, ... }:
let
  min = 1000; # hyprsunset's hard floor: the strongest filter it can do
  max = 6500; # ~neutral daylight
  step = 250;
  default = 3500;

  nightlight = pkgs.writeShellApplication {
    name = "nightlight";
    runtimeInputs = with pkgs; [
      hyprsunset
      libnotify
      procps
      coreutils
      util-linux # setsid
    ];
    text = ''
      state="''${XDG_STATE_HOME:-$HOME/.local/state}/nightlight"
      mkdir -p "$state"
      temp="$(cat "$state/temp" 2>/dev/null || echo ${toString default})"
      on="$(cat "$state/on" 2>/dev/null || echo 0)"

      ensure_running() {
        if ! pgrep -x hyprsunset >/dev/null; then
          setsid -f hyprsunset --identity >/dev/null 2>&1
        fi
        for _ in $(seq 30); do
          hyprctl hyprsunset temperature 2>/dev/null | grep -q '^[0-9]' && return
          sleep 0.1
        done
        echo "nightlight: hyprsunset did not start" >&2
        exit 1
      }

      notify() {
        # reuse one notification bubble instead of stacking them
        id="$(cat "$state/nid" 2>/dev/null || echo 0)"
        notify-send -a nightlight -t 1500 -p -r "$id" "$@" > "$state/nid" || true
      }

      apply() {
        ensure_running
        if [ "$on" = 1 ]; then
          hyprctl hyprsunset temperature "$temp" >/dev/null
          pct=$(( (${toString max} - temp) * 100 / (${toString max} - ${toString min}) ))
          notify "Night light  ''${temp}K" "strength ''${pct}%"
        else
          hyprctl hyprsunset identity >/dev/null
          notify "Night light off"
        fi
        echo "$temp" > "$state/temp"
        echo "$on" > "$state/on"
      }

      clamp() {
        t="$1"
        [ "$t" -lt ${toString min} ] && t=${toString min}
        [ "$t" -gt ${toString max} ] && t=${toString max}
        echo "$t"
      }

      case "''${1:-toggle}" in
        toggle) on=$(( 1 - on )); apply ;;
        on) on=1; apply ;;
        off) on=0; apply ;;
        warmer) on=1; temp="$(clamp $(( temp - ${toString step} )))"; apply ;;
        cooler) on=1; temp="$(clamp $(( temp + ${toString step} )))"; apply ;;
        set) on=1; temp="$(clamp "''${2:?usage: nightlight set <kelvin>}")"; apply ;;
        restore) # at login: start hyprsunset, re-apply the filter only if it was on
          ensure_running
          [ "$on" = 1 ] && hyprctl hyprsunset temperature "$temp" >/dev/null || true ;;
        status) [ "$on" = 1 ] && echo "on ''${temp}K" || echo "off (''${temp}K saved)" ;;
        *) echo "usage: nightlight toggle|on|off|warmer|cooler|set <K>|status" >&2; exit 1 ;;
      esac
    '';
  };
in
{
  home.packages = [
    nightlight
    pkgs.hyprsunset
  ];

  wayland.windowManager.hyprland.settings = {
    exec-once = [ "nightlight restore" ];

    bind = [ "$mod, Y, exec, nightlight toggle" ];
    binde = [
      "$mod SHIFT, Y, exec, nightlight warmer"
      "$mod ALT, Y, exec, nightlight cooler"
    ];
  };
}
