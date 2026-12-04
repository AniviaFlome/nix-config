{
  pkgs,
  ...
}:
{
  programs.mcp = {
    enable = true;
    servers = {
      agent-workspace = {
        command = "${pkgs.agent-workspace-linux}/bin/agent-workspace-linux";
        args = [ "mcp" ];
      };
      nix = {
        command = "${pkgs.mcp-nixos}/bin/mcp-nixos";
        args = [ ];
      };
      agent-device = {
        command = "${pkgs.agent-device}/bin/agent-device";
        args = [ "mcp" ];
      };
      browse = {
        command = "${pkgs.browse}/bin/browse";
        args = [ "mcp" ];
      };
    };
  };
}
