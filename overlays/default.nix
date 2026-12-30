{
  inputs,
  ...
}:
let
  mkNixpkgs =
    input: system:
    import input {
      inherit system;
      config.allowUnfree = true;
    };
in
[
  inputs.firefox-addons.overlays.default
  inputs.helium.overlays.default
  inputs.nix-cachyos-kernel.overlays.pinned
  inputs.nix-repository.overlays.default
  inputs.nixgrep.overlays.default
  inputs.nur.overlays.default
  inputs.waydroid-nvidia-nix.overlays.default
  inputs.nix-warcraft.overlays.default
  (final: prev: {
    stable = mkNixpkgs inputs.nixpkgs-stable final.stdenv.hostPlatform.system;
    master = mkNixpkgs inputs.nixpkgs-master final.stdenv.hostPlatform.system;
    bedrock-on-linux = inputs.bedrock-on-linux.packages.${final.stdenv.hostPlatform.system}.default;
    kopuz-flake = inputs.kopuz.packages.${final.stdenv.hostPlatform.system}.default;
    ncro = inputs.ncro.packages.${final.stdenv.hostPlatform.system}.ncro;
    nib = inputs.nib.packages.${final.stdenv.hostPlatform.system}.default;
    sunbird = inputs.sunbird.packages.${final.stdenv.hostPlatform.system}.default;
    agent-workspace-linux = prev.agent-workspace-linux.override { withKwin = true; };
    niri = inputs.niri-fork.packages.${final.stdenv.hostPlatform.system}.niri.overrideAttrs (_old: {
      cargoDeps = final.rustPlatform.importCargoLock {
        lockFile = "${inputs.niri-fork}/Cargo.lock";
        allowBuiltinFetchGit = true;
        outputHashes = {
          "libdisplay-info-0.3.0" = "sha256-aP/ZTATArRJDxAf8vXTVBh+UFQTVungUYXk5ifr70rI=";
        };
      };
    });
    pythonPackagesExtensions = prev.pythonPackagesExtensions ++ [
      (_pfinal: pprev: {
        fastmcp = pprev.fastmcp.overridePythonAttrs (old: {
          disabledTests = (old.disabledTests or [ ]) ++ [
            "test_storage_data_structure"
          ];
        });
      })
    ];
    mpvScripts = prev.mpvScripts // {
      subtitle-translate = prev.mpvScripts.subtitle-translate.override {
        withRapidocr = true;
      };
    };
    kdePackages = prev.kdePackages.overrideScope (
      _kfinal: kprev: {
        kde-gtk-config = kprev.kde-gtk-config.overrideAttrs (old: {
          postInstall = (old.postInstall or "") + ''
            rm -rf $out/lib/gtk-3.0/modules
          '';
        });
      }
    );
    prismlauncher = prev.prismlauncher.override {
      additionalLibs = with prev; [
        bzip2
        curl
        openssl
        nss
      ];
      jdks = with prev; [
        temurin-jre-bin-26
        temurin-jre-bin-25
        temurin-jre-bin-21
        temurin-jre-bin-17
        temurin-jre-bin-8
      ];
    };
    normcap = prev.symlinkJoin {
      name = prev.normcap.name;
      paths = with prev; [
        normcap
        grim
      ];
    };
    retroarch = prev.retroarch.withCores (
      cores: with cores; [
        melonds
        ppsspp
        np2kai
      ]
    );
  })
]
