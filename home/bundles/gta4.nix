# home/bundles/gta4.nix
# builds gta4-raster.zip and gta4-rtx.zip for home/gta4.nix to download.
#   nix build --impure -f /etc/nixos/home/bundles/gta4.nix raster
#   nix build --impure -f /etc/nixos/home/bundles/gta4.nix rtx

{ pkgs ? import (builtins.getFlake "/etc/nixos").inputs.nixpkgs {
    system = "x86_64-linux";
    config.allowUnfree = true;
  }
}:

let
  lib = pkgs.lib;

  gh = owner: repo: tag: file: name: sha256: pkgs.fetchurl {
    url = "https://github.com/${owner}/${repo}/releases/download/${tag}/${file}";
    inherit name sha256;
  };

  fusionFixZip = gh "ThirteenAG" "GTAIV.EFLC.FusionFix" "v5.1.2" "GTAIV.EFLC.FusionFix.zip"
    "gtaiv-fusionfix-5.1.2.zip" "0l14pch0im9k0q4rzfg3w0mp8z5d0y23gi40vzr9vw6jl9kl13qk";

  variousFixesParts = [
    (gh "valentyn-l" "GTAIV.EFLC.Various.Fixes" "verified_2.4" "Installation.through.Fusion.Overloader.part1.rar"
      "gtaiv-various-fixes-2.4.part1.rar" "1wgfc6cbbd61fp8djnzj7rr1i1ih0yhgf8df2qdzdgnijskhgri4")
    (gh "valentyn-l" "GTAIV.EFLC.Various.Fixes" "verified_2.4" "Installation.through.Fusion.Overloader.part2.rar"
      "gtaiv-various-fixes-2.4.part2.rar" "02b541aavgksz1lpsrz1p8pc1lzhhx8vn2wkqlgncila95kcfa4m")
    (gh "valentyn-l" "GTAIV.EFLC.Various.Fixes" "verified_2.4" "Installation.through.Fusion.Overloader.part3.rar"
      "gtaiv-various-fixes-2.4.part3.rar" "0kr4c8rxj242vxvd82crw4bzqq7fgp2g30vda2kdfj3y3rrq6rwh")
  ];

  consoleVisual = part: sha256: gh "Tomasak" "Console-Visuals" "latest" "Console.${part}.zip"
    "gtaiv-console-${part}-2026-05-03.zip" sha256;

  consoleAnims        = consoleVisual "Anims"           "1pvkr7dzshy6kdpqps9nj63qlz220pmxig0gamh7ds1zchfdzq4q";
  consoleFences       = consoleVisual "Fences"          "0zxk2k7584md36xank49nwcwx0q92b3cp3hydrd0hxbkk241q710";
  consoleLoading      = consoleVisual "Loading.Screens" "1vhfw26pfsg7k46yzmrh2rga2p25bmri3hygcbyxmncvqzphsf50";
  consolePeds         = consoleVisual "Peds"            "08cw8a8lmfwd9l0p2a6h89sd8rl9nxx8i8jf8bzmcl8bmccyyvd1";
  consoleVegetation   = consoleVisual "Vegetation"      "0p8775yf4ga1j8fqkrm9wic9wxrlvnhn9jn85s2612zr16x5jpib";

  radioRar = gh "Tomasak" "GTA-Downgraders" "iv-latest" "Radio.Restoration.Mod.23-05-2025.rar"
    "gtaiv-radio-restoration-2025-05-23.rar" "0yw8mawmdz2wzv8ny4rgffpd8n6v9m09zvn73mrw3i9si82yxa4k";

  # opALL keeps the post-2018 replacement songs next to the restored ones,
  # opVANILLA is the original 2008 tracklist only
  radioOption = "opALL";

  rtxVersion = "1.8.0";
  rtxCompZip = gh "xoxor4d" "gta4-rtx" "v${rtxVersion}" "GTAIV-Remix-CompatibilityMod-${rtxVersion}.zip"
    "GTAIV-Remix-CompatibilityMod-${rtxVersion}.zip" "16aaxf7k8dd1c8cdisvah8r4lc603wrhj0hnhd9b7iig6hxlh7c7";
  rtxRuntimeZip = gh "xoxor4d" "gta4-rtx" "v${rtxVersion}" "GTAIV-Remix-RemixRuntime-${rtxVersion}.zip"
    "GTAIV-Remix-RemixRuntime-${rtxVersion}.zip" "1sq2hkvi6zjlcff74zdkn4mg0qj9mbm6d235qwhp3zhdq9znrd3x";

  rtxBaseMod = pkgs.fetchzip {
    url    = "https://github.com/xoxor4d/gta4-rtx-base-mod/archive/c8bad49d384a4f38d48276685cf7f02d2cf34bb4.tar.gz";
    name   = "gta4-rtx-base-mod-c8bad49";
    hash   = "sha256-+wxxRnHSSUSUI1Up8Ufk59imB/k6nbltSmStLoHboqU=";
  };

  unpack = name: script: pkgs.runCommand "gta4-${name}" {
    nativeBuildInputs = [ pkgs.unzip pkgs.unrar ];
  } ''
    mkdir -p $out
    ${script}
  '';

  fusionFix = unpack "fusionfix-5.1.2" ''
    unzip -q ${fusionFixZip} -d $out
  '';

  variousFixes = unpack "various-fixes-2.4" ''
    mkdir work
    ${lib.concatImapStrings (i: p: "ln -s ${p} work/vf.part${toString i}.rar\n") variousFixesParts}
    unrar x -inul work/vf.part1.rar work/
    mv "work/Installation through Fusion Overloader/update" $out/update
  '';

  consoleVisuals = parts: unpack "console-visuals" (lib.concatMapStrings (p: ''
    unzip -qo ${p} -d $out
  '') parts);

  radio = unpack "radio-restoration-${radioOption}" ''
    unrar x -inul ${radioRar} work/
    unzip -qo "work/Resources/Radio Restorer/data1.dat" -d $out
    unzip -qo "work/Resources/Radio Restorer/${radioOption}.dat" -d $out
  '';

  rtxComp = unpack "rtx-compmod-${rtxVersion}" ''
    unzip -q ${rtxCompZip} -d work
    cp -r work/GTAIV-Remix-CompatibilityMod/. $out/
    rm -f $out/*.bat $out/*.pdb
    sed -i 's/^rtx\.upscalerType = 1\r\?$/rtx.upscalerType = 5\r/' $out/rtx.conf
    grep -q '^rtx.upscalerType = 5' $out/rtx.conf
    printf '\r\nrtx.graphicsPreset = 2\r\nrtx.fsr.preset = 1\r\nrtx.integrateIndirectMode = 3\r\n' >> $out/rtx.conf
  '';

  rtxFork = unpack "rtx-fusionfix-fork-${rtxVersion}" ''
    unzip -q ${rtxCompZip} '_installer_options/*' -d work
    cp -r work/_installer_options/FusionFix_RTXRemixFork/. $out/
  '';

  rtxFusionCfg = pkgs.runCommand "gta4-rtx-fusionfix.cfg" {
    nativeBuildInputs = [ pkgs.unzip ];
  } ''
    unzip -p ${rtxCompZip} '_installer_options/mode_fullscreen/plugins/GTAIV.EFLC.FusionFix.cfg' > $out
  '';

  rtxRuntime = unpack "rtx-runtime-${rtxVersion}" ''
    unzip -q ${rtxRuntimeZip} -d $out
    rm -f $out/*.pdb $out/.trex/*.pdb
    mv $out/.trex/rtxio_win10.dll $out/.trex/rtxio.dll
  '';

  rtxBase = pkgs.runCommand "gta4-rtx-base-mod" { } ''
    mkdir -p $out/rtx-remix
    ln -s ${rtxBaseMod}/mods $out/rtx-remix/mods
  '';

  rasterExtras = pkgs.runCommand "gta4-raster-extras" { } ''
    mkdir $out
    printf '%s\n' '-norestrictions' '-nomemrestrict' > $out/commandline.txt
    printf '%s\n' 'd3d9.maxFrameLatency = 1' 'd3d9.numBackBuffers = 3' > $out/dxvk.conf
  '';

  mergeLayers = pkgs.writeText "gta4-merge-layers.py" ''
    import os
    import sys

    out, layers = sys.argv[1], sys.argv[2:]
    dirs = {"": ""}
    files = {}

    for layer in layers:
        for root, _, names in os.walk(layer, followlinks=True):
            rel = os.path.relpath(root, layer)
            parts = [] if rel == "." else rel.split(os.sep)
            canon = ""
            for part in parts:
                key = (canon + "/" + part).lower().lstrip("/")
                if key not in dirs:
                    dirs[key] = (canon + "/" + part).lstrip("/")
                canon = dirs[key]
            for name in names:
                if name == ".gitkeep":
                    continue
                key = (canon + "/" + name).lower().lstrip("/")
                target = files.get(key, (None, (canon + "/" + name).lstrip("/")))[1]
                files[key] = (os.path.realpath(os.path.join(root, name)), target)

    for src, target in files.values():
        dest = os.path.join(out, target)
        os.makedirs(os.path.dirname(dest), exist_ok=True)
        os.symlink(src, dest)

    with open(os.path.join(out, ".gta4-files"), "w") as handle:
        handle.write("".join(sorted(t + "\n" for _, t in files.values())))
  '';

  tree = name: layers: pkgs.runCommand "gta4-tree-${name}" { } ''
    mkdir $out
    ${pkgs.python3}/bin/python3 ${mergeLayers} $out ${lib.concatStringsSep " " layers}
    LC_ALL=C sort -o $out/.gta4-files $out/.gta4-files
  '';

  rasterTree = tree "raster" [
    (consoleVisuals [ consoleAnims consoleFences consoleLoading consolePeds consoleVegetation ])
    fusionFix
    variousFixes
    radio
    rasterExtras
  ];

  rtxTree = tree "rtx" [
    (consoleVisuals [ consoleAnims consoleFences consoleLoading consolePeds ])
    rtxComp
    rtxRuntime
    rtxFork
    rtxBase
    variousFixes
    radio
  ];

  bundle = name: files: pkgs.runCommand "gta4-${name}.zip" {
    nativeBuildInputs = [ pkgs.zip ];
  } ''
    mkdir stage
    ${lib.concatStrings (lib.mapAttrsToList (dest: src: ''
      ln -s ${src} stage/${dest}
    '') files)}
    cd stage
    zip -qr -X $out .
  '';
in
{
  raster = bundle "raster" { tree = rasterTree; };
  rtx    = bundle "rtx" { tree = rtxTree; "rtx-fusionfix.cfg" = rtxFusionCfg; };
}
