_: {
  programs.pi-coding-agent = {
    enable = true;
    mutableSettings = false;
    settings = {
      compaction.enabled = true;
      retry = {
        enabled = true;
        maxRetries = 3;
      };
      packages = [
        "npm:@monotykamary/pi-tps"
        "npm:@narumitw/pi-goal"
        "npm:pi-subagents"
        "npm:@narumitw/pi-usage"
        "npm:@gotgenes/pi-permission-system"
      ];
      theme = "catppuccin-mocha";
    };
  };

  home.file.".pi/agent/themes/catppuccin-mocha.json".source = ./catppuccin-mocha.json;
}
