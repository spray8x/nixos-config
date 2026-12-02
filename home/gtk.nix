{ pkgs, ... }:
{
  # Light cursor: stays visible on the dark theme.
  home.pointerCursor = {
    name = "Bibata-Modern-Ice";
    package = pkgs.bibata-cursors;
    size = 24;
    gtk.enable = true;
    x11.enable = true;
  };

  # Dark GTK everywhere: pavucontrol, Firefox menus + file/print dialogs, Steam and
  # Obsidian file pickers, the xdg-desktop-portal file chooser.
  gtk = {
    enable = true;
    theme = {
      name = "adw-gtk3-dark";
      package = pkgs.adw-gtk3;
    };
    iconTheme = {
      name = "Papirus-Dark";
      package = pkgs.papirus-icon-theme;
    };
    font = {
      name = "JetBrainsMono Nerd Font";
      size = 11;
    };
    gtk3.extraConfig.gtk-application-prefer-dark-theme = 1;
    gtk4.extraConfig.gtk-application-prefer-dark-theme = 1;
  };

  # The freedesktop "prefer dark" switch. GTK4/libadwaita apps, Electron apps (Obsidian),
  # Chrome and Firefox all read this through xdg-desktop-portal.
  dconf.settings."org/gnome/desktop/interface" = {
    color-scheme = "prefer-dark";
    gtk-theme = "adw-gtk3-dark";
    icon-theme = "Papirus-Dark";
  };

  # Dark Qt apps (OBS Studio etc.).
  qt = {
    enable = true;
    platformTheme.name = "adwaita";
    style.name = "adwaita-dark";
  };
}
