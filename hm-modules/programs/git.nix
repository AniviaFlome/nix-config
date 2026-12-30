{
  pkgs,
  term-editor,
  username,
  ...
}:
{
  programs.git = {
    enable = true;
    signing.format = "openpgp";
    settings = {
      user = {
        email = "66728147+AniviaFlome@users.noreply.github.com";
        name = username;
      };
      color.ui = true;
      core.editor = term-editor;
      init.defaultBranch = "main";
      pull.rebase = true;
      push.autoSetupRemote = true;
    };
    ignores = [
      ".DS_Store"
      ".env"
      "Thumbs.db"
      ".agents"
      ".opencode"
      ".swarm"
    ];
  };

  home.packages = with pkgs; [
    git-absorb
  ];

  programs.lazygit = {
    enable = true;
    enableBashIntegration = true;
    enableZshIntegration = true;
    enableFishIntegration = true;
    enableNushellIntegration = true;
  };
}
