{
  config,
  lib,
  pkgs,
  ...
}:
{
  boot = {
    kernelPackages = pkgs.cachyosKernels.linuxPackages-cachyos-latest-x86_64-v3;
    kernelModules = [
      "udmabuf"
      "ntsync"
    ]
    ++ lib.optionals (!config.isSpecialisation) [
      "binder_linux"
    ];
    kernelParams = [

    ];
  };

  hardware.usbStorage.manageShutdown = true;
}
