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
  programs.opencode = {
    enable = true;
    enableMcpIntegration = true;
    mutableSettings = true;
    commands = aiCommon.commands // {
      impeccable = builtins.readFile "${pkgs.impeccable}/share/opencode-commands/impeccable.md";
    };
    skills = aiCommon.skills // {
      impeccable = "${pkgs.impeccable}/share/skills/impeccable";
    };
    inherit (aiCommon) agents;
    inherit (aiCommon) context;

    settings = {
      autoupdate = false;
      plugins = [
        "opencode-wakelock"
      ];
      experimental = {
        background_compaction = true;
      };
    };

    cli = {
      animations = true;
      theme.mode = "dark";
      prompt = {
        editor = true;
        paste = "compact";
        image_preview = true;
      };
      session = {
        thinking = "show";
        scrollbar = true;
        tps = true;
      };
      diffs = {
        wrap = "word";
      };
      terminal = {
        copy = "select";
      };
    };
  };
}
