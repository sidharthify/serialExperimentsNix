{ pkgs, ... }:

{
  # the phone app talks to this. a login shell gives its agents the same tools as a terminal
  systemd.user.services.opencode = {
    Unit.Description = "OpenCode server";

    Service = {
      ExecStart = "${pkgs.bash}/bin/bash -lc 'exec opencode serve --service'";
      Restart = "on-failure";
    };

    Install.WantedBy = [ "default.target" ];
  };
}
