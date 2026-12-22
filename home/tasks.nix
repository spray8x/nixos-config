# Task list: ~/notes/tasks.md -> Google Calendar + a pinned terminal widget.
#
#   SUPER + SHIFT + T    show / hide the widget (also starts at login)
#   SUPER + drag         move it (SUPER + right-drag resizes); kept across hide/show
#   SUPER + SHIFT + C    week view in time blocks (h/l weeks, t today, e edit, q quit)
#
# Shell:  tasks | tasks widget | tasks auth | tasks sync [-n]
# Saving tasks.md triggers a sync (systemd path unit); a timer re-syncs every
# 15 min to catch anything missed while offline. Logs: journalctl --user -u tasks-sync
#
# One-time Google setup: create an OAuth "Desktop app" client in Google Cloud
# (Calendar API enabled), save its JSON as ~/.config/tasks-sync/client_secret.json,
# then run `tasks auth`. Only events whose description is "[tasks.md]" are managed.
{ pkgs, config, ... }:
let
  tasksFile = "${config.home.homeDirectory}/notes/tasks.md";

  py = pkgs.python3.withPackages (ps: with ps; [
    google-api-python-client
    google-auth-oauthlib
  ]);

  palette = import ./palette.nix;
  colours = builtins.removeAttrs palette [ "raw" "strip" ];

  # Python reads PALETTE as a dict literal (JSON is valid Python here: only strings).
  tasks = pkgs.writeScriptBin "tasks" (
    "#!${py}/bin/python3 -I\n"
    + "PALETTE = ${builtins.toJSON colours}\n"
    + builtins.readFile ./tasks/tasks.py
  );

  tasks-week = pkgs.writeShellApplication {
    name = "tasks-week";
    runtimeInputs = [ pkgs.kitty ];
    text = ''
      exec kitty --class tasks-week --title "week" -o font_size=10.5 \
        -o confirm_os_window_close=0 -o remember_window_size=no \
        ${tasks}/bin/tasks week "$@"
    '';
  };

  # Toggle. Hiding remembers where you dragged/resized it; showing restores that.
  tasks-widget = pkgs.writeShellApplication {
    name = "tasks-widget";
    runtimeInputs = with pkgs; [ jq kitty util-linux coreutils ];
    text = ''
      geo="''${XDG_STATE_HOME:-$HOME/.local/state}/tasks-sync/widget-geometry"
      mkdir -p "$(dirname "$geo")"
      win() { hyprctl clients -j | jq -c '[.[] | select(.class == "tasks-widget")][0] // empty'; }

      w="$(win)"
      if [ -n "$w" ]; then
        jq -r '"\(.at[0]) \(.at[1]) \(.size[0]) \(.size[1])"' <<<"$w" > "$geo"
        hyprctl dispatch closewindow "address:$(jq -r .address <<<"$w")" >/dev/null
        exit 0
      fi

      setsid -f kitty --class tasks-widget --title tasks \
        -o font_size=11 -o background_opacity=0.72 -o window_padding_width=14 \
        -o confirm_os_window_close=0 -o remember_window_size=no \
        ${tasks}/bin/tasks widget >/dev/null 2>&1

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

  cls = "class:^(tasks-widget)$";
in
{
  home.packages = [ tasks tasks-widget tasks-week ];

  # On save: always confirms with a notification.
  systemd.user.services.tasks-sync = {
    Unit.Description = "Sync ~/notes/tasks.md to Google Calendar";
    Service = {
      Type = "oneshot";
      ExecStartPre = "${pkgs.coreutils}/bin/sleep 2"; # let the editor finish writing
      ExecStart = "${tasks}/bin/tasks sync --announce";
      Environment = [ "PATH=${pkgs.libnotify}/bin" ];
    };
  };

  # Background catch-up: silent unless it actually changes the calendar.
  systemd.user.services.tasks-sync-periodic = {
    Unit.Description = "Periodic tasks.md calendar sync";
    Service = {
      Type = "oneshot";
      ExecStart = "${tasks}/bin/tasks sync";
      Environment = [ "PATH=${pkgs.libnotify}/bin" ];
    };
  };

  systemd.user.paths.tasks-sync = {
    Unit.Description = "Watch tasks.md for changes";
    Path.PathChanged = tasksFile;
    Install.WantedBy = [ "default.target" ];
  };

  systemd.user.timers.tasks-sync = {
    Unit.Description = "Periodic tasks.md calendar sync";
    Timer = {
      Unit = "tasks-sync-periodic.service";
      OnStartupSec = "2min";
      OnUnitActiveSec = "15min";
    };
    Install.WantedBy = [ "timers.target" ];
  };

  wayland.windowManager.hyprland.settings = {
    exec-once = [ "tasks-widget" ];
    bind = [
      "$mod SHIFT, T, exec, tasks-widget"
      "$mod SHIFT, C, exec, tasks-week"
    ];
    # Floating card in the top-right, under waybar, on every workspace.
    # It never steals focus when it opens, but SUPER+drag moves it and
    # SUPER+right-drag resizes it.
    windowrule = [
      "float, ${cls}"
      "pin, ${cls}"
      "size 400 300, ${cls}"
      "move 100%-w-12 56, ${cls}"
      "noinitialfocus, ${cls}"
      "noshadow, ${cls}"
      "noborder, ${cls}"

      # Week view: a big centred floating window.
      "float, class:^(tasks-week)$"
      "size 88% 86%, class:^(tasks-week)$"
      "center, class:^(tasks-week)$"
    ];
  };
}
