{ config, pkgs, ... }:

let
  # its source repo is offline, so this stays on the exact image that was looked through
  image = pkgs.dockerTools.pullImage {
    imageName = "stilldeadcode/radiance";
    imageDigest = "sha256:0e00ca2f8243da7e35f79df0eb0a57f76e0d1370034456f96bfada9d5ca0c328";
    finalImageTag = "2.13.0";
    hash = "sha256-C1wrdUDPoTyjW+6MY8RyR/q0v5gyVCS79IWYWpf1QCs=";
  };

  radiance = pkgs.runCommand "radiance-2.13.0" { nativeBuildInputs = [ pkgs.jq ]; } ''
    tar -xf ${image}
    mkdir $out
    tar -xf "$(jq -r '.[0].Layers[0]' manifest.json)" -C $out
  '';

  settings = (pkgs.formats.yaml { }).generate "radiance.yaml" {
    server = {
      host = "127.0.0.1";
      port = 8000;
    };

    memory = {
      # the desktop is on the same card
      gpu-headroom-mib = 768;
      host-mib = 21504;
      host-headroom-mib = 1536;
    };

    models.fastest-qwen4-35b = {
      model = "/models/swift-qwen4-35b-a3b-uncensored-iq4r-v4-df2.rad";
      max-num-seqs = 1;
      max-model-len = 262144;
      kv-cache-dtype = "i8";

      # the busiest experts stay on the card, the rest in ram and the n-gram table on the ssd
      placement = "expert_tiered";
      embedding-placement = "ram";
      ngram-placement = "disk";
      host-pool-mib = 11200;

      num-speculative-tokens = 3;
      draft-window = "adaptive";
      checkpoint-draft-window = true;

      temp = 1.0;
      top-p = 0.95;
      top-k = 20;
    };
  };

  # no network and no home directory. the socket is the only way in or out
  start = pkgs.writeShellScript "radiance" ''
    root=()
    for dir in bin etc lib64 opt usr; do
      root+=(--ro-bind "${radiance}/$dir" "/$dir")
    done

    exec ${pkgs.bubblewrap}/bin/bwrap --unshare-all --die-with-parent --clearenv "''${root[@]}" \
      --ro-bind /nix/store /nix/store \
      --ro-bind ${config.xdg.dataHome}/llama-models /models \
      --bind "$RUNTIME_DIRECTORY" /run/radiance \
      --bind "$CACHE_DIRECTORY" /cache --setenv XDG_CACHE_HOME /cache \
      --dev /dev --dev-bind /dev/kfd /dev/kfd --dev-bind /dev/dri /dev/dri \
      --proc /proc --ro-bind /sys /sys --tmpfs /tmp \
      --setenv PATH /opt/radiance/bin:/usr/bin:/bin \
      /bin/sh -c '
        ${pkgs.socat}/bin/socat UNIX-LISTEN:/run/radiance/api.sock,fork,unlink-early TCP:127.0.0.1:8000 &
        exec radiance --config ${settings}
      '
  '';
in
{
  systemd.user.services = {
    # comes up and goes down together with llama-server
    model-gateway = {
      Unit = {
        Description = "One address for llama-server and Radiance";
        PartOf = [ "llama-server.service" ];
      };

      Service = {
        Environment = "PATH=${pkgs.systemd}/bin";
        ExecStart = "${pkgs.nodejs}/bin/node ${./gateway.mjs}";
        Restart = "on-failure";
      };

      Install.WantedBy = [ "llama-server.service" ];
    };

    # started and stopped by the gateway
    radiance = {
      Unit = {
        Description = "Radiance, a faster server for Qwen4 on this card";
        PartOf = [ "model-gateway.service" ];
      };

      Service = {
        ExecStart = "${start}";
        RuntimeDirectory = "radiance";
        CacheDirectory = "radiance";
      };
    };
  };
}
