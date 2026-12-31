{ pkgs, ... }:
{
  imports = [
    ./home/hyprland.nix
    ./home/kitty.nix
    ./home/shell.nix
    ./home/waybar.nix
    ./home/wofi.nix
    ./home/dev.nix
    ./home/gtk.nix
    ./home/firefox.nix
    ./home/notifications.nix
    ./home/lock.nix
    ./home/neovim.nix
    ./home/screenshot.nix
    ./home/keybinds.nix
    ./home/nightlight.nix
    ./home/tasks.nix
    ./home/music.nix
    ./home/brief.nix
  ];

  home.username = "deku";
  home.homeDirectory = "/home/deku";
  home.stateVersion = "25.11";
  programs.home-manager.enable = true;
  home.packages = with pkgs; [
    # languages and build (gcc/make live in home/neovim.nix)
    python3
    cmake
    gdb
    jdk
    nodejs
    cargo
    # containers and k8s
    kubectl
    kind
    kubernetes-helm
    docker-compose
    # git and CLI
    gh
    httpie
    postgresql
    ripgrep
    fd
    unzip
    # desktop
    swww
    grim
    slurp
    wl-clipboard
    brightnessctl
    playerctl
    pavucontrol
    pulsemixer
    syncthing
    # firefox comes from home/firefox.nix (dark-mode policies)
    google-chrome
    claude-code
    obs-studio
    obsidian
    steam
    kew
  ];

  # Keep YOUR real name/email here (copy them from your old home.nix).
  programs.git = {
    enable = true;
    settings.user = {
      name = "spray8x";
      email = "xqak@proton.me";
    };
  };

  programs.neovim = {
    enable = true;
    defaultEditor = true;
    viAlias = true;
    vimAlias = true;
  };
}
