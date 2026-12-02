{ pkgs, ... }:
let
  # Policy prefs. "user" re-applies the value on every Firefox start (so it wins over
  # whatever is in prefs.js); "default" only changes the default.
  pref = Status: Value: { inherit Status Value; };
in
{
  # Firefox wrapped with enterprise policies (check them at about:policies).
  # The profile in ~/.config/mozilla/firefox is left alone; only these prefs are forced.
  home.packages = [
    (pkgs.firefox.override {
      extraPolicies = {
        Preferences = {
          # Built-in "Dark" theme for tabs, toolbars, menus, popups and in-browser dialogs
          # (alerts, permission prompts, downloads panel). Swap for "firefox-oled@oled.firefox"
          # if you want pure black.
          "extensions.activeThemeID" = pref "user" "firefox-compact-dark@mozilla.org";
          "browser.theme.toolbar-theme" = pref "user" 0;
          "browser.theme.content-theme" = pref "user" 0;

          # Tell websites / about: pages / print preview / PDF viewer to use dark mode
          # (0 = dark, 1 = light, 2 = follow theme, 3 = follow system).
          "layout.css.prefers-color-scheme.content-override" = pref "user" 0;
          "ui.systemUsesDarkTheme" = pref "default" 1;
          "pdfjs.viewerCssTheme" = pref "default" 2; # 2 = dark

          # File open/save and print dialogs use the GTK theme (adw-gtk3-dark, see gtk.nix).
        };
      };
    })
  ];
}
