{ config, pkgs, ... }:

{
  # Better scheduling for CPU cycles - thanks System76!!!
  services.system76-scheduler = {
    enable = true; # settings do nothing without this
    settings.cfsProfiles.enable = true;
  };

  # TLP (better than GNOME's internal power manager)
  services.tlp = {
    enable = true;
    settings = {
      CPU_BOOST_ON_AC = 1;
      CPU_BOOST_ON_BAT = 0;
      CPU_SCALING_GOVERNOR_ON_AC = "performance";
      CPU_SCALING_GOVERNOR_ON_BAT = "powersave";

      # intel_pstate energy hint — this is the big CPU knob (was stuck on balance_performance)
      CPU_ENERGY_PERF_POLICY_ON_AC = "balance_performance";
      CPU_ENERGY_PERF_POLICY_ON_BAT = "power";
      CPU_HWP_DYN_BOOST_ON_AC = 1;
      CPU_HWP_DYN_BOOST_ON_BAT = 0;

      # Let PCIe links, devices and wifi sleep on battery
      PCIE_ASPM_ON_BAT = "powersupersave";
      RUNTIME_PM_ON_BAT = "auto";
      WIFI_PWR_ON_BAT = "on";
    };
  };

  # Disable GNOME's power management (conflicts with TLP)
  services.power-profiles-daemon.enable = false;

  # powertop auto-tune (note: can make USB mice/keyboards laggy after idle)
  powerManagement.powertop.enable = true;

  # thermald (Intel CPUs)
  services.thermald.enable = true;

  # Intel hardware video decode — without this, browsers/mpv decode video on the CPU
  hardware.graphics = {
    enable = true;
    extraPackages = with pkgs; [
      intel-media-driver # VA-API (iHD) for Broadwell+
      vpl-gpu-rt         # QSV for Tiger Lake+
    ];
  };
  environment.sessionVariables.LIBVA_DRIVER_NAME = "iHD";
}
