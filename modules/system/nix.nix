{
  config,
  inputs,
  pkgs,
  ...
}:
{
  programs.tack = {
    enable = true;
    package = inputs.tack.packages.${pkgs.stdenv.hostPlatform.system}.tack;
    nixConfTokens = true;
  };

  nix = {
    package = pkgs.lixPackageSets.stable.lix;
    settings = {
      accept-flake-config = true;
      auto-optimise-store = true;
      experimental-features = [
        "cgroups"
        "flakes"
        "nix-command"
        "pipe-operator"
      ];
      trusted-users = [
        "root"
        "@wheel"
      ];
    };
    extraOptions = ''
      !include ${config.sops.secrets."nix-access-token".path}
      builders-use-substitutes = true
      show-trace = true
      use-cgroups = true
      use-xdg-base-directories = true
      warn-dirty = false
    '';
  };

  nixpkgs = {
    overlays = import ../../overlays { inherit inputs; };
    config = {
      allowUnfree = true;
      permittedInsecurePackages = [

      ];
    };
  };
}
