{
  username,
  ...
}:
{
  imports = [
    ./hardware-configuration.nix
    ./hardware-custom.nix
    ./imports.nix
  ];

  networking.hostName = "nixos";

  users.users.${username} = {
    isNormalUser = true;
    description = username;
    extraGroups = [
      "wheel"
    ];
  };

  services.logind = {
    lidSwitch = "ignore";
    lidSwitchExternalPower = "ignore";
  };

  security.eac = {
    enable = true;
    kmps = [ "nvidia-open" ];
  };

  system.stateVersion = "24.05";
}
