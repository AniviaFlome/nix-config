{
  inputs,
  ...
}:
{
  imports = [ inputs.catppuccin.homeModules.catppuccin ];

  catppuccin = {
    enable = true;
    autoEnable = true;
    cache.enable = false;
    flavor = "mocha";
    accent = "mauve";

    cursors.enable = false;
    atuin.enable = true;
    bat.enable = true;
    fish.enable = true;
    gtk.icon.enable = false;
    helix.enable = true;
    hyprlock.enable = false;
    kitty.enable = true;
    kvantum.enable = false;
    lazygit.enable = true;
    lsd.enable = true;
    mangohud.enable = true;
    micro.enable = true;
    mpv.enable = true;
    nvim.enable = true;
    # catppuccin/nix only selects OpenCode's legacy built-in themes, which
    # OpenCode v2.4+ re-colors for the new design system with off-palette
    # raised surfaces. The opencode module installs a proper v2 theme instead.
    opencode.enable = false;
    qutebrowser.enable = true;
    obs.enable = true;
    starship.enable = true;
    thunderbird.enable = true;
    tmux.enable = true;
    vesktop.enable = true;
    vicinae.enable = true;
    vscode.profiles.default = {
      enable = true;
      icons.enable = true;
    };
    zathura.enable = true;
    zed.enable = true;
    zellij.enable = true;
  };
}
