{
  config,
  inputs,
  lib,
  ...
}:
{
  imports = [ inputs.ncro.nixosModules.default ];

  services.ncro = {
    enable = true;
    socketActivation = true;
    port = 2843;
    settings = {
      logging = {
        level = "info";
        timestamps = false;
      };
      fallback_cache = {
        enabled = true;
        url = "https://cache.nixos.org";
        public_key = "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY=";
      };
      upstreams = [
        {
          url = "https://cache.nixos.org";
          priority = 10;
          public_key = "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY=";
        }
        {
          url = "https://aniviaflome-nix-repository.cachix.org";
          priority = 20;
          public_key = "aniviaflome-nix-repository.cachix.org-1:YZ171PfX+xoe8k0j1mZ/fRKrCyfa7a0Q8CbIz1yZ+S8=";
          on_unavailable = "skip";
        }
        {
          url = "https://cache.manic.systems";
          priority = 20;
          public_key = "cache.manic.systems-1:s6OZanN8Us8vRi0jVivP3qlMn0cYHBjBALKrNe5nH8s=";
          on_unavailable = "skip";
        }
        {
          url = "https://cache.nixos-cuda.org";
          priority = 20;
          public_key = "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M=";
          on_unavailable = "skip";
        }
        {
          url = "https://cache.lantian.pub/lantian";
          priority = 20;
          public_key = "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ=";
          on_unavailable = "skip";
        }
        {
          url = "https://niri-epireyn.cachix.org";
          priority = 20;
          public_key = "niri-epireyn.cachix.org-1:tlVyFN7CtsDT+ZcLPS+ekFWeT1X6X4OqvWqbBMyIzFA=";
          on_unavailable = "skip";
        }
        {
          url = "https://nix-community.cachix.org";
          priority = 20;
          public_key = "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs=";
          on_unavailable = "skip";
        }
        {
          url = "https://noctalia.cachix.org";
          priority = 20;
          public_key = "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4=";
          on_unavailable = "skip";
        }
        {
          url = "https://numtide.cachix.org";
          priority = 20;
          public_key = "numtide.cachix.org-1:2ps1kLBUWjxIneOy1Ik6cQjb41X0iXVXeHigGmycPPE=";
          on_unavailable = "skip";
        }
      ];
    };
  };

  nix.settings = {
    substituters = lib.mkForce [ "http://localhost:${toString config.services.ncro.port}" ];
    narinfo-cache-positive-ttl = 0;
  };
}
