# home/yakuza0.nix
# don't ask.

{ config, pkgs, lib, ... }:

let
  gameDir    = "${config.home.homeDirectory}/.local/share/Steam/steamapps/common/Yakuza 0/media";

  vanillaExeSha = "b3c6c144b7de085591436b9d604cbd92950baf6bc10bdbb4f22a504767f9496c";
  patchedExeSha = "f1c0856ce701ddf918ad4f813a9ac147651119725e6fb68d3f9922dc1810f374";

  bundleRepo   = "sidharthify/nix-mod-bundles";
  bundleTag    = "2026-12-10";
  bundleSha256 = "d650230a7c23e1179c925a196c3e0cadff066e75d1b25d91e862b91e3280e12d";

  fetchModBundle = import ./mod-bundle.nix { inherit pkgs; };

  # load order
  mods = [
    "4K Font"
    "PS4 Buttons"
    "HD Character Textures"
    "Yakuza 0 HD Project"
    "Upscaled Style Icons"
    "HD Mini-Map 0"
    "Exactions"
  ];

  lodmodPatches = [
    "2_lodmod-b7-p4_drawdistance.ppf"
    "3_lodmod-b7-p4_scale-lods.ppf"
    "4_lodmod-b7-p4_firstperson-fix.ppf"
  ];

  writeModList = pkgs.writeText "yakuza0-write-modlist.py" ''
    import struct
    import sys

    out, names = sys.argv[1], sys.argv[2:]
    data = b"SRMM_ML" + bytes([2, 0]) + struct.pack("<H", len(names))
    for name in names:
        raw = name.encode("utf-8")
        data += bytes([0xFF]) + struct.pack("<H", len(raw)) + raw
    with open(out, "wb") as handle:
        handle.write(data)
  '';

  applyPpf = pkgs.writeText "yakuza0-apply-ppf.py" ''
    import struct
    import sys

    exe, patches = sys.argv[1], sys.argv[2:]
    with open(exe, "rb") as handle:
        image = bytearray(handle.read())

    for path in patches:
        with open(path, "rb") as handle:
            ppf = handle.read()
        if ppf[:5] != b"PPF30":
            sys.exit(f"{path} is not a PPF3 patch")
        blockcheck, undo = ppf[0x39], ppf[0x3A]
        pos = 0x3C + (1024 if blockcheck else 0)
        while pos < len(ppf):
            offset = struct.unpack_from("<Q", ppf, pos)[0]
            length = ppf[pos + 8]
            pos += 9
            image[offset:offset + length] = ppf[pos:pos + length]
            pos += length * (2 if undo else 1)

    with open(exe, "wb") as handle:
        handle.write(image)
  '';

in
{
  home.activation.yakuza0Mods = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    Y0="${gameDir}"
    work="$HOME/.cache/mod-bundles/yakuza0"
    bundle="$work"

    if [ ! -f "$Y0/Yakuza0.exe" ]; then
      echo "Yakuza 0: not installed at $Y0, skipping"
    else
      exe="$Y0/Yakuza0.exe"
      sha=$(${pkgs.coreutils}/bin/sha256sum "$exe" | cut -d' ' -f1)

      if [ "$(cat "$Y0/.nix-yakuza0-manifest" 2>/dev/null)" = "${bundleSha256}" ] && \
         [ "$sha" != "${vanillaExeSha}" ]; then
        echo "Yakuza 0: mods already up to date"
      elif [ -n "$DRY_RUN_CMD" ]; then
        echo "Yakuza 0: would download and apply the mod bundle"
      elif ${fetchModBundle}/bin/fetch-mod-bundle yakuza0 "${bundleRepo}" "${bundleTag}" yakuza0-mods.zip "${bundleSha256}" "$work"; then
        install -m644 "$bundle/srmm/windows/ShinRyuModManager.exe" "$Y0/ShinRyuModManager.exe"
        install -m644 "$bundle/srmm/windows/YakuzaParless.asi" "$Y0/YakuzaParless.asi"
        install -m644 "$bundle/srmm/windows/version.dll" "$Y0/dinput8.dll"
        chmod +x "$bundle/srmm/linux/ShinRyuModManager"

        mkdir -p "$Y0/mods"
        ${lib.concatMapStrings (m: ''
          ${pkgs.rsync}/bin/rsync --archive --delete --chmod=u+w \
            "$bundle/mods/${m}/" "$Y0/mods/${m}/"
        '') mods}

        ${pkgs.python3}/bin/python3 ${writeModList} "$Y0/ModList.ml" \
          ${lib.concatMapStringsSep " " lib.escapeShellArg mods}

        (
          cd "$Y0" && \
          env DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1 \
            ${pkgs.steam-run}/bin/steam-run "$bundle/srmm/linux/ShinRyuModManager" -s > /dev/null
        ) && echo "${bundleSha256}" > "$Y0/.nix-yakuza0-manifest" \
          || echo "Yakuza 0: srmm failed to rebuild the mlo, check $Y0/srmm-logs"

        echo "Yakuza 0: mods synced and mlo rebuilt"

        if [ "$sha" = "${patchedExeSha}" ]; then
          echo "Yakuza 0: lodmod already applied"
        elif [ "$sha" = "${vanillaExeSha}" ]; then
          cp "$exe" "$exe.orig"
          ${pkgs.python3}/bin/python3 ${applyPpf} "$exe" \
            ${lib.concatMapStringsSep " " (p: "\"$bundle/lodmod/${p}\"") lodmodPatches}

          if [ "$(${pkgs.coreutils}/bin/sha256sum "$exe" | cut -d' ' -f1)" != "${patchedExeSha}" ]; then
            cp "$exe.orig" "$exe"
            echo "Yakuza 0: lodmod produced an unexpected exe, restored the original"
          else
            echo "Yakuza 0: lodmod applied"
          fi
        else
          echo "Yakuza 0: Yakuza0.exe matches neither vanilla nor patched (game update?), skipping lodmod"
        fi

        rm -rf "$work"
      else
        echo "Yakuza 0: couldn't get the mod bundle, nothing changed"
      fi
    fi
  '';
}
