# Keyboard-only Hyprland. Everything below works without touching the mouse.
# Press  SUPER + /  for a searchable list of every bind.
#
#   SUPER                     -> focus / switch           (H J K L or arrows)
#   SUPER + arrows            -> on a FLOATING window: move it (hold to repeat); else focus
#   SUPER + SHIFT + Return    -> master layout: swap the focused window into the master slot
#   SUPER + SHIFT             -> move / send               (window, or into/out of a tab group)
#   SUPER + ALT               -> resize                    (hold to repeat)
#   SUPER + CTRL              -> nudge a floating window   (hold to repeat)
#
# Media / brightness / volume keys stay in hyprland.nix, screenshots in screenshot.nix.
{ pkgs, ... }:
let
  p = import ./palette.nix;
  r = p.raw;

  # raise <class> <command...>: focus the app if it is open, otherwise launch it.
  raise = pkgs.writeShellApplication {
    name = "hypr-raise";
    runtimeInputs = [ pkgs.jq ];
    text = ''
      class="$1"; shift
      if hyprctl -j clients | jq -e --arg c "$class" 'any(.[]; .class == $c)' >/dev/null; then
        hyprctl dispatch focuswindow "class:^($class)$"
      else
        hyprctl dispatch exec -- "$@"
      fi
    '';
  };

  # Jump between the tiled layer and the floating layer of the current workspace.
  floatFocus = pkgs.writeShellApplication {
    name = "hypr-float-focus";
    runtimeInputs = [ pkgs.jq ];
    text = ''
      if [ "$(hyprctl -j activewindow | jq -r '.floating')" = "true" ]; then
        hyprctl dispatch focuswindow tiled
      else
        hyprctl dispatch focuswindow floating
      fi
    '';
  };

  # SUPER + arrow: move the window if it is floating, otherwise move focus.
  arrow = pkgs.writeShellApplication {
    name = "hypr-arrow";
    runtimeInputs = [ pkgs.jq ];
    text = ''
      case "$1" in
        l) step="-40 0" ;; r) step="40 0" ;; u) step="0 -40" ;; d) step="0 40" ;;
        *) echo "usage: hypr-arrow l|r|u|d" >&2; exit 1 ;;
      esac
      if [ "$(hyprctl -j activewindow | jq -r '.floating')" = "true" ]; then
        hyprctl dispatch moveactive "$step"
      else
        hyprctl dispatch movefocus "$1"
      fi
    '';
  };

  # Switch the tiling layout between dwindle (spiral) and master (one big + stack).
  layoutToggle = pkgs.writeShellApplication {
    name = "hypr-layout-toggle";
    runtimeInputs = [
      pkgs.jq
      pkgs.libnotify
    ];
    text = ''
      cur="$(hyprctl -j getoption general:layout | jq -r '.str')"
      next=dwindle; [ "$cur" = dwindle ] && next=master
      hyprctl keyword general:layout "$next" >/dev/null
      notify-send -a hyprland -t 1500 "Layout: $next"
    '';
  };

  # SUPER + / : every bind, rendered from Hyprland itself so it never goes stale.
  cheatsheet = pkgs.writeShellApplication {
    name = "hypr-keys";
    runtimeInputs = [
      pkgs.jq
      pkgs.util-linux
    ];
    text = ''
      hyprctl -j binds | jq -r '
        .[] | select(.mouse | not) |
        [ (if .modmask / 64 % 2 >= 1 then "SUPER" else empty end),
          (if .modmask / 4  % 2 >= 1 then "CTRL"  else empty end),
          (if .modmask / 8  % 2 >= 1 then "ALT"   else empty end),
          (if .modmask      % 2 >= 1 then "SHIFT" else empty end),
          .key ] as $k
        | "\($k | join(" + "))\t\(.dispatcher) \(.arg)"' \
      | column -t -s "$(printf '\t')" \
      | wofi --dmenu --prompt "keys" --width 760 --height 560 >/dev/null || true
    '';
  };

  dirs = {
    H = "l";
    J = "d";
    K = "u";
    L = "r";
    left = "l";
    down = "d";
    up = "u";
    right = "r";
  };
  perDir = f: builtins.concatLists (builtins.attrValues (builtins.mapAttrs f dirs));

  resizeStep = {
    l = "-40 0";
    r = "40 0";
    u = "0 -40";
    d = "0 40";
  };
