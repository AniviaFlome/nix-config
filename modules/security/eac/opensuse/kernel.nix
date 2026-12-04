# openSUSE's Secure Boot signed kernel + signed KMPs, repackaged byte-for-byte into
# the shape NixOS expects from `boot.kernelPackages.kernel`.
#
# Nothing here may modify vmlinuz or any .ko: firmware verifies the kernel against the
# openSUSE CA, and the kernel verifies every module against the openSUSE keys built
# into it. That is why fixup is disabled and the build ends by checking signatures.
{
  lib,
  stdenv,
  stdenvNoCC,
  fetchurl,
  rpm,
  cpio,
  sbsigntool,
  openssl,
  zstd,
  xz,
  kmod,
  sources,
  opensuseCA,
  # Names of entries in `sources.kmps` to merge into the module tree.
  kmps ? [ ],
  # `boot.kernelPackages` always applies `kernel.override { randstructSeed; kernelPatches; features; }`.
  # A prebuilt signed kernel cannot be patched or reconfigured, so requests must already hold.
  kernelPatches ? [ ],
  randstructSeed ? "",
  features ? { },
}:
let
  inherit (sources.kernel) version modDirVersion configFile;

  # Parsed at eval time (no IFD); the build checks it matches the config in the rpm.
  configAttrs = lib.listToAttrs (
    lib.concatMap (
      line:
      let
        m = builtins.match "(CONFIG_[A-Za-z0-9_]+)=(.*)" line;
      in
      lib.optional (m != null) (lib.nameValuePair (builtins.elemAt m 0) (builtins.elemAt m 1))
    ) (lib.splitString "\n" (builtins.readFile configFile))
  );
  config = rec {
    isSet = a: configAttrs ? "CONFIG_${a}";
    getValue = a: if isSet a then configAttrs."CONFIG_${a}" else null;
    isYes = a: getValue a == "y";
    isNo = a: getValue a == "n";
    isModule = a: getValue a == "m";
    isEnabled = a: isModule a || isYes a;
    isDisabled = a: !(isSet a) || isNo a;
  }
  // configAttrs;

  # What this build provides, in the vocabulary of `boot.kernel.features`.
  providedFeatures = {
    ia32Emulation = config.isYes "IA32_EMULATION";
    netfilterRPFilter =
      config.isEnabled "IP_NF_MATCH_RPFILTER" && config.isEnabled "IP6_NF_MATCH_RPFILTER";
    efiBootStub = config.isYes "EFI_STUB";
    criu = config.isYes "CHECKPOINT_RESTORE";
    debug = config.isYes "DEBUG_INFO";
  };
  missingFeatures = lib.attrNames (
    lib.filterAttrs (n: v: v == true && !(providedFeatures.${n} or false)) features
  );
in
assert lib.assertMsg (kernelPatches == [ ])
  "opensuse-eac-kernel: boot.kernelPatches must be empty in the EAC specialisation (the kernel is a prebuilt, signed binary).";
assert lib.assertMsg (
  randstructSeed == ""
) "opensuse-eac-kernel: boot.kernel.randstructSeed cannot be applied to a prebuilt kernel.";
assert lib.assertMsg (missingFeatures == [ ])
  "opensuse-eac-kernel: requested boot.kernel.features not provided by the openSUSE kernel: ${toString missingFeatures}";
stdenvNoCC.mkDerivation {
  pname = "linux-opensuse-eac";
  inherit version;

  srcs = map (src: fetchurl { inherit (src) urls hash; }) (
    [ sources.kernel.rpm ] ++ map (n: sources.kmps.${n}) kmps
  );
  nativeBuildInputs = [
    rpm
    cpio
    sbsigntool
    openssl
    zstd
    xz
    kmod
  ];

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;
  # Never strip, patchelf, compress or otherwise touch the signed payloads.
  dontFixup = true;

  installPhase = ''
    runHook preInstall

    mkdir root
    for s in $srcs; do
      # Not a pipe: cpio stops at the trailer, and rpm2cpio's SIGPIPE would fail the build.
      rpm2cpio "$s" > payload.cpio
      (cd root && cpio -idm --quiet < ../payload.cpio)
    done

    moddir=root/usr/lib/modules/${modDirVersion}
    test -f "$moddir/vmlinuz" || { echo "vmlinuz missing from rpm"; exit 1; }

    if ! cmp -s "$moddir/config" ${configFile}; then
      echo "kernel config in the repo does not match the rpm; rerun update.py"
      exit 1
    fi

    mkdir -p $out/lib/modules/${modDirVersion}
    cp -a "$moddir/vmlinuz" $out/bzImage
    cp -a "$moddir/System.map" "$moddir/config" $out/
    cp -a "$moddir/kernel" "$moddir/modules.builtin" "$moddir/modules.builtin.modinfo" \
      "$moddir/modules.order" $out/lib/modules/${modDirVersion}/
    if [ -d "$moddir/updates" ]; then
      cp -a "$moddir/updates" $out/lib/modules/${modDirVersion}/
      # nixpkgs' module aggregator treats modules past modules.order's line count as
      # external and looks up their .ko.cer; KMPs carry no cert, so list them here.
      (cd $out/lib/modules/${modDirVersion} && find updates -name '*.ko*' | sed -E 's/\.(zst|xz|gz)$//' | sort >> modules.order)
    fi
    # The aggregator appends per-module certs to modules.cer; the openSUSE keys are
    # already built into the kernel.
    : > $out/lib/modules/${modDirVersion}/modules.cer
    # With no extra module packages, the aggregator only symlinks this tree and
    # never runs depmod.
    depmod -b $out -F $out/System.map -a ${modDirVersion}

    sbverify --cert ${opensuseCA}/opensuse-ca.pem $out/bzImage

    bad=0
    while IFS= read -r -d "" ko; do
      case "$ko" in
        *.zst) tailbytes=$(zstd -dc "$ko" | tail -c 28) ;;
        *.xz) tailbytes=$(xz -dc "$ko" | tail -c 28) ;;
        *) tailbytes=$(tail -c 28 "$ko") ;;
      esac
      if [ "$tailbytes" != "~Module signature appended~" ]; then
        echo "UNSIGNED module: $ko"; bad=1
      fi
    done < <(find $out/lib/modules -name '*.ko*' -print0)
    [ $bad = 0 ] || exit 1

    runHook postInstall
  '';

  passthru = {
    inherit
      config
      modDirVersion
      stdenv
      kmps
      kernelPatches
      ;
    features = providedFeatures;
    configfile = configFile;
    baseVersion = version;
    target = "bzImage";
    buildDTBs = false;
    withRust = config.isYes "RUST";
    isLTS = false;
    isZen = false;
    isHardened = false;
    isModular = true;
    kernelOlder = lib.versionOlder version;
    kernelAtLeast = lib.versionAtLeast version;
  };

  meta = {
    description = "openSUSE Tumbleweed signed kernel ${modDirVersion} for EAC Linux v2 boots";
    platforms = [ "x86_64-linux" ];
    license = lib.licenses.gpl2Only;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
