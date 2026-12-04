{
  stdenvNoCC,
  fetchurl,
  rpm,
  cpio,
  sbsigntool,
  openssl,
  sources,
}:
rec {
  # openSUSE Secure Boot CA, as DER (for `sbctl enroll-keys --custom`) and PEM.
  opensuseCA = stdenvNoCC.mkDerivation {
    pname = "opensuse-secureboot-ca";
    version = "2013";
    src = fetchurl { inherit (sources.shim) urls hash; };
    nativeBuildInputs = [
      rpm
      cpio
      openssl
    ];
    dontUnpack = true;
    installPhase = ''
      rpm2cpio $src > payload.cpio
      cpio -idm --quiet ./usr/share/efi/x86_64/shim-opensuse.der < payload.cpio
      mkdir -p $out
      cp usr/share/efi/x86_64/shim-opensuse.der $out/opensuse-ca.der
      openssl x509 -inform DER -in $out/opensuse-ca.der -out $out/opensuse-ca.pem
      # Pin the exact CA so a tampered rpm can't swap it out.
      fp=$(openssl x509 -in $out/opensuse-ca.pem -noout -fingerprint -sha256 | cut -d= -f2)
      test "$fp" = "20:7C:5D:A8:02:26:97:33:F7:E6:9B:FB:38:DD:DC:35:DC:13:97:47:DC:75:1D:C9:BB:04:C6:9D:5B:EF:BB:7D"
    '';
    meta.description = "openSUSE Secure Boot CA certificate (on Epic's EAC well-known key list)";
  };

  # openSUSE's systemd-boot, signed by the openSUSE CA. Must never be re-signed.
  opensuseSystemdBoot = stdenvNoCC.mkDerivation {
    pname = "systemd-boot-opensuse-signed";
    inherit (sources.systemd-boot) version;
    src = fetchurl { inherit (sources.systemd-boot) urls hash; };
    nativeBuildInputs = [
      rpm
      cpio
      sbsigntool
    ];
    dontUnpack = true;
    dontFixup = true;
    installPhase = ''
      rpm2cpio $src > payload.cpio
      cpio -idm --quiet ./usr/lib/systemd/boot/efi/systemd-bootx64.efi < payload.cpio
      mkdir -p $out
      cp usr/lib/systemd/boot/efi/systemd-bootx64.efi $out/systemd-bootx64.efi
      sbverify --cert ${opensuseCA}/opensuse-ca.pem $out/systemd-bootx64.efi
    '';
    meta.description = "openSUSE-signed systemd-boot ${sources.systemd-boot.version}";
  };
}
