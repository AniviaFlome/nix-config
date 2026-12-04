{
  inputs,
  pkgs,
  ...
}:
{
  imports = [ inputs.nix-warcraft.homeManagerModules.default ];

  programs.wow = {
    enable = true;
    protonPackage =
      inputs.proton-ge-nix.packages.${pkgs.stdenv.hostPlatform.system}.default.steamcompattool;
    versions.forever.addonPackages = with pkgs.wow-addons; [
      questie
      baganator
      syndicator
      auctionator
      gatherlite
      dbm.dungeons
      gtfo
      opie
      plumber
      bugsack
      pkgs.wow-addons."bug-grabber"
      pkgs.wow-addons."enhance-qol"
      pkgs.wow-addons."rarescanner-forever"
      pkgs.wow-addons."forever-dungeon-journal"
      pkgs.wow-addons."forever-loot-sparkles"
      pkgs.wow-addons."compass-forever"
    ];
  };
}
