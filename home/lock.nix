{ ... }:
let
  p = import ./palette.nix;
  r = p.raw;
  # Same (git-tracked) wallpaper as the desktop, blurred behind the clock.
  wall = ../wallpapers/anime-cloud.jpg; # wallhaven.cc/w/yqkl97
  font = "JetBrainsMono Nerd Font";
in
{
  # NOTE: hyprlock can only unlock if the NixOS side has a PAM entry:
  #   security.pam.services.hyprlock = { };   (already in nixos/pastel.nix)
  programs.hyprlock = {
    enable = true;
    settings = {
      general = {
        hide_cursor = true;
        grace = 0;
      };

      background = [
        {
          path = "${wall}";
          blur_passes = 3;
          blur_size = 6;
          brightness = 1.0;
        }
      ];

      input-field = [
        {
          monitor = "";
          size = "320, 56";
          position = "0, -90";
          halign = "center";
          valign = "center";
          rounding = 18;
          outline_thickness = 2;
          dots_size = 0.25;
          dots_spacing = 0.35;
          dots_center = true;
          fade_on_empty = false;
          font_family = font;
          outer_color = "rgb(${r.pinkF})";
          inner_color = "rgba(${r.base}f0)";
          font_color = "rgb(${r.text})";
          check_color = "rgb(${r.mintF})";
          fail_color = "rgb(${r.redF})";
          capslock_color = "rgb(${r.yellowF})";
          placeholder_text = "<i>password</i>";
          fail_text = "<i>$FAIL</i> ($ATTEMPTS)";
        }
      ];

      label = [
        {
          monitor = "";
          text = "$TIME";
          color = "rgb(${r.text})";
          font_size = 96;
          font_family = font;
          position = "0, 150";
          halign = "center";
          valign = "center";
        }
        {
          monitor = "";
          text = "cmd[update:3600000] date +\"%A, %d %B\"";
          color = "rgb(${r.pink})";
          font_size = 22;
          font_family = font;
          position = "0, 70";
          halign = "center";
          valign = "center";
        }
      ];
    };
  };

  # Locks after 7 min idle, screen off after 8, dims after 4, and locks before suspend.
  # Check it is running with:  systemctl --user status hypridle
  services.hypridle = {
    enable = true;
    settings = {
      general = {
        lock_cmd = "pidof hyprlock || hyprlock";
        before_sleep_cmd = "loginctl lock-session";
        after_sleep_cmd = "hyprctl dispatch dpms on";
      };
      listener = [
        {
          timeout = 240;
          on-timeout = "brightnessctl -s set 15%";
          on-resume = "brightnessctl -r";
        }
        {
          timeout = 420;
          on-timeout = "loginctl lock-session";
        }
        {
          timeout = 480;
          on-timeout = "hyprctl dispatch dpms off";
          on-resume = "hyprctl dispatch dpms on";
        }
      ];
    };
  };
}
