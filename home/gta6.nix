# home/gta6.nix
# larpcity linux/proton runner for the xbox series dump, tuned for the rx 9060 xt.
# `gta6 setup|play|update|status|log|save`

{ config, pkgs, lib, ... }:

let
  home    = config.home.homeDirectory;
  larpDir = "${home}/Games/larpcity";
  gameDir = "${home}/Games/Grand Theft Auto VI";

  protonGE = (pkgs.proton-ge-bin.overrideAttrs (old: rec {
    version = "GE-Proton11-17";
    src = pkgs.fetchzip {
      url  = "https://github.com/GloriousEggroll/proton-ge-custom/releases/download/${version}/${version}-x86_64.tar.gz";
      hash = "sha256-dZQ1aV2tC5OD0Z/6HrctckTeWTXYP1h3fPy2Hhj1IzE=";
    };
  })).steamcompattool;

  linuxEnv = pkgs.writeText "larp-linux.env" ''
    PROTONPATH="${protonGE}"
    LARP_GAME_EXE="${gameDir}"
    LARP_LINUX_GPU="amd"

    # copy queue on sdma instead of compute, 54 -> 34 ms on a 9060 xt (#498)
    LARP_RADV_TRANSFER_QUEUE="1"
    # rdna4 bvh8 builder gpuvm fault, device lost after 6-20 min with rt on (#1761)
    RADV_DEBUG="bvh4"

    # fsr fg 4.0.2 only shows up when larp.exe reports win11 (#2984)
    LARP_FSR_FG_VERSION="4.0"
    LARP_DISPLAY_MODE="borderless"
    # auto only looks once at launch, so a dualsense paired later still got key caps
    LARP_PROMPTS="playstation"

    # kerosene loader sits in larp/bin as xinput1_4.dll
    WINEDLLOVERRIDES="xinput1_4=n,b"

    MESA_SHADER_CACHE_DIR="${home}/.cache/larp/mesa"
    MESA_SHADER_CACHE_MAX_SIZE="32G"
  '';

  gta6 = pkgs.writeShellApplication {
    name = "gta6";
    runtimeInputs = with pkgs; [
      umu-launcher winetricks cabextract curl jq unzip coreutils gnused gamemode procps
    ];
    text = ''
      LARP="${larpDir}/Larp"
      DATA="${home}/.local/share/larp"
      export GAMEID=umu-default
      export PROTONPATH="${protonGE}"
      export WINEPREFIX="$DATA/pfx"
      cd "${home}"

      require_larp() {
        if [ ! -x "$LARP/linux/run.sh" ]; then
          echo "gta6: no larp at $LARP, run gta6 update" >&2
          exit 1
        fi
      }

      setup() {
        require_larp
        "$LARP/linux/setup.sh"
        umu-run reg add 'HKCU\Software\Wine\AppDefaults\larp.exe' /v Version /d win11 /f
        echo "gta6: larp.exe set to win11 in the prefix"
      }

      update() {
        local api rel tag kind zip url sum sumurl
        api=$(curl -fsSL 'https://api.github.com/repos/larpcity/larp/releases?per_page=30')
        kind=UPDATE
        if [ ! -d "$LARP" ]; then
          kind=FULL
        fi
        rel=$(jq -c --arg k "linux-$kind.zip" '[.[] | select(.prerelease | not) | select(any(.assets[]; .name | endswith($k)))][0]' <<< "$api")
        tag=$(jq -r '.tag_name' <<< "$rel")
        if [ -z "$tag" ] || [ "$tag" = null ]; then
          echo "gta6: no linux release found" >&2
          exit 1
        fi
        if [ "$(cat "${larpDir}/.version" 2>/dev/null)" = "$tag" ]; then
          echo "gta6: already on $tag"
          return
        fi
        zip=$(jq -r --arg k "linux-$kind.zip" '[.assets[] | select(.name | endswith($k))][0].name' <<< "$rel")
        url=$(jq -r --arg z "$zip" '.assets[] | select(.name == $z) | .browser_download_url' <<< "$rel")
        tmp=$(mktemp -d)
        trap 'rm -rf "$tmp"' EXIT
        sumurl=$(jq -r '.assets[] | select(.name == "sha256.txt") | .browser_download_url' <<< "$rel")
        if [ -n "$sumurl" ]; then
          curl -fsSL "$sumurl" -o "$tmp/sums"
        else
          jq -r '.body' <<< "$rel" > "$tmp/sums"
        fi
        sum=$(grep -F "$zip" "$tmp/sums" | grep -oiE '[0-9a-f]{64}' | head -n 1 | tr 'A-F' 'a-f')
        if [ -z "$sum" ]; then
          echo "gta6: no checksum for $zip" >&2
          exit 1
        fi
        echo "gta6: fetching $zip"
        curl -fL --retry 3 "$url" -o "$tmp/$zip"
        echo "$sum  $tmp/$zip" | sha256sum -c --quiet
        mkdir -p "${larpDir}"
        unzip -qo "$tmp/$zip" -d "${larpDir}"
        echo "$tag" > "${larpDir}/.version"
        echo "gta6: now on $tag"
      }

      INI="$DATA/data/7952987A/settings.ini"

      from_ini() {
        local value
        value=$(sed -n "s/^$2 *= *//p" "$INI" 2>/dev/null | tail -n 1 | tr -d '\r')
        if [ -n "$value" ] && [ "$value" != default ]; then
          export "$1=$value"
        fi
      }

      SAVES="$DATA/data/7952987A/saves"
      PACKS="${larpDir}/saves"

      save() {
        local sub="''${1:-list}" name="''${2:-}"
        case "$sub" in
          list)
            echo "current: $(cat "$SAVES/.pack" 2>/dev/null || echo yours)"
            ls "$PACKS"
            return
            ;;
          use|restore)
            ;;
          *)
            echo "usage: gta6 save [list|use <pack>|restore]" >&2
            exit 1
            ;;
        esac
        if pgrep -f '^[A-Z]:.*larp[.]exe run ' > /dev/null; then
          echo "gta6: quit the game first" >&2
          exit 1
        fi
        if [ "$sub" = restore ]; then
          if [ ! -d "$SAVES.mine" ]; then
            echo "gta6: no backup of your own save" >&2
            exit 1
          fi
          rm -rf "$SAVES"
          mv "$SAVES.mine" "$SAVES"
          echo "gta6: your own save is back"
          return
        fi
        if [ ! -d "$PACKS/$name/saves" ]; then
          echo "gta6: no pack $name, see gta6 save list" >&2
          exit 1
        fi
        if [ ! -d "$SAVES.mine" ] && [ ! -f "$SAVES/.pack" ]; then
          mv "$SAVES" "$SAVES.mine"
        fi
        rm -rf "$SAVES"
        cp -r "$PACKS/$name/saves" "$SAVES"
        echo "$name" > "$SAVES/.pack"
        echo "gta6: loaded $name"
      }

      from_ini LARP_UPSCALER upscaler
      from_ini LARP_UPSCALER_SCALE upscaler_mode
      from_ini LARP_FRAME_RATE frame_rate

      cmd="''${1:-play}"
      if [ "$#" -gt 0 ]; then
        shift
      fi

      case "$cmd" in
        play)
          require_larp
          if [ ! -f "$WINEPREFIX/pfx/system.reg" ]; then
            setup
          fi
          exec gamemoderun "$LARP/linux/run.sh" "$@"
          ;;
        setup)
          setup
          ;;
        update)
          update
          ;;
        status)
          require_larp
          echo "larp:   $(cat "${larpDir}/.version" 2>/dev/null || echo unknown)"
          "$LARP/linux/setup.sh" --check
          "$LARP/linux/run.sh" --print-env
          ;;
        log)
          exec tail -n 200 -f "$DATA/play.log"
          ;;
        save)
          save "$@"
          ;;
        *)
          echo "usage: gta6 [play|setup|update|status|log|save] [args]" >&2
          exit 1
          ;;
      esac
    '';
  };

in
{
  home.packages = [ gta6 ];

  xdg.configFile."larp/linux.env".source = linuxEnv;
}
