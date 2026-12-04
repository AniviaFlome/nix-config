{
  inputs,
  pkgs,
  username,
  ...
}:
{
  imports = [ inputs.waydroid-nvidia-nix.nixosModules.waydroid-nvidia ];

  services.waydroid-nvidia = {
    enable = true;
    refreshRate = 144;
    package = pkgs.waydroid-nvidia-full;
  };

  virtualisation.lxc.enable = true;

  networking.firewall.interfaces.waydroid0 = {
    allowedUDPPorts = [
      53
      67
    ];
    allowedTCPPorts = [ 53 ];
  };

  systemd.tmpfiles.rules = [
    "d /var/lib/misc 0755 root root -"
  ];

  systemd.user.services.wd-venus.unitConfig.ConditionUser = username;

  services.dbus.packages = [
    pkgs.waydroid-nvidia-full
  ];

  environment.systemPackages = with pkgs; [
    waydroid-helper
  ];
}
