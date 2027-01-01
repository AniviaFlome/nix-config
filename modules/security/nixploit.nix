{
  config,
  inputs,
  lib,
  ...
}:
let
  kernelSrcName = config.boot.kernelPackages.kernel.src.name or "";
in
{
  imports = [ inputs.nixploit.nixosModules.default ];

  services.nixploit = {
    enable = true;
    calendar = "daily";
    kbuild.enable = lib.mkIf (lib.hasSuffix ".pkg.tar.zst" kernelSrcName) false;
  };

  environment.systemPackages = [ config.services.nixploit.package ];
}
