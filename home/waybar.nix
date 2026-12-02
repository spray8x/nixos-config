{ ... }:
let
  p = import ./palette.nix;
in
{
  programs.waybar = {
    enable = true;

    # Text labels on purpose: swap in icons/widgets later without touching the layout.
    settings = {
      mainBar = {
        layer = "top";
        position = "top";
        height = 36;
        margin-top = 8;
        margin-left = 12;
        margin-right = 12;
        spacing = 6;

        modules-left = [
          "hyprland/workspaces"
          "hyprland/window"
        ];
        modules-center = [ "clock" ];
        modules-right = [
          "tray"
          "pulseaudio"
          "network"
          "cpu"
          "memory"
          "battery"
        ];

        "hyprland/workspaces" = {
          format = "{icon}";
          format-icons = {
            default = "○";
            active = "●";
            urgent = "!";
          };
          persistent-workspaces = {
            "*" = 5;
          };
          on-click = "activate";
        };

        "hyprland/window" = {
          max-length = 42;
          separate-outputs = true;
        };

        clock = {
          format = "{:%H:%M}";
          format-alt = "{:%A, %d %B %Y}";
          tooltip-format = "<tt>{calendar}</tt>";
        };

        cpu = {
          interval = 2;
          format = "cpu {usage}%";
        };

        memory = {
          interval = 5;
          format = "mem {percentage}%";
        };

        pulseaudio = {
          format = "vol {volume}%";
          format-muted = "muted";
          scroll-step = 5;
          on-click = "kitty --class pulsemixer -e pulsemixer";
        };

        network = {
          format-wifi = "{essid} {signalStrength}%";
          format-ethernet = "eth";
          format-disconnected = "offline";
          tooltip-format = "{ifname}: {ipaddr}";
        };

        battery = {
          states = {
            warning = 25;
            critical = 12;
          };
          format = "bat {capacity}%";
          format-charging = "chg {capacity}%";
          format-full = "full";
        };

        tray = {
          spacing = 8;
        };
      };
    };

    style = ''
      * {
        font-family: "JetBrainsMono Nerd Font";
        font-size: 13px;
        font-weight: 600;
        border: none;
        border-radius: 0;
        min-height: 0;
      }

      window#waybar {
        background: transparent;
        color: ${p.text};
      }

      tooltip {
        background: ${p.base};
        border: 2px solid ${p.pinkF};
        border-radius: 12px;
      }
      tooltip label {
        color: ${p.text};
      }

      /* left */
      #workspaces {
        background: alpha(${p.base}, 0.88);
        border-radius: 16px;
        padding: 2px 6px;
        margin: 0 3px;
      }
      #workspaces button {
        padding: 0 6px;
        color: ${p.muted};
        background: transparent;
        border-radius: 12px;
      }
      #workspaces button.active {
        color: ${p.pink};
      }
      #workspaces button.urgent {
        color: ${p.red};
      }
      #workspaces button:hover {
        background: ${p.surface};
        color: ${p.text};
      }

      #window {
        background: alpha(${p.base}, 0.88);
        color: ${p.subtext};
        border-radius: 16px;
        padding: 0 14px;
        margin: 0 3px;
      }
      window#waybar.empty #window {
        background: transparent;
      }

      /* chips */
      #clock,
      #cpu,
      #memory,
      #network,
      #pulseaudio,
      #battery,
      #tray {
        padding: 0 14px;
        margin: 0 3px;
        border-radius: 16px;
        color: ${p.onFill};
      }

      #clock { background: ${p.pinkF}; }
      #cpu { background: ${p.lavenderF}; }
      #memory { background: ${p.blueF}; }
      #pulseaudio { background: ${p.peachF}; }
      #network { background: ${p.mintF}; }
      #battery { background: ${p.mintF}; }
      #tray { background: alpha(${p.base}, 0.88); color: ${p.text}; }

      #pulseaudio.muted { background: ${p.surface}; color: ${p.muted}; }
      #network.disconnected { background: ${p.surface}; color: ${p.muted}; }
      #battery.warning:not(.charging) { background: ${p.yellowF}; }
      #battery.critical:not(.charging) { background: ${p.redF}; }
    '';
  };
}
