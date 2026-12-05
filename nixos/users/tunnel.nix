{ pkgs, ... }:

{
  users.users.tunnel = {
    isSystemUser = true;
    group = "tunnel";
    shell = "${pkgs.shadow}/bin/nologin";
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINs4P0OMJjekNzfh44wjSIQrVuKc1YQk7skinDJGrVyG asus@NiravXD"
    ];
  };
  users.groups.tunnel = { };

  services.openssh.extraConfig = ''
    Match User tunnel
      PasswordAuthentication no
      KbdInteractiveAuthentication no
      PermitTTY no
      X11Forwarding no
      AllowAgentForwarding no
      AllowStreamLocalForwarding no
      PermitOpen none
      PermitListen localhost:2222
      ForceCommand ${pkgs.coreutils}/bin/false
  '';
}
