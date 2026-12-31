# home/mod-bundle.nix
# fetch-mod-bundle <name> <repo> <tag> <asset> <sha256> <dest>
# pulls the split <asset>.partNN files from a github release, joins them,
# checks the zip and unpacks it into <dest>.

{ pkgs }:

pkgs.writeShellApplication {
  name = "fetch-mod-bundle";
  runtimeInputs = with pkgs; [ coreutils gh unzip ];
  text = ''
    name="$1" repo="$2" tag="$3" asset="$4" sha="$5" dest="$6"
    cache="''${XDG_CACHE_HOME:-$HOME/.cache}/mod-bundles"
    parts="$cache/$name-parts"
    zip="$cache/$name-$sha.zip"

    mkdir -p "$cache"

    if [ ! -f "$zip" ] || [ "$(sha256sum "$zip" | cut -d' ' -f1)" != "$sha" ]; then
      echo "$name: downloading $asset from $repo $tag" >&2
      rm -rf "$parts"
      mkdir -p "$parts"
      if ! gh release download "$tag" -R "$repo" -p "$asset.part*" -D "$parts"; then
        rm -rf "$parts"
        echo "$name: download failed, check gh auth status" >&2
        exit 1
      fi
      cat "$parts"/"$asset".part* > "$zip.part"
      rm -rf "$parts"
      got=$(sha256sum "$zip.part" | cut -d' ' -f1)
      if [ "$got" != "$sha" ]; then
        rm -f "$zip.part"
        echo "$name: sha256 mismatch, expected $sha, got $got" >&2
        exit 1
      fi
      mv "$zip.part" "$zip"
    fi

    if [ -d "$dest" ]; then
      chmod -R u+w "$dest"
      rm -rf "$dest"
    fi
    mkdir -p "$dest"
    unzip -q "$zip" -d "$dest"
    chmod -R u+w "$dest"
    rm -f "$zip"
  '';
}
