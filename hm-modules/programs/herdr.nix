{
  ide-font,
  pkgs,
  ...
}:
{
  programs.herdr = {
    enable = true;
    settings = {
      onboarding = false;
      theme = {
        auto_switch = true;
        dark_name = "catppuccin";
        light_name = "catppuccin-latte";
        name = "catppuccin";
      };
      ui = {
        agent_panel_sort = "priority";
        sidebar_width = 32;
        sound = {
          enabled = true;
        };
        toast = {
          delivery = "herdr";
        };
      };
      update.version_check = false;
    };
  };

  home.packages = with pkgs; [
    herdr-desktop
  ];

  xdg.configFile = {
    "herdr-app/settings.json" = {
      force = true;
      text = builtins.toJSON {
        font = ide-font;
        font_size = 14;
        font_ligatures = true;
        theme = {
          light = "paper";
          dark = "catppuccin-mocha";
        };
        telemetry = false;
        sounds = {
          enabled = true;
        };
      };
    };

    "herdr-app/themes/catppuccin-mocha.json".text = builtins.toJSON {
      background = "#1e1e2e";
      foreground = "#cdd6f4";
      selection = "#585b70";
      cursor = "#f5e0dc";
      ansi = [
        "#45475a"
        "#f38ba8"
        "#a6e3a1"
        "#f9e2af"
        "#89b4fa"
        "#f5c2e7"
        "#94e2d5"
        "#bac2de"
        "#585b70"
        "#f38ba8"
        "#a6e3a1"
        "#f9e2af"
        "#89b4fa"
        "#f5c2e7"
        "#94e2d5"
        "#a6adc8"
      ];
      colors = {
        accent = "#cba6f7";
      };
    };
  };
}
