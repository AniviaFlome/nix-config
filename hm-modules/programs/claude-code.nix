{
  config,
  lib,
  pkgs,
  ...
}:
let
  aiCommon = import ../misc/common/ai-common.nix {
    inherit
      config
      lib
      pkgs
      ;
  };
in
{
  programs.claude-code = {
    enable = true;
    enableMcpIntegration = true;
    inherit (aiCommon) commands;
    inherit (aiCommon) skills;
    inherit (aiCommon) context;
    settings = {

    };
  };
}