in
{
  home.packages = [
    raise
    arrow
    floatFocus
    layoutToggle
    cheatsheet
  ];

  wayland.windowManager.hyprland.settings = {
    # ------------------------------------------------------- hide the mouse
    cursor = {
      hide_on_key_press = true; # vanishes the moment you type
      inactive_timeout = 3; # and after 3 s of not moving
    };

    # ------------------------------------------------------ tab groups look
    group = {
      "col.border_active" = "rgba(${r.pinkF}ff)";
      "col.border_inactive" = "rgba(${r.overlay}aa)";
      groupbar = {
        font_family = "JetBrainsMono Nerd Font";
        font_size = 11;
        height = 18;
        gradients = true;
        "col.active" = "rgba(${r.pinkF}ee)";
        "col.inactive" = "rgba(${r.surface}dd)";
        text_color = "rgba(${r.onFill}ff)";
      };
    };

    # ------------------------------------------------------------------ binds
    bind = [
      # apps
      "$mod, Return, exec, $terminal"
      "$mod, D, exec, $menu"
      "$mod, B, exec, hypr-raise firefox firefox" # focus Firefox, or open it
      "$mod SHIFT, B, exec, firefox --new-window"
      "$mod, O, exec, hypr-raise obsidian obsidian" # focus Obsidian, or open it
      "$mod, slash, exec, hypr-keys" # cheat sheet

      # session
      "$mod, Q, killactive"
      "$mod SHIFT, E, exit"
      "$mod, X, exec, pidof hyprlock || hyprlock"
      "$mod, N, exec, makoctl dismiss"
      "$mod SHIFT, N, exec, makoctl restore"

      # floating
      "$mod, V, togglefloating"
      "$mod SHIFT, V, exec, hyprctl --batch 'dispatch togglefloating; dispatch resizeactive exact 60% 65%; dispatch centerwindow'"
      "$mod, C, centerwindow"
      "$mod, space, exec, hypr-float-focus" # hop between floating and tiled windows
      "$mod SHIFT, P, pin" # floating window follows you to every workspace

      # views
      "$mod, F, fullscreen, 0" # real fullscreen
      "$mod SHIFT, F, fullscreen, 1" # maximise, keep bar + gaps
      "$mod, M, exec, hypr-layout-toggle" # dwindle <-> master
      "$mod, T, layoutmsg, togglesplit" # dwindle: flip split direction
      "$mod, H, movefocus, l"
      "$mod, J, movefocus, d"
      "$mod, K, movefocus, u"
      "$mod, L, movefocus, r"
      "$mod, P, pseudo" # dwindle: keep window's own size inside its tile
      "$mod SHIFT, Return, layoutmsg, swapwithmaster master" # master: promote focused window
      "$mod CTRL, Return, layoutmsg, focusmaster" # master: jump to the master window

      # focus cycling (includes floating windows)
      "$mod, Tab, cyclenext"
      "$mod, Tab, bringactivetotop"
      "$mod SHIFT, Tab, cyclenext, prev"
      "$mod SHIFT, Tab, bringactivetotop"

      # tabs (Hyprland groups). SUPER+SHIFT+direction pushes a window into / out of a group.
      "$mod, G, togglegroup"
      "$mod, period, changegroupactive, f" # next tab
      "$mod, comma, changegroupactive, b" # previous tab
      "$mod CTRL, G, lockactivegroup, toggle"

      # workspaces
      "$mod, 0, workspace, 10"
      "$mod SHIFT, 0, movetoworkspace, 10"
      "$mod, bracketright, workspace, r+1"
      "$mod, bracketleft, workspace, r-1"
      "$mod SHIFT, bracketright, movetoworkspace, r+1"
      "$mod SHIFT, bracketleft, movetoworkspace, r-1"
      "$mod, grave, workspace, previous" # back-and-forth
      "$mod, S, togglespecialworkspace, scratch" # scratchpad
      "$mod CTRL, S, movetoworkspace, special:scratch"
    ]
    # focus / move-or-tab, for HJKL and arrows
    ++ perDir (
      key: d: [
        "$mod SHIFT, ${key}, movewindoworgroup, ${d}"
      ]
    )
    # 1-9: go to / send to
    ++ builtins.concatLists (
      builtins.genList (
        i:
        let
          ws = toString (i + 1);
        in
        [
          "$mod, ${ws}, workspace, ${ws}"
          "$mod SHIFT, ${ws}, movetoworkspace, ${ws}"
          "$mod CTRL, ${ws}, movetoworkspacesilent, ${ws}" # send without following
        ]
      ) 9
    );

    # held keys repeat: resize any window, nudge floating windows
    binde =
      # SUPER + arrows: move floating window, or focus if tiled.
      [
        "$mod, left, exec, hypr-arrow l"
        "$mod, down, exec, hypr-arrow d"
        "$mod, up, exec, hypr-arrow u"
        "$mod, right, exec, hypr-arrow r"
      ]
      ++ perDir (
        key: d: [
          "$mod ALT, ${key}, resizeactive, ${resizeStep.${d}}"
          "$mod CTRL, ${key}, moveactive, ${resizeStep.${d}}"
        ]
      );

    # mouse: SUPER + left-drag moves (floating or tiled), SUPER + right-drag resizes
    bindm = [
      "$mod, mouse:272, movewindow"
      "$mod, mouse:273, resizewindow"
    ];
  };
}
