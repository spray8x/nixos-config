{ ... }:
let
  p = import ./palette.nix;
in
{
  # ---------------------------------------------------------------- btop
  # theme_background = false lets the translucent kitty show through.
  programs.btop = {
    enable = true;
    settings = {
      color_theme = "pastel";
      theme_background = false;
      rounded_corners = true;
      vim_keys = true;
      graph_symbol = "braille";
      update_ms = 1000;
    };
  };

  xdg.configFile."btop/themes/pastel.theme".text = ''
    theme[main_bg]="${p.base}"
    theme[main_fg]="${p.text}"
    theme[title]="${p.pink}"
    theme[hi_fg]="${p.magenta}"
    theme[selected_bg]="${p.surface}"
    theme[selected_fg]="${p.text}"
    theme[inactive_fg]="${p.muted}"
    theme[graph_text]="${p.subtext}"
    theme[meter_bg]="${p.surface}"
    theme[proc_misc]="${p.purple}"

    theme[cpu_box]="${p.pinkF}"
    theme[mem_box]="${p.lavenderF}"
    theme[net_box]="${p.blueF}"
    theme[proc_box]="${p.purpleF}"
    theme[div_line]="${p.overlay}"

    theme[temp_start]="${p.mintF}"
    theme[temp_mid]="${p.yellowF}"
    theme[temp_end]="${p.redF}"

    theme[cpu_start]="${p.lavenderF}"
    theme[cpu_mid]="${p.purpleF}"
    theme[cpu_end]="${p.pinkF}"

    theme[free_start]="${p.mintF}"
    theme[free_mid]="${p.mintF}"
    theme[free_end]="${p.green}"

    theme[cached_start]="${p.blueF}"
    theme[cached_mid]="${p.blueF}"
    theme[cached_end]="${p.blue}"

    theme[available_start]="${p.peachF}"
    theme[available_mid]="${p.peachF}"
    theme[available_end]="${p.orange}"

    theme[used_start]="${p.lavenderF}"
    theme[used_mid]="${p.purpleF}"
    theme[used_end]="${p.pink}"

    theme[download_start]="${p.mintF}"
    theme[download_mid]="${p.blueF}"
    theme[download_end]="${p.purple}"

    theme[upload_start]="${p.peachF}"
    theme[upload_mid]="${p.pinkF}"
    theme[upload_end]="${p.magenta}"
  '';

  # ------------------------------------------------------------ fastfetch
  # Colours are raw ANSI RGB: 38;2;R;G;B  (pink #b82b72, purple #6f45b8, magenta #9c2f8e)
  programs.fastfetch = {
    enable = true;
    settings = {
      logo = {
        source = "nixos_small";
        color = {
          "1" = "38;2;184;43;114";
          "2" = "38;2;111;69;184";
        };
        padding = {
          right = 3;
        };
      };
      display = {
        separator = "  ";
        color = {
          keys = "38;2;111;69;184";
          title = "38;2;184;43;114";
        };
      };
      modules = [
        "title"
        "separator"
        "os"
        "host"
        "kernel"
        "uptime"
        "packages"
        "shell"
        "wm"
        "terminal"
        "cpu"
        "gpu"
        "memory"
        "disk"
      ];
    };
  };

  # -------------------------------------------------------------- lazygit
  programs.lazygit = {
    enable = true;
    settings.gui = {
      nerdFontsVersion = "3";
      showRandomTip = false;
      theme = {
        activeBorderColor = [
          p.pinkF
          "bold"
        ];
        inactiveBorderColor = [ p.overlay ];
        searchingActiveBorderColor = [
          p.yellowF
          "bold"
        ];
        optionsTextColor = [ p.purple ];
        selectedLineBgColor = [ p.surface ];
        inactiveViewSelectedLineBgColor = [ p.mantle ];
        cherryPickedCommitFgColor = [ p.purple ];
        cherryPickedCommitBgColor = [ p.surface ];
        markedBaseCommitFgColor = [ p.blue ];
        markedBaseCommitBgColor = [ p.surface ];
        unstagedChangesColor = [ p.red ];
        defaultFgColor = [ p.text ];
      };
    };
  };

  # ------------------------------------------------------------------ k9s
  programs.k9s = {
    enable = true;
    settings.k9s.ui.skin = "pastel";
    skins.pastel = {
      k9s = {
        body = {
          fgColor = p.text;
          bgColor = "default";
          logoColor = p.pink;
        };
        prompt = {
          fgColor = p.text;
          bgColor = "default";
          suggestColor = p.muted;
        };
        info = {
          fgColor = p.purple;
          sectionColor = p.text;
        };
        dialog = {
          fgColor = p.text;
          bgColor = "default";
          buttonFgColor = p.text;
          buttonBgColor = p.surface;
          buttonFocusFgColor = p.text;
          buttonFocusBgColor = p.pinkF;
          labelFgColor = p.pink;
          fieldFgColor = p.text;
        };
        frame = {
          border = {
            fgColor = p.overlay;
            focusColor = p.pinkF;
          };
          menu = {
            fgColor = p.text;
            keyColor = p.pink;
            numKeyColor = p.purple;
          };
          crumbs = {
            fgColor = p.text;
            bgColor = p.surface;
            activeColor = p.pinkF;
          };
          status = {
            newColor = p.blue;
            modifyColor = p.purple;
            addColor = p.green;
            errorColor = p.red;
            highlightColor = p.orange;
            killColor = p.muted;
            completedColor = p.muted;
          };
          title = {
            fgColor = p.text;
            bgColor = "default";
            highlightColor = p.pink;
            counterColor = p.purple;
            filterColor = p.magenta;
          };
        };
        views = {
          table = {
            fgColor = p.text;
            bgColor = "default";
            cursorFgColor = p.text;
            cursorBgColor = p.surface;
            markColor = p.orange;
            header = {
              fgColor = p.purple;
              bgColor = "default";
              sorterColor = p.pink;
            };
          };
          yaml = {
            keyColor = p.purple;
            colonColor = p.muted;
            valueColor = p.text;
          };
          logs = {
            fgColor = p.text;
            bgColor = "default";
            indicator = {
              fgColor = p.pink;
              bgColor = "default";
              toggleOnColor = p.green;
              toggleOffColor = p.muted;
            };
          };
        };
      };
    };
  };
}
