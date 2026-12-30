{
  config,
  lib,
  pkgs,
  ...
}:
let
  aiCommon = import ../../misc/common/ai-common.nix {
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
    mutableSettings = false;
    commands = aiCommon.commands // {
      impeccable = builtins.readFile "${pkgs.impeccable}/share/opencode-commands/impeccable.md";
    };
    skills = aiCommon.skills // {
      impeccable = "${pkgs.impeccable}/share/skills/impeccable";
    };
    inherit (aiCommon) context;

    settings = {
      autoupdate = false;
      plugins = [
        "opencode-swarm@latest"
        "opencode-wakelock@latest"
        "opencode-usage-lens@latest"
      ];
      compaction = {
        auto = true;
        buffer = "50%";
        background = true;
      };
    };

    cli = {
      animations = true;
      tabs = {
        mode = "off";
      };
      theme = {
        name = "catppuccin";
        mode = "dark";
      };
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

  xdg.configFile = {
    "opencode/themes/catppuccin.json" = {
      source = ./catppuccin-mocha-mauve.json;
      force = true;
    };
  };
}
