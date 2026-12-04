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
    inherit (aiCommon) skills;
    context.GEMINI = aiCommon.context;
    settings = {

    };
  };

  home.file.".gemini/config/agents" = {
    source = aiCommon.agents;
    recursive = true;
  };
}
