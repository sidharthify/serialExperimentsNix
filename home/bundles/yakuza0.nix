# home/bundles/yakuza0.nix
# builds yakuza0-mods.zip for home/yakuza0.nix to download.
#   nix build --impure -f /etc/nixos/home/bundles/yakuza0.nix

{ pkgs ? import (builtins.getFlake "/etc/nixos").inputs.nixpkgs {
    system = "x86_64-linux";
    config.allowUnfree = true;
  }
, archiveDir ? "${builtins.getEnv "HOME"}/Documents/yakuza0-mods"
}:

let
  lib = pkgs.lib;

  nexusArchive = name: sha256: pkgs.requireFile {
    inherit name sha256;
    message = ''
      ${name} is a Nexus download, so nix can't fetch it by itself.
      Put it in ${archiveDir} and run

        nix-store --add-fixed sha256 ${archiveDir}/${name}
    '';
  };

  srmmVersion = "5.0.5";

  srmmWindows = pkgs.fetchurl {
    url    = "https://github.com/SRMM-Studio/ShinRyuModManager/releases/download/v${srmmVersion}/ShinRyuModManager-Windows-${srmmVersion}.zip";
    sha256 = "0hf77wzrsxpfs0r4qs40gm6inx1j7ax85vphw7wiw5rv6rm8fb02";
  };

  srmmLinux = pkgs.fetchurl {
    url    = "https://github.com/SRMM-Studio/ShinRyuModManager/releases/download/v${srmmVersion}/ShinRyuModManager-Linux-${srmmVersion}.zip";
    sha256 = "1vzczl64zqcnvw7a6mccjq1n576rlfmv7lr2hphkpazayvf8spdn";
  };

  srmm = pkgs.runCommand "shin-ryu-mod-manager-${srmmVersion}" {
    nativeBuildInputs = [ pkgs.unzip ];
  } ''
    mkdir -p $out/windows $out/linux
    unzip -q ${srmmWindows} -d $out/windows
    unzip -q ${srmmLinux} -d $out/linux
    chmod +x $out/linux/ShinRyuModManager
  '';

  hdCharacterTextures = pkgs.runCommand "yakuza0-hd-character-textures" {
    src = pkgs.fetchurl {
      url    = "https://gamebanana.com/dl/445965";
      name   = "hd_character_textures_a5509.zip";
      sha256 = "1znlk5zhkc2d4ac729ilwij5nl151x047g8fx785s2rrlgqmfph4";
    };
    nativeBuildInputs = [ pkgs.unzip ];
  } ''
    unzip -q $src -d work
    mv work/data $out
    cat > $out/mod-meta.yaml << 'EOF'
    Name: HD Character Textures
    Author: noko12312
    Version: 5082018
    Description: "Gameplay character models use the 4x cutscene textures."
    EOF
  '';

  lodmod = pkgs.runCommand "yakuza0-lodmod-b7-p4" {
    src = pkgs.fetchurl {
      url    = "https://gamebanana.com/dl/1463238";
      name   = "lodmod_yakuza0_b7-p4.zip";
      sha256 = "0rb900ffd7q03g6zvqnpjf62rbm7adkd7bca382dzrhldk9mj8c1";
    };
    nativeBuildInputs = [ pkgs.unzip ];
  } ''
    unzip -q $src -d work
    mv work/patches $out
  '';

  localModsArchive = nexusArchive "yakuza0-local-mods-1.tar" "1f9lnlh5a2vqnab4pc181j2nk14s8g99lqvrr58l7mq0bvg2p6cm";

  localMods = pkgs.runCommand "yakuza0-local-mods" { } ''
    mkdir $out
    tar -xf ${localModsArchive} -C $out
  '';

  unpackNexus = { name, archive, sha256, folder }:
    pkgs.runCommand "yakuza0-${name}" {
      nativeBuildInputs = [ pkgs.unzip pkgs.unrar pkgs.p7zip ];
    } ''
      src=${nexusArchive archive sha256}
      mkdir work
      cd work
      case "$src" in
        *.rar) unrar x -inul "$src" ./ ;;
        *.zip) unzip -q "$src" ;;
        *.7z)  7z x -bd -y "$src" > /dev/null ;;
      esac
      mv "${folder}" $out
    '';

  hdProject = unpackNexus {
    name    = "hd-project";
    archive = "yakuza0-hd-project-0.4.rar";
    sha256  = "1waqn09x42j8c0bcgrzl5xdh0222md9mfpxfbdmcj68fvvjw59sv";
    folder  = "HDProject";
  };

  styleIcons = unpackNexus {
    name    = "upscaled-style-icons";
    archive = "yakuza0-upscaled-style-icons-1.0.zip";
    sha256  = "0m8ggqlz4w7fy9vzhn3chw6f68s4pj7f8jk9s84wicl5r12c1q3h";
    folder  = "StyleIconUpscale";
  };

  hdMinimap = unpackNexus {
    name    = "hd-minimap";
    archive = "yakuza0-hd-minimap-1.5.7z";
    sha256  = "1h1in9gm77mqi5x3sqqlq1m1zf32dh2k1rzf8i8l63zhkj13aqiw";
    folder  = "HD Mini-Map 0";
  };

  exactions = unpackNexus {
    name    = "exactions";
    archive = "yakuza0-exactions-3.5.1.rar";
    sha256  = "0qcjgih4nv4ap65jngcbc465c6zqrhzd46wdibvm6nn08y2ljcga";
    folder  = "Exactions";
  };

  mods = {
    "4K Font"               = "${localMods}/4K Font";
    "PS4 Buttons"           = "${localMods}/PS4 Buttons";
    "HD Character Textures" = "${hdCharacterTextures}";
    "Yakuza 0 HD Project"   = "${hdProject}";
    "Upscaled Style Icons"  = "${styleIcons}";
    "HD Mini-Map 0"         = "${hdMinimap}";
    "Exactions"             = "${exactions}";
  };
in
pkgs.runCommand "yakuza0-mods.zip" {
  nativeBuildInputs = [ pkgs.zip ];
} ''
  mkdir -p stage/mods
  ln -s ${srmm} stage/srmm
  ln -s ${lodmod} stage/lodmod
  ${lib.concatStrings (lib.mapAttrsToList (name: src: ''
    ln -s "${src}" "stage/mods/${name}"
  '') mods)}
  cd stage
  zip -qr -X $out .
''
