# home/gta4.nix
# gta iv complete edition, fusionfix + various fixes + console visuals + radio
# restoration in raster mode, or xoxor4d's rtx remix compat mod in rtx mode.
# `gta4-mods raster|rtx|status|remove` switches without a rebuild.

{ config, pkgs, lib, ... }:

let
  appId    = "12210";
  protonGE = "GE-Proton11-7-x86_64";
  launchOptions = ''WINEDLLOVERRIDES="dinput8,d3d9=n,b" %command%'';
  steamUserIds = [ "1201891252" "771323558" ];

  steamRoot = "${config.home.homeDirectory}/.local/share/Steam";
  gameDir   = "${steamRoot}/steamapps/common/Grand Theft Auto IV/GTAIV";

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

  gta4Mods = pkgs.writeShellApplication {
    name = "gta4-mods";
    runtimeInputs = with pkgs; [ coreutils findutils gnused rsync protontricks ];
    text = ''
      GAME="${gameDir}"
      STATE="$GAME/.nix-gta4"
      PREFIX="${steamRoot}/steamapps/compatdata/${appId}/pfx"
      CFG="$GAME/plugins/GTAIV.EFLC.FusionFix.cfg"

      tree_for() {
        case "$1" in
          raster) echo "${rasterTree}" ;;
          rtx)    echo "${rtxTree}" ;;
          *)      echo "unknown mode $1, use raster or rtx" >&2; exit 1 ;;
        esac
      }

      require_game() {
        if [ ! -f "$GAME/GTAIV.exe" ]; then
          echo "gta4: not installed at $GAME, skipping"
          exit 0
        fi
        mkdir -p "$STATE"
        touch "$STATE/files"
      }

      current_mode() {
        cat "$STATE/mode" 2>/dev/null || echo raster
      }

      swap_cfg() {
        local from="$1" to="$2"
        if [ "$from" = "$to" ] || [ ! -f "$STATE/mode" ]; then
          if [ "$to" = rtx ] && [ ! -f "$CFG" ]; then
            install -Dm644 ${rtxFusionCfg} "$CFG"
          fi
          return
        fi
        if [ -f "$CFG" ]; then
          cp "$CFG" "$STATE/fusionfix-$from.cfg"
          rm "$CFG"
        fi
        if [ -f "$STATE/fusionfix-$to.cfg" ]; then
          cp "$STATE/fusionfix-$to.cfg" "$CFG"
        elif [ "$to" = rtx ]; then
          install -Dm644 ${rtxFusionCfg} "$CFG"
        fi
      }

      apply() {
        local mode="$1" tree
        tree=$(tree_for "$mode")

        if [ "$(cat "$STATE/tree" 2>/dev/null)" = "$tree" ]; then
          echo "gta4: $mode mods already in place"
          return
        fi

        swap_cfg "$(current_mode)" "$mode"

        LC_ALL=C comm -23 "$STATE/files" "$tree/.gta4-files" | while IFS= read -r path; do
          rm -f "$GAME/$path"
        done

        LC_ALL=C comm -13 "$STATE/files" "$tree/.gta4-files" | while IFS= read -r path; do
          if [ -e "$GAME/$path" ] && [ ! -e "$STATE/backup/$path" ]; then
            mkdir -p "$STATE/backup/$(dirname "$path")"
            mv "$GAME/$path" "$STATE/backup/$path"
          fi
        done

        rsync -rLt --chmod=Du+rwx,Fu+rw --exclude=/.gta4-files "$tree/" "$GAME/"

        for dir in update plugins .trex rtx-remix rtx_comp; do
          if [ -d "$GAME/$dir" ]; then
            find "$GAME/$dir" -mindepth 1 -type d -empty -delete
            rmdir "$GAME/$dir" 2>/dev/null || true
          fi
        done

        cp "$tree/.gta4-files" "$STATE/files"
        echo "$tree" > "$STATE/tree"
        echo "$mode" > "$STATE/mode"
        echo "gta4: switched to $mode"
      }

      prefix() {
        if [ -f "$STATE/d3dx9_43" ]; then
          return
        fi
        if [ ! -d "$PREFIX" ]; then
          echo "gta4: no proton prefix yet, launch the game once and run gta4-mods prefix"
          return
        fi
        if timeout 900 protontricks ${appId} -q d3dx9_43 > "$STATE/protontricks.log" 2>&1; then
          touch "$STATE/d3dx9_43"
          echo "gta4: d3dx9_43 installed into the prefix"
        else
          echo "gta4: protontricks failed, see $STATE/protontricks.log"
        fi
      }

      remove() {
        swap_cfg "$(current_mode)" none
        while IFS= read -r path; do
          rm -f "$GAME/$path"
        done < "$STATE/files"
        if [ -d "$STATE/backup" ]; then
          cp -a "$STATE/backup/." "$GAME/"
        fi
        for dir in update plugins .trex rtx-remix rtx_comp; do
          if [ -d "$GAME/$dir" ]; then
            find "$GAME/$dir" -mindepth 1 -type d -empty -delete
            rmdir "$GAME/$dir" 2>/dev/null || true
          fi
        done
        rm -f "$STATE/files" "$STATE/tree" "$STATE/mode"
        echo "gta4: all managed mods removed"
      }

      cmd="''${1:-sync}"
      require_game

      case "$cmd" in
        raster|rtx)
          apply "$cmd"
          prefix
          ;;
        sync)
          apply "$(current_mode)"
          prefix
          ;;
        prefix)
          prefix
          ;;
        remove)
          remove
          ;;
        status)
          echo "mode:   $(current_mode)"
          echo "tree:   $(cat "$STATE/tree" 2>/dev/null || echo none)"
          echo "files:  $(wc -l < "$STATE/files")"
          if [ -f "$STATE/d3dx9_43" ]; then
            echo "d3dx9:  installed"
          else
            echo "d3dx9:  missing"
          fi
          ;;
        *)
          echo "usage: gta4-mods [raster|rtx|sync|prefix|status|remove]" >&2
          exit 1
          ;;
      esac
    '';
  };

  pythonWithVdf = pkgs.python3.withPackages (ps: [ ps.vdf ]);

  steamConfig = pkgs.writeText "gta4-steam-config.py" ''
    import shutil
    import sys

    import vdf

    kind, path, app_id, value = sys.argv[1:5]


    def child(node, name, create=False):
        for key in node:
            if key.lower() == name.lower():
                return node[key]
        if create:
            node[name] = {}
            return node[name]
        return None


    with open(path, encoding="utf-8") as handle:
        data = vdf.load(handle)

    if kind == "launch":
        node = data
        for part in ("UserLocalConfigStore", "Software", "Valve", "Steam", "apps", app_id):
            node = child(node, part, create=part == app_id)
            if node is None:
                sys.exit(0)
        if node.get("LaunchOptions") == value:
            sys.exit(0)
        node["LaunchOptions"] = value
    else:
        node = data
        for part in ("InstallConfigStore", "Software", "Valve", "Steam"):
            node = child(node, part)
            if node is None:
                sys.exit(0)
        mapping = child(node, "CompatToolMapping", create=True)
        entry = child(mapping, app_id, create=True)
        if entry.get("name") == value:
            sys.exit(0)
        entry.update({"name": value, "config": "", "priority": "250"})

    backup = path + ".pre-gta4.bak"
    try:
        with open(backup, "x"):
            pass
    except FileExistsError:
        pass
    else:
        shutil.copyfile(path, backup)

    with open(path, "w", encoding="utf-8") as handle:
        vdf.dump(data, handle, pretty=True)

    print(f"[gta4] set {kind} for {app_id} in {path}")
  '';

in
{
  home.packages = [ gta4Mods ];

  home.activation.gta4Mods = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    $DRY_RUN_CMD ${gta4Mods}/bin/gta4-mods sync
  '';

  home.activation.gta4Steam = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if ${pkgs.procps}/bin/pgrep -x steam > /dev/null 2>&1; then
      echo "[gta4] steam is running and will overwrite its config on exit, close it and rebuild again"
    fi

    $DRY_RUN_CMD ${pythonWithVdf}/bin/python3 ${steamConfig} compat \
      "${steamRoot}/config/config.vdf" "${appId}" "${protonGE}"

    for uid in ${lib.concatStringsSep " " steamUserIds}; do
      vdf_file="${steamRoot}/userdata/$uid/config/localconfig.vdf"
      [ -f "$vdf_file" ] || continue
      $DRY_RUN_CMD ${pythonWithVdf}/bin/python3 ${steamConfig} launch \
        "$vdf_file" "${appId}" ${lib.escapeShellArg launchOptions}
    done
  '';
}
