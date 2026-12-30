{
  pkgs,
  ...
}:
{
  home.packages = with pkgs; [
    agent-workspace-linux
    browse
    ctx7
    tear
  ];
}
