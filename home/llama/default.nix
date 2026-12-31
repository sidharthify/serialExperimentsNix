{ config, pkgs, ... }:

let
  llama = pkgs.llama-cpp-vulkan;

  pushBranch = pkgs.writeShellApplication {
    name = "push-branch";
    runtimeInputs = [ pkgs.git ];
    text = ''
      branch=$(git symbolic-ref --short HEAD)
      default=$(git symbolic-ref --short refs/remotes/origin/HEAD)

      case "$branch" in
        main | master | "''${default#origin/}")
          echo "push-branch: refusing to push $branch" >&2
          exit 1
          ;;
      esac

      git push -u origin "HEAD:refs/heads/$branch"
    '';
  };
in
{
  home.packages = [
    llama
    pushBranch
  ];

  # linked to the checkout so model changes only need a service restart
  xdg.configFile."llama.cpp/models.ini".source =
    config.lib.file.mkOutOfStoreSymlink "/etc/nixos/home/llama/models.ini";

  # no Install section, so it only runs when started by hand
  systemd.user.services.llama-server = {
    Unit.Description = "llama.cpp server on vulkan";

    Service = {
      ExecStart = toString [
        "${llama}/bin/llama-server"
        "--host 127.0.0.1"
        "--port 8081"
        "--models-max 1"
        "--models-preset ${config.xdg.configHome}/llama.cpp/models.ini"
      ];
      Restart = "on-failure";
    };
  };
}
