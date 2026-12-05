# nixos/system/eac.nix
# Easy Anti-Cheat Linux v2 (Fortnite) via CachyOS's signed EAC kernel and systemd-boot.
# Normal boots stay on GRUB. `sudo fortnite-boot` reboots once into the EAC entry.

{ config, pkgs, lib, ... }:

let
  esp = config.boot.loader.efi.efiSysMountPoint;

  mirror = "https://mirror.cachyos.org/repo/x86_64/cachyos";

  version = "7.3.7";
  pkgrel = "3";
  modDirVersion = "${version}-${pkgrel}-cachyos-eac";

  configAttrs = lib.listToAttrs (
    lib.concatMap
      (
        line:
        let
          m = lib.match "(CONFIG_[^=]+)=([ym])" line;
        in
        lib.optional (m != null) {
          name = lib.elemAt m 0;
          value = lib.elemAt m 1;
        }
      )
      (lib.splitString "\n" (builtins.readFile ./eac-kernel.config))
  );

  kconfig =
    let
      attrName = attr: "CONFIG_" + attr;
    in
    {
      isSet = attr: lib.hasAttr (attrName attr) kconfig;
      getValue = attr: if kconfig.isSet attr then lib.getAttr (attrName attr) kconfig else null;
      isYes = attr: (kconfig.getValue attr) == "y";
      isNo = attr: (kconfig.getValue attr) == "n";
      isModule = attr: (kconfig.getValue attr) == "m";
      isEnabled = attr: (kconfig.isModule attr) || (kconfig.isYes attr);
      isDisabled = attr: (!(kconfig.isSet attr)) || (kconfig.isNo attr);
    }
    // configAttrs;

  eacKernel = lib.makeOverridable (
    {
      features ? {
        ia32Emulation = true;
        efiBootStub = true;
      },
      kernelPatches ? [ ],
      randstructSeed ? "",
    }:
    pkgs.stdenvNoCC.mkDerivation {
      pname = "linux-cachyos-eac";
      inherit version;

      src = pkgs.fetchurl {
        url = "${mirror}/linux-cachyos-eac-${version}-${pkgrel}-x86_64.pkg.tar.zst";
        hash = "sha256-HwFpVfMGTW0ui8KSYP62ps7hXAXOqGVqk1t1kNNNTMM=";
      };

      nativeBuildInputs = [
        pkgs.zstd
        pkgs.kmod
      ];

      dontUnpack = true;
      dontStrip = true;
      dontPatchELF = true;
      dontFixup = true;

      installPhase = ''
        mkdir -p $out/lib/modules extract
        tar --zstd -xf $src -C extract usr/lib/modules
        cp -r extract/usr/lib/modules/${modDirVersion} $out/lib/modules/
        mv $out/lib/modules/${modDirVersion}/vmlinuz $out/bzImage
        depmod -b $out -a ${modDirVersion}
      '';

      passthru = {
        inherit
          modDirVersion
          features
          kernelPatches
          randstructSeed
          ;
        config = kconfig;
        configfile = ./eac-kernel.config;
        target = "bzImage";
        isZen = false;
        isHardened = false;
        isLibre = false;
        buildDTBs = false;
        isLTS = false;
        baseVersion = version;
        kernelOlder = lib.versionOlder version;
        kernelAtLeast = lib.versionAtLeast version;
        commonMakeFlags = [ ];
        stdenv = pkgs.stdenv;
      };
    }
  ) { };

  signedSystemdBoot = pkgs.stdenvNoCC.mkDerivation {
    pname = "systemd-boot-cachyos-signed";
    version = "262.2_1";

    src = pkgs.fetchurl {
      url = "${mirror}/systemd-boot-cachyos-signed-262.2_1-1-x86_64.pkg.tar.zst";
      hash = "sha256-VVOov5qZydkkFEFOmRT7A1YIrr8AnDea8NNnJXqt/KY=";
    };

    nativeBuildInputs = [ pkgs.zstd ];

    dontUnpack = true;
    dontFixup = true;

    installPhase = ''
      mkdir -p $out extract
      tar --zstd -xf $src -C extract usr/lib/systemd/boot/efi/systemd-bootx64.efi.signed
      cp extract/usr/lib/systemd/boot/efi/systemd-bootx64.efi.signed $out/systemd-bootx64.efi
    '';
  };

  eacCa = pkgs.stdenvNoCC.mkDerivation {
    pname = "cachyos-eac-signing-key";
    version = "1";

    src = pkgs.fetchurl {
      url = "${mirror}/cachyos-eac-signing-key-1-2-any.pkg.tar.zst";
      hash = "sha256-qnr47+0KwggYoPxCMiFQckI3arqzJJusQVJN3ztLxI0=";
    };

    nativeBuildInputs = [ pkgs.zstd ];

    dontUnpack = true;
    dontFixup = true;

    installPhase = ''
      mkdir -p $out extract
      tar --zstd -xf $src -C extract usr/share/cachyos-eac
      cp extract/usr/share/cachyos-eac/* $out/
    '';
  };

  fortniteBoot = pkgs.writeShellApplication {
    name = "fortnite-boot";
    runtimeInputs = with pkgs; [
      efibootmgr
      util-linux
      gnused
      coreutils
      systemd
    ];
    text = ''
      if [ "$(id -u)" -ne 0 ]; then
        echo "run it with sudo" >&2
        exit 1
      fi

      sb=$(od -An -tx1 -j4 -N1 /sys/firmware/efi/efivars/SecureBoot-8be4df61-93ca-11d2-aa0d-00e098032b8c | tr -d ' ')
      if [ "$sb" != "01" ]; then
        echo "Secure Boot is off, EAC won't pass. Turn it on in the BIOS first." >&2
        exit 1
      fi

      if [ ! -f ${esp}/loader/entries/nixos-eac.conf ]; then
        echo "${esp}/loader/entries/nixos-eac.conf is missing, rebuild first" >&2
        exit 1
      fi

      entry=$(efibootmgr | sed -n 's/^Boot\([0-9A-Fa-f]\{4\}\)\*\? CachyOS EAC\b.*/\1/p' | sed -n 1p)

      if [ -z "$entry" ]; then
        part=$(findmnt -no SOURCE ${esp})
        disk="/dev/$(lsblk -no PKNAME "$part")"
        partnum=$(cat "/sys/class/block/$(basename "$part")/partition")
        order=$(efibootmgr | sed -n 's/^BootOrder: //p')
        efibootmgr -q -c -d "$disk" -p "$partnum" -L "CachyOS EAC" -l '\EFI\cachyos-eac\systemd-bootx64.efi'
        efibootmgr -q -o "$order"
        entry=$(efibootmgr | sed -n 's/^Boot\([0-9A-Fa-f]\{4\}\)\*\? CachyOS EAC\b.*/\1/p' | sed -n 1p)
      fi

      efibootmgr -q -n "$entry"
      echo "next boot goes to CachyOS EAC (Boot$entry), rebooting"
      systemctl reboot
    '';
  };
