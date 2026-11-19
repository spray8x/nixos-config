{ pkgs, ... }:
let
  p = import ./palette.nix;
  r = p.raw;
  # Flakes only see git-tracked files: `git add wallpapers/pastel.jpg` before rebuilding.
  wall = ../wallpapers/pastel.jpg;
in
{
  wayland.windowManager.hyprland = {
    enable = true;
    package = null; # Hyprland itself comes from the NixOS module
    portalPackage = null;

    settings = {
      "$mod" = "SUPER";
      "$terminal" = "kitty";
      "$menu" = "wofi --show drun";

      monitor = ",preferred,auto,1";

      exec-once = [
        "waybar"
        "mako"
        "swww-daemon"
        "sleep 1 && swww img ${wall} --transition-type grow --transition-duration 1.2"
      ];

      input = {
        kb_layout = "us";
        follow_mouse = 1;
        touchpad = {
          natural_scroll = true;
          tap-to-click = true;
          disable_while_typing = true;
        };
      };

      general = {
        gaps_in = 5;
        gaps_out = 12;
        border_size = 2;
        "col.active_border" = "rgba(${r.pinkF}ff) rgba(${r.purpleF}ff) 45deg";
        "col.inactive_border" = "rgba(${r.overlay}aa)";
        resize_on_border = true;
        layout = "dwindle";
      };

      decoration = {
        rounding = 14;
        active_opacity = 1.0;
        inactive_opacity = 0.94;
        blur = {
          enabled = true;
          size = 8;
          passes = 3;
          noise = 0.02;
          brightness = 1.05;
          vibrancy = 0.2;
        };
        shadow = {
          enabled = true;
          range = 20;
          render_power = 3;
          color = "rgba(${r.magentaF}40)";
        };
      };

      animations = {
        enabled = true;
        bezier = [ "ease, 0.25, 0.8, 0.25, 1" ];
        animation = [
          "windows, 1, 5, ease, popin 85%"
          "fade, 1, 5, ease"
          "workspaces, 1, 5, ease, slide"
        ];
      };

      dwindle = {
        pseudotile = true;
        preserve_split = true;
      };

      misc = {
        disable_hyprland_logo = true;
        disable_splash_rendering = true;
        force_default_wallpaper = 0;
        vfr = true;
        # safety net: if hyprlock ever crashes, a new locker can be started from a TTY
        allow_session_lock_restore = true;
      };

      bind = [
        "$mod, Return, exec, $terminal"
        "$mod, D, exec, $menu"
        "$mod, Q, killactive"
        "$mod SHIFT, E, exit"
        "$mod, F, fullscreen"
        "$mod, V, togglefloating"

        "$mod, H, movefocus, l"
        "$mod, L, movefocus, r"
        "$mod, K, movefocus, u"
        "$mod, J, movefocus, d"

        "$mod SHIFT, H, movewindow, l"
        "$mod SHIFT, L, movewindow, r"
        "$mod SHIFT, K, movewindow, u"
        "$mod SHIFT, J, movewindow, d"

        "$mod, X, exec, pidof hyprlock || hyprlock"
        "$mod, N, exec, makoctl dismiss"
        "$mod SHIFT, N, exec, makoctl restore"

        ", Print, exec, grim -g \"$(slurp)\" - | wl-copy"
        "SHIFT, Print, exec, grim - | wl-copy"
      ]
      ++ (builtins.concatLists (
        builtins.genList (
          i:
          let
            ws = toString (i + 1);
          in
          [
            "$mod, ${ws}, workspace, ${ws}"
            "$mod SHIFT, ${ws}, movetoworkspace, ${ws}"
          ]
        ) 9
      ));

      bindm = [
        "$mod, mouse:272, movewindow"
        "$mod, mouse:273, resizewindow"
      ];

      # repeat while held
      bindel = [
        ", XF86AudioRaiseVolume, exec, wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+"
        ", XF86AudioLowerVolume, exec, wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"
        ", XF86MonBrightnessUp, exec, brightnessctl set 5%+"
        ", XF86MonBrightnessDown, exec, brightnessctl set 5%-"
      ];

      # work on the lock screen too
      bindl = [
        ", XF86AudioMute, exec, wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"
        ", XF86AudioMicMute, exec, wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"
        ", XF86AudioPlay, exec, playerctl play-pause"
        ", XF86AudioNext, exec, playerctl next"
        ", XF86AudioPrev, exec, playerctl previous"
      ];
    };
  };
}
