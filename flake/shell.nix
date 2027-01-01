{
  inputs,
  ...
}:
{
  perSystem =
    {
      pkgs,
      system,
      ...
    }:
    {
      devShells.default = pkgs.mkShell {
        packages =
          (with pkgs; [
            git
            just
            ripgrep
          ])
          ++ [
            inputs.nib.packages.${system}.default
          ];
        shellHook = ''
          echo -e "\e[38;5;183mWelcome to my nix-config!\e[0m"
        '';
      };
    };
}
