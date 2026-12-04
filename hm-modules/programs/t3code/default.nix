{
  lib,
  pkgs,
  ...
}:
{
  home.file.".t3/userdata/themes/catppuccin-mocha.json".source = ./catppuccin-mocha.json;

  programs.t3code = {
    enable = true;
    package = pkgs.t3code.override {
      enableCodex = false;
      enableOpencode = false;
    };
    userSettings = {
      providerInstances = {
        opencode = {
          driver = "opencode";
          enabled = true;
        };
        antigravity = {
          driver = "antigravity";
          config = {
            enabled = true;
            binaryPath = lib.getExe pkgs.antigravity-cli;
          };
        };
      };
    };
  };
}
