{ pkgs, ... }:
{
  # Dark cursor: the light theme makes white cursors disappear.
  home.pointerCursor = {
    name = "Bibata-Modern-Classic";
    package = pkgs.bibata-cursors;
    size = 24;
    gtk.enable = true;
    x11.enable = true;
  };

  # For pavucontrol, Firefox chrome, file dialogs.
  gtk = {
    enable = true;
    theme = {
      name = "adw-gtk3";
      package = pkgs.adw-gtk3;
    };
    font = {
      name = "JetBrainsMono Nerd Font";
      size = 11;
    };
  };
}
