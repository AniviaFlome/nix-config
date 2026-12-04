{
  config,
  pkgs,
  inputs,
  lib,
  ...
}:
{
  imports = [ inputs.sops-nix.nixosModules.sops ];

  sops = {
    defaultSopsFile = ../../secrets/secrets.yaml;
    defaultSopsFormat = "yaml";

    age = {
      sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
      keyFile = "/var/lib/sops-nix/keys.txt";
      generateKey = true;
    };

    secrets = {
      "nix-access-token" = {
        group = "wheel";
        mode = "0440";
      };
      "vps-password" = {
        mode = "0400";
        neededForUsers = true;
      };
      "wifi-psk" = {
        mode = "0400";
      };
    }
    // lib.optionalAttrs config.services.syncthing.enable {
      "syncthing-password" = {
        mode = "0400";
        owner = config.services.syncthing.user;
      };
    };
  };

  environment.systemPackages = with pkgs; [
    age
    sops
  ];
}
