{ ... }:
let
  p = import ./palette.nix;
in
{
  programs.wofi = {
    enable = true;
    settings = {
      show = "drun";
      width = 520;
      height = 380;
      location = "center";
      prompt = "run";
      allow_markup = true;
      allow_images = true;
      image_size = 28;
      no_actions = true;
      insensitive = true;
      hide_scroll = true;
      halign = "fill";
      orientation = "vertical";
      content_halign = "fill";
    };

    style = ''
      * {
        font-family: "JetBrainsMono Nerd Font";
        font-size: 14px;
      }

      window {
        margin: 0;
        background: alpha(${p.base}, 0.94);
        border: 2px solid ${p.pinkF};
        border-radius: 18px;
        color: ${p.text};
      }

      #outer-box {
        margin: 10px;
      }

      #input {
        margin: 6px;
        padding: 8px 14px;
        background: ${p.mantle};
        color: ${p.text};
        border: none;
        border-radius: 12px;
        box-shadow: none;
      }
      #input:focus {
        border: 1px solid ${p.pinkF};
      }

      #scroll {
        margin: 4px 6px;
      }

      #entry {
        padding: 6px 10px;
        border-radius: 10px;
        background: transparent;
      }
      #entry:selected {
        background: ${p.pinkF};
        outline: none;
      }

      #text {
        color: ${p.text};
        margin-left: 8px;
      }
      #text:selected {
        color: ${p.onFill};
      }
    '';
  };
}
