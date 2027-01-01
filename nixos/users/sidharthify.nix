{ pkgs, ... }:

{
  users.users.sidharthify = {
    isNormalUser = true;
    description = "sidharthify";
    shell = pkgs.fish;

    # starts the user services at boot, without waiting for a login
    linger = true;

    extraGroups = [
      "networkmanager"
      "wheel"
      "libvirtd"
      "dialout"
      "audio"
      "input"
    ];

    packages = with pkgs; [
      kdePackages.kate
    ];
  };
}
