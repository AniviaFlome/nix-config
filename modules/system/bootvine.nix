{
  inputs,
  ...
}:
{
  imports = [ inputs.bootvine.nixosModules.default ];

  services.bootvine.enable = true;

  boot = {
    consoleLogLevel = 3;
    kernelParams = [ "quiet" ];
  };
}
