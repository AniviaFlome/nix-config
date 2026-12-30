{
  inputs,
  pkgs,
  ...
}:
{
  imports = [ inputs.nixcord.homeModules.nixcord ];

  programs.nixcord = {
    enable = true;
    discord = {
      electron.enable = false;

      phoenix = {
        enable = true;
        clientMod = "sunbird";
        sunbird.themes.catppuccin-mocha-mauve = pkgs.fetchurl {
          url = "https://catppuccin.github.io/discord/dist/catppuccin-mocha-mauve.theme.css";
          hash = "sha256-kX6O2wxQpZvCF2RjsP4yH+Ojvijd8KJ/uCVu/VObTOg=";
        };
        sunbird.userPlugins.quickfind = inputs.sunbird-plugins.plugins.quickfind;
      };
    };

    config.plugins.sunbird = {
      desktop-themes = {
        enable = true;
        theme = "file:catppuccin-mocha-mauve.theme.css";
      };
      anonymise-file-names.enable = true;
      clear-urls.enable = true;
      disable-call-idle.enable = true;
      emoji-spam.enable = true;
      fakenitro.enable = true;
      favorite-anything.enable = true;
      message-logger.enable = true;
      no-ads.enable = true;
      no-f1.enable = true;
      no-telemetry.enable = true;
      permissions-viewer.enable = true;
      reverse-image-search.enable = true;
      quickfind.enable = true;
    };

    vesktop = {
      enable = false;
      package = pkgs.vesktop;
      settings = {
        discordBranch = "stable";
        arRPC = true;
        appBadge = false;
        autoStartMinimized = true;
        clickTrayToShowHide = true;
        hardwareAcceleration = true;
        hardwareVideoAcceleration = true;
      };
    };
    config = {
      useQuickCss = false;
      themeLinks = [
        "https://catppuccin.github.io/discord/dist/catppuccin-mocha-mauve.theme.css"
      ];
      plugins = {
        alwaysTrust.enable = true;
        anonymiseFileNames.enable = true;
        betterGifAltText.enable = true;
        callTimer.enable = true;
        crashHandler.enable = true;
        customIdle = {
          enable = true;
          idleTimeout = 0.0;
        };
        experiments.enable = true;
        expressionManager.enable = true;
        fakeNitro.enable = true;
        fixImagesQuality.enable = true;
        imageZoom = {
          enable = true;
          size = 500.0;
        };
        messageLogger.enable = true;
        noF1.enable = true;
        noOnboardingDelay.enable = true;
        noTypingAnimation.enable = true;
        permissionsViewer.enable = true;
        pictureInPicture.enable = true;
        showHiddenThings.enable = true;
        validReply.enable = true;
        validUser.enable = true;
        volumeBooster.enable = true;
        webKeybinds.enable = true;
        webScreenShareFixes.enable = true;
      };
    };
  };
}
