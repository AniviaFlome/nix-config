{
  inputs,
  options,
  pkgs,
  wallpaper,
  ...
}:
let
  baseDmsPkg = options.programs.dank-material-shell.package.default;
in
{
  imports = [
    inputs.dms.homeModules.dank-material-shell
    inputs.dms.homeModules.niri
    inputs.dms-plugin-registry.homeModules.default
  ];

  programs.dank-material-shell = {
    enable = true;
    # Workaround for upstream Nix+DMS 2.2 bug: `dms restart` without systemd re-execs
    # `.dms-wrapped` directly (bypassing wrapProgram's `-c` flag) and fails unless DMS_SHELL_DIR is set.
    package = pkgs.symlinkJoin {
      name = "${baseDmsPkg.name}-with-shell-dir";
      paths = [ baseDmsPkg ];
      nativeBuildInputs = [ pkgs.makeWrapper ];
      postBuild = ''
        rm "$out/bin/dms"
        makeWrapper "${baseDmsPkg}/bin/dms" "$out/bin/dms" \
          --set DMS_SHELL_DIR "${baseDmsPkg}/share/quickshell/dms"
      '';
      inherit (baseDmsPkg) meta;
    };
    enableSystemMonitoring = true;
    enableVPN = true;
    enableDynamicTheming = false;
    enableAudioWavelength = true;
    enableCalendarEvents = true;
    enableClipboardPaste = true;
    systemd = {
      enable = false;
      restartIfChanged = true;
    };

    niri = {
      enableKeybinds = false;
      enableSpawn = true;
      includes = {
        enable = true;
        override = false;
      };
    };

    plugins = {
      dankKDEConnect.enable = true;
    };

    settings = {
      builtInPluginSettings = {

      };
      currentThemeName = "custom";
      currentThemeCategory = "custom";
      customThemeFile = inputs.dms-plugin-registry + "/themes/catppuccin/theme.json";
      controlCenterShowMicPercent = true;
      waveProgressEnabled = false;
      scrollTitleEnabled = false;
      audioVisualizerEnabled = false;
      appIdSubstitutions = [ ];
      useAutoLocation = true;

      # Sleep
      acMonitorTimeout = 300;
      acLockTimeout = 900;
      acSuspendTimeout = 900;
      lockBeforeSuspend = true;

      osdPowerProfileEnabled = true;
      lowerDisplayRefreshRateOnBattery = true;

      barConfigs = [
        {
          id = "default";
          name = "Main Bar";
          enabled = true;
          position = 0;
          screenPreferences = [ "all" ];
          showOnLastDisplay = true;
          innerPadding = 0;
          openOnOverview = true;
          fullscreenDetection = false;
          squareCorners = true;
          spacing = 0;
          fontScale = 0.95;
          leftWidgets = [
            {
              id = "launcherButton";
              enabled = true;
            }
            {
              id = "sysmon";
              enabled = true;
              separator = "separate";
              popout = "processes";
              metrics = [
                {
                  device = "cpu";
                  vals = [
                    "temp"
                    "usage"
                  ];
                }
                {
                  device = "memory";
                  vals = [ "used" ];
                }
                {
                  device = "gpu:10de:28e1";
                  vals = [ "usage" ];
                }
              ];
            }
          ];
          centerWidgets = [
            {
              id = "workspaceSwitcher";
              enabled = true;
            }
          ];
          rightWidgets = [
            {
              id = "systemTray";
              enabled = true;
            }
            {
              id = "notificationButton";
              enabled = true;
            }
            {
              id = "dankKDEConnect";
              enabled = true;
            }
            {
              id = "battery";
              enabled = true;
            }
            {
              id = "controlCenterButton";
              enabled = true;
            }
            {
              id = "clock";
              enabled = true;
            }
            {
              id = "powerMenuButton";
              enabled = true;
            }
          ];
        }
      ];
    };

    session = {
      wallpaperPath = wallpaper;
      showThirdPartyPlugins = true;
      # Monitor the RTX 4050 (10de:28e1); DMS reads GPU stats only for IDs listed here.
      enabledGpuPciIds = [ "10de:28e1" ];
    };
  };
}
