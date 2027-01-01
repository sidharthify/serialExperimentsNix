{ pkgs, ... }:

let
  settings = (pkgs.formats.yaml { }).generate "searxng.yml" {
    use_default_settings = true;

    server = {
      bind_address = "127.0.0.1";
      port = 8888;
      limiter = false;
    };

    # echoes reads the results as json
    search.formats = [ "html" "json" ];
  };

  # the key only signs this instance's own links, so a new one every start is fine
  start = pkgs.writeShellScript "searxng" ''
    SEARXNG_SECRET=$(${pkgs.openssl}/bin/openssl rand -hex 32)
    export SEARXNG_SECRET
    exec ${pkgs.searxng}/bin/searxng-run
  '';
in
{
  # comes up and goes down together with llama-server
  systemd.user.services.searxng = {
    Unit = {
      Description = "SearXNG for web search in local models";
      PartOf = [ "llama-server.service" ];
    };

    Service = {
      Environment = "SEARXNG_SETTINGS_PATH=${settings}";
      ExecStart = "${start}";
      Restart = "on-failure";
    };

    Install.WantedBy = [ "llama-server.service" ];
  };
}
