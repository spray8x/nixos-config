{ config, lib, pkgs, ... }:
{
  imports = [ 
      ./hardware-configuration.nix
      ./pastel.nix
      ./power.nix
    ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  
  #Networking
  networking.hostName = "nixos";
  networking.networkmanager.enable = true;
  programs.kdeconnect.enable = true; # also opens ports 1714-1764
  # Syncthing: sync (TCP+UDP/QUIC) and local discovery
  networking.firewall.allowedTCPPorts = [ 22000 ];
  networking.firewall.allowedUDPPorts = [ 22000 21027 ];

  time.timeZone = "Asia/Kolkata";
  i18n.defaultLocale = "en_IN";
  
  #Users
  users.users.deku = {
    isNormalUser = true;
    extraGroups = [ "wheel" "networkmanager" "docker"];
    shell = pkgs.fish;
    initialPassword = "changeme"; #change with passwd after login
  };
  programs.fish.enable = true; 
  #Audio
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
  };
  
  #Hyprland
  programs.hyprland.enable = true;
  services.displayManager.ly.enable = true;
  environment.sessionVariables.NIXOS_OZONE_WL = "1";
  virtualisation.docker = {
    enable = true;
    package = pkgs.docker_29;
    enableOnBoot = false; # start on first `docker` command (socket activation) instead of idling all day
  };

  nixpkgs.config.allowUnfree = true;
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  programs.nix-ld.enable = true;
  fonts.packages = [ pkgs.nerd-fonts.jetbrains-mono ];
  
  environment.systemPackages = with pkgs; [
    vim # Do not forget to add an editor to edit configuration.nix! The Nano editor is also installed by default.
    wget
    neovim
    kitty
    git
  ];
  
  system.stateVersion = "25.11";
}