in
{
  specialisation.eac.configuration = {
    system.nixos.tags = [ "eac" ];

    boot.kernelPackages = lib.mkForce (
      (pkgs.linuxPackagesFor eacKernel).extend (
        self: super: {
          cpupower = pkgs.cachyosKernels."linuxPackages-cachyos-latest".cpupower;
        }
      )
    );
    boot.extraModulePackages = lib.mkForce [ ];
    virtualisation.virtualbox.host.enable = lib.mkForce false;

    security.lsm = lib.mkForce [
      "landlock"
      "lockdown"
      "yama"
      "integrity"
      "bpf"
    ];

    boot.kernelParams = [
      "lockdown=integrity"
      "iommu.passthrough=0"
      "intel_iommu=on"
      "module.sig_enforce=1"
      "sysctl.kernel.kexec_load_disabled=1"
    ];
  };

  boot.loader.grub.extraInstallCommands = ''
    eac="$1/specialisation/eac"
    if [ -e "$eac/kernel" ]; then
      kernel=$(${pkgs.coreutils}/bin/readlink -f "$eac/kernel")
      initrd=$(${pkgs.coreutils}/bin/readlink -f "$eac/initrd")
      kname=$(echo "''${kernel#/nix/store/}" | ${pkgs.coreutils}/bin/tr / -)
      iname=$(echo "''${initrd#/nix/store/}" | ${pkgs.coreutils}/bin/tr / -)

      if [ ! -e "${esp}/kernels/$kname" ] || [ ! -e "${esp}/kernels/$iname" ]; then
        echo "ERROR: EAC kernel or initrd not found in ${esp}/kernels" >&2
        exit 1
      fi

      if ! ${pkgs.sbsigntool}/bin/sbverify --cert ${eacCa}/cachyos-eac-ca.crt "${esp}/kernels/$kname" >/dev/null 2>&1; then
        echo "ERROR: ${esp}/kernels/$kname is not signed by CachyOS EAC CA" >&2
        exit 1
      fi

      ${pkgs.coreutils}/bin/mkdir -p ${esp}/EFI/cachyos-eac ${esp}/loader/entries
      if ! ${pkgs.diffutils}/bin/cmp -s ${signedSystemdBoot}/systemd-bootx64.efi ${esp}/EFI/cachyos-eac/systemd-bootx64.efi; then
        ${pkgs.coreutils}/bin/install -m644 ${signedSystemdBoot}/systemd-bootx64.efi ${esp}/EFI/cachyos-eac/systemd-bootx64.efi
      fi

      ${pkgs.coreutils}/bin/cat > ${esp}/loader/entries/nixos-eac.conf <<EOF
    title NixOS (EAC)
    linux /kernels/$kname
    initrd /kernels/$iname
    options init=$(${pkgs.coreutils}/bin/readlink -f "$eac")/init $(${pkgs.coreutils}/bin/cat "$eac/kernel-params")
    EOF

      ${pkgs.coreutils}/bin/printf 'default nixos-eac.conf\ntimeout 0\n' > ${esp}/loader/loader.conf
      echo "eac: wrote ${esp}/loader/entries/nixos-eac.conf"
    fi
  '';

  environment.etc."cachyos-eac/cachyos-eac-ca.der".source = "${eacCa}/cachyos-eac-ca.der";

  environment.systemPackages = [
    fortniteBoot
    pkgs.efibootmgr
  ];
}
