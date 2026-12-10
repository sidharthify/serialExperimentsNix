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

  bundleRepo   = "sidharthify/nix-mod-bundles";
  bundleTag    = "2026-12-10";
  rasterSha256 = "01fe35e1a31e720687212f140c85bdd62ec10e11a93b1ae559870d31c01432f6";
  rtxSha256    = "faf4e2c0d227c13e893ec1f1cece398a9156bbc7af3311eeec5b167bf82e3e6e";

  fetchModBundle = import ./mod-bundle.nix { inherit pkgs; };

  gta4Mods = pkgs.writeShellApplication {
    name = "gta4-mods";
    runtimeInputs = with pkgs; [ coreutils findutils gnused rsync protontricks fetchModBundle ];
    text = ''
      GAME="${gameDir}"
      STATE="$GAME/.nix-gta4"
      PREFIX="${steamRoot}/steamapps/compatdata/${appId}/pfx"
      CFG="$GAME/plugins/GTAIV.EFLC.FusionFix.cfg"
      WORK="$HOME/.cache/mod-bundles/gta4"
      RTX_CFG="$WORK/rtx-fusionfix.cfg"

      bundle_asset() {
        case "$1" in
          raster) echo gta4-raster.zip ;;
          rtx)    echo gta4-rtx.zip ;;
          *)      echo "unknown mode $1, use raster or rtx" >&2; exit 1 ;;
        esac
      }

      bundle_sha() {
        case "$1" in
          raster) echo "${rasterSha256}" ;;
          rtx)    echo "${rtxSha256}" ;;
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
            install -Dm644 "$RTX_CFG" "$CFG"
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
          install -Dm644 "$RTX_CFG" "$CFG"
        fi
      }

      apply() {
        local mode="$1" sha asset tree="$WORK/tree"
        sha=$(bundle_sha "$mode")
        asset=$(bundle_asset "$mode")

        if [ "$(cat "$STATE/tree" 2>/dev/null)" = "$sha" ]; then
          echo "gta4: $mode mods already in place"
          return
        fi

        if ! fetch-mod-bundle "gta4-$mode" "${bundleRepo}" "${bundleTag}" "$asset" "$sha" "$WORK"; then
          echo "gta4: couldn't get the $mode bundle, nothing changed"
          return 1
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
        echo "$sha" > "$STATE/tree"
        echo "$mode" > "$STATE/mode"
        rm -rf "$WORK"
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
    if [ ! -f "${gameDir}/GTAIV.exe" ]; then
      echo "gta4: not installed at ${gameDir}, skipping"
    elif [ -n "$DRY_RUN_CMD" ]; then
      echo "gta4: would sync mods"
    else
      ${gta4Mods}/bin/gta4-mods sync || echo "gta4: mod sync failed, run gta4-mods sync to retry"
    fi
  '';

  home.activation.gta4Steam = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [ -f "${gameDir}/GTAIV.exe" ]; then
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
    fi
  '';
}
