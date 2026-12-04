{
  config,
  inputs,
  pkgs,
  ...
}:
{
  imports = [ inputs.nixcord.homeModules.nixcord ];

  home.file."${config.xdg.configHome}/vesktop/settings.json".force = true;

  programs.nixcord = {
    enable = true;
    discord.enable = false;
    userPlugins.QuickFind = inputs.vesktop-plugins.plugins.QuickFind;
    extraConfig.plugins.QuickFind = {
      enable = true;
      friendsOnly = true;
      kindOrder = "servers-first";
    };
    vesktop = {
      enable = true;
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
