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
  programs.antigravity-cli = {
    enable = true;
    enableMcpIntegration = true;
    skills = aiCommon.commands // aiCommon.skills;
    context.GEMINI = aiCommon.context;
    settings = {

    };
  };
}
