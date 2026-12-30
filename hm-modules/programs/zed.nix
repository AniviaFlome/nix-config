{
  inputs,
  lib,
  pkgs,
  ...
}:
{
  xdg.dataFile."zed/extensions/installed/nib".source =
    inputs.nib.packages.${pkgs.stdenv.hostPlatform.system}.zed-extension;

  programs.zed-editor = {
    enable = true;
    enableMcpIntegration = true;
    extraPackages = with pkgs; [
      marksman
      nib
      nixfmt
    ];
    extensions = [
      "env"
      "fish"
      "git-firefly"
      "github-actions"
      "ini"
      "just"
      "kdl"
      "log"
      "lua"
      "nix"
      "nu"
      "powershell"
      "rainbow-csv"
      "toml"
      "xml"
    ];
    userTasks = [
      {
        label = "json2nix";
        command = "nix eval --impure --expr 'builtins.fromJSON (builtins.getEnv \"ZED_SELECTED_TEXT\")' | nix-shell -p wl-clipboard --run wl-copy";
        use_new_terminal = false;
        hide = "on_success";
      }
    ];
    userSettings = {
      telemetry = {
        diagnostics = false;
        metrics = false;
      };
      base_keymap = "VSCode";
      colorize_brackets = true;
      disable_ai = false;
      journal = {
        hour_format = "hour24";
      };
      active_pane_modifiers = {
        inactive_opacity = 0.85;
      };

      lsp = {
        "nib" = {
          binary = {
            path = lib.getExe pkgs.nib;
            arguments = [ "lsp" ];
          };
        };
      };

      languages = {
        Markdown = {
          language_servers = [ "marksman" ];
        };
        Nix = {
          language_servers = [ "nib" ];
          formatter.external = {
            command = "nixfmt";
            arguments = [
              "--quiet"
              "--"
            ];
          };
        };
      };
    };
  };
}
