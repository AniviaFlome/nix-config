# Easy Anti-Cheat Linux v2 boot path. EAC only trusts boot chains and modules signed
# by keys on Epic's well-known list, so a hidden `eac` system boots openSUSE's signed
# systemd-boot and kernel (plus openSUSE-signed KMPs such as nvidia-open) byte-for-byte,
# with the normal NixOS initrd and userspace on top. Normal boots stay on Limine.
# Firmware db: sbctl keys + Microsoft + openSUSE Secure Boot CA.
{
  config,
  lib,
  pkgs,
  extendModules,
  ...
}:
let
  cfg = config.security.eac;
  sources = import ./opensuse/sources.nix;
  misc = pkgs.callPackage ./opensuse/misc.nix { inherit sources; };
  kernel = pkgs.callPackage ./opensuse/kernel.nix {
    inherit sources;
    inherit (misc) opensuseCA;
    inherit (cfg) kmps;
    # Otherwise callPackage fills it from `pkgs.kernelPatches`.
    kernelPatches = [ ];
  };
  kernelPackages = pkgs.linuxPackagesFor kernel;
  esp = config.boot.loader.efi.efiSysMountPoint;

  # Linked as $out/eac rather than declared as a specialisation: Limine would
  # otherwise install it too, signed with our own key (useless for EAC).
  eacSystem =
    (extendModules {
      modules = [
        (
          _:
          {
            specialisation = lib.mkOverride 0 { };
            isSpecialisation = lib.mkOverride 0 true;
            system.nixos.tags = [ "eac" ];

            boot.kernelPackages = lib.mkForce kernelPackages;
            boot.extraModulePackages = lib.mkForce [ ];
            boot.kernelPatches = lib.mkForce [ ];
            boot.kernelParams = [
              "lockdown=integrity"
              "iommu.passthrough=0"
              "intel_iommu=on"
              "amd_iommu=on"
              "module.sig_enforce=1"
              "sysctl.kernel.kexec_load_disabled=1"
            ]
            ++ cfg.extraKernelParams;
            security.lsm = [
              "lockdown"
              "integrity"
            ];

            # Match userspace/firmware version to the openSUSE-signed nvidia-open KMP.
            hardware.nvidia.package = lib.mkIf (lib.elem "nvidia-open" cfg.kmps && cfg.nvidiaPackage != null) (
              lib.mkForce (cfg.nvidiaPackage kernelPackages)
            );
          }
        )
      ];
    }).config.system.build.toplevel;

  installer = pkgs.replaceVarsWith {
    src = ./install-entries.sh;
    isExecutable = true;
    replacements = {
      inherit (pkgs) bash;
      path = lib.makeBinPath (
        with pkgs;
        [
          coreutils
          gawk
          gnused
          gnugrep
          util-linux
          efibootmgr
          diffutils
        ]
      );
      configurationLimit = toString cfg.configurationLimit;
      sdboot = misc.opensuseSystemdBoot;
      efiLabel = lib.escapeShellArg cfg.efiEntry.label;
      canTouchEfiVariables = if config.boot.loader.efi.canTouchEfiVariables then "1" else "0";
      makePrimary = if cfg.efiEntry.makePrimary then "1" else "0";
    };
  };

  eacReboot = pkgs.writeShellApplication {
    name = "eac-reboot";
    runtimeInputs = with pkgs; [
      coreutils
      findutils
      gawk
      efibootmgr
      config.systemd.package
    ];
    text = ''
      # The boot manager must be the openSUSE-signed one: set its firmware entry as
      # BootNext and tell it which entry to pick.
      entry=$(find ${esp}/loader/entries -maxdepth 1 -name 'eac-generation-*.conf' -printf '%f\n' | sort -t- -k3 -n | tail -1)
      [ -n "$entry" ] || {
        echo "no EAC boot entry installed" >&2
        exit 1
      }
      efiLabel=${lib.escapeShellArg cfg.efiEntry.label}
      num=$(efibootmgr | awk -v label="$efiLabel" '
        /^Boot[0-9A-Fa-f]{4}\*? / {
          id = substr($1, 5, 4)
          rest = substr($0, index($0, " ") + 1)
          if (rest == label || index(rest, label "\t") == 1 || index(rest, label " ") == 1) {
            print id
            found = 1
          }
        }
        found { exit }
      ')
      [ -n "$num" ] || {
        printf "no firmware boot entry labelled '%s'\n" "$efiLabel" >&2
        exit 1
      }
      bootctl set-oneshot "$entry"
      efibootmgr -q -n "$num"
      echo "rebooting into $entry"
      systemctl reboot
    '';
  };

  eacCheck = pkgs.writeShellApplication {
    name = "eac-check";
    runtimeInputs = with pkgs; [
      coreutils
      gnugrep
      mokutil
      config.systemd.package
    ];
    text = builtins.readFile ./check.sh;
  };

  eacServiceLibs = with pkgs; [
    systemd
    stdenv.cc.cc.lib
  ];
in
{
  options.security.eac = {
    enable = lib.mkEnableOption "an Easy Anti-Cheat Linux v2 compatible boot path (openSUSE-signed kernel, NixOS userspace)";

    kmps = lib.mkOption {
      type = lib.types.listOf (lib.types.enum (lib.attrNames sources.kmps));
      default = [ ];
      description = ''
        openSUSE-signed out-of-tree modules to include. `boot.extraModulePackages`
        is dropped in the EAC boot, because those modules carry no well-known signature.
      '';
    };

    nvidiaPackage = lib.mkOption {
      type = lib.types.nullOr (lib.types.functionTo lib.types.package);
      default = kp: kp.nvidiaPackages.legacy_580;
      defaultText = lib.literalExpression "kp: kp.nvidiaPackages.legacy_580";
      description = ''
        Function receiving the EAC `kernelPackages` and returning the NVIDIA userspace
        package matching the pinned `nvidia-open` KMP version. Applied when `"nvidia-open"`
        is in `security.eac.kmps`.
      '';
    };

    sbctlKeyDir = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/sbctl";
      description = "Directory where sbctl stores Secure Boot keys.";
    };

    extraKernelParams = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Extra kernel parameters for the EAC boot only.";
    };

    configurationLimit = lib.mkOption {
      type = lib.types.ints.positive;
      default = 1;
      description = "How many recent generations get an EAC boot entry (each costs about 100 MiB of ESP).";
    };

    efiEntry = {
      label = lib.mkOption {
        type = lib.types.str;
        default = "NixOS EAC";
        description = "Label of the firmware boot entry for the openSUSE-signed systemd-boot.";
      };
      makePrimary = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = ''
          Put the openSUSE-signed systemd-boot first in BootOrder. When false,
          keep Limine primary and use `eac-reboot` to boot into EAC.
        '';
      };
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.boot.loader.limine.enable && config.boot.loader.limine.secureBoot.enable;
        message = "security.eac requires boot.loader.limine.enable and boot.loader.limine.secureBoot.enable.";
      }
    ];

    boot.loader.limine.extraInstallCommands = ''
      ${installer} ${esp} /nix/var/nix/profiles/system-*-link
    '';

    # sbctl enrolls regular files from keys/custom/db with `enroll-keys --custom`;
    # it skips symlinks, so the CA is copied.
    systemd.tmpfiles.rules = [
      "d ${cfg.sbctlKeyDir}/keys/custom/db 0700 root root -"
      "C+ ${cfg.sbctlKeyDir}/keys/custom/db/opensuse-secureboot-ca.der - - - - ${misc.opensuseCA}/opensuse-ca.der"
      "d /usr/local/bin 0755 root root -"
      # Epic's installer writes its units and a sockets.target drop-in here and fails
      # if the directory is missing. systemd reads it, but the units declared below
      # live in /etc and take precedence.
      "d /usr/lib/systemd/system/sockets.target.d 0755 root root -"
    ];

    environment.systemPackages = [
      eacReboot
      eacCheck
      pkgs.efibootmgr
    ];

    system.systemBuilderCommands = lib.mkIf (!config.isSpecialisation) ''
      ln -s ${eacSystem} $out/eac
    '';

    programs.nix-ld = {
      enable = true;
      libraries = eacServiceLibs;
    };

    # NixOS does not read /usr/lib/systemd/system, where Epic's installer writes
    # these units; this is the unit text embedded in easyanticheat_eos_setup.
    systemd.sockets.easyanticheat_eos = {
      description = "Easy Anti-Cheat (Epic Online Services) - starts the anti-cheat service when a protected game launches";
      documentation = [ "https://easy.ac" ];
      wantedBy = [ "sockets.target" ];
      socketConfig.ListenSequentialPacket = "@easyanticheat_eos";
    };
    systemd.services.easyanticheat_eos = {
      description = "Easy Anti-Cheat (Epic Online Services)";
      documentation = [ "https://easy.ac" ];
      requires = [ "easyanticheat_eos.socket" ];
      startLimitIntervalSec = 10;
      startLimitBurst = 20;
      unitConfig.ConditionPathExists = "/usr/local/bin/easyanticheat_eos";
      environment = {
        EAC_MODE_SERVICE = "1";
        NIX_LD = "/run/current-system/sw/share/nix-ld/lib/ld.so";
        NIX_LD_LIBRARY_PATH = lib.makeLibraryPath eacServiceLibs;
      };
      serviceConfig = {
        ExecStart = "/usr/local/bin/easyanticheat_eos";
        Type = "notify";
        NotifyAccess = "main";
        NonBlocking = true;
        TimeoutStartSec = 10;
      };
    };
  };
}
