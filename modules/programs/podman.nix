{
  pkgs,
  ...
}:
{
  virtualisation.podman = {
    enable = true;
    dockerCompat = false;
    autoPrune = {
      enable = true;
      flags = [ "--all" ];
    };
    defaultNetwork.settings.dns_enabled = true;
    extraPackages = with pkgs; [
      podman-compose
    ];
  };
}
