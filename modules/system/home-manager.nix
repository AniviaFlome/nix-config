{
  flakeVars,
  inputs,
  username,
  ...
}:
{
  imports = [ inputs.home-manager.nixosModules.home-manager ];

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "backup";
    # Let a newer backup replace an older one. Applications such as Vesktop
    # rewrite their config at runtime, so a stale <file>.backup would
    # otherwise make home-manager activation fail on every boot.
    overwriteBackup = true;
    extraSpecialArgs = flakeVars // {
      inherit inputs;
    };
    users.${username} = {
      imports = [ ../../hosts/nixos/home.nix ];
    };
  };
}
