{ pkgs, ... }:
let
  p = import ./palette.nix;
in
{
  # mako is configured through its plain config file (works on any Home Manager release).
  # It is started from Hyprland's exec-once; test with:  notify-send "hello" "pastel"
  home.packages = with pkgs; [
    mako
    libnotify
  ];

  xdg.configFile."mako/config".text = ''
    font=JetBrainsMono Nerd Font 11
    background-color=${p.base}f2
    text-color=${p.text}
    border-color=${p.pinkF}
    progress-color=over ${p.surface}
    border-size=2
    border-radius=14
    padding=12
    margin=12
    width=360
    anchor=top-right
    layer=overlay
    icons=1
    max-icon-size=48
    default-timeout=6000
    group-by=app-name
    markup=1
    format=<b>%s</b>\n%b

    [urgency=low]
    border-color=${p.lavenderF}
    default-timeout=4000

    [urgency=high]
    border-color=${p.redF}
    default-timeout=0

    [mode=do-not-disturb]
    invisible=1
  '';
}
