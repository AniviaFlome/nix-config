{
  description = "My Nixos configuration";

  nixConfig = {
    extra-experimental-features = [
      "cgroups"
      "flakes"
      "nix-command"
      "pipe-operator"
    ];
    extra-substituters = [
      "https://cache.manic.systems"
    ];
    extra-trusted-public-keys = [
      "cache.manic.systems-1:s6OZanN8Us8vRi0jVivP3qlMn0cYHBjBALKrNe5nH8s="
    ];
  };

  outputs =
    { self, ... }@args:
    let
      rawInputs = (import ./.tack) {
        overrides = args.tackOverrides or { };
      };
      inputs = rawInputs // {
        self = self // {
          inputs = rawInputs;
        };
      };
    in

    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [ "x86_64-linux" ];
      imports = [ ./flake ];
    };
}
