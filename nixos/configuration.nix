# this is the root of all imports!!!

{ config, pkgs, lib, ... }:

{
  imports = [
    ./hardware/hardware-configuration.nix
    ./hardware/bluetooth.nix
    ./hardware/intel.nix
    ./hardware/amd.nix
    ./hardware/sata.nix

    ./system/base.nix
    ./system/desktop.nix
    ./system/fonts.nix
    ./system/kernel.nix
    ./system/networking.nix
    ./system/net-tune.nix
    ./system/opengl.nix
    ./system/nix-settings.nix
    ./system/android-dev.nix
    ./system/mcp-tools.nix
    ./system/gaming.nix
    ./system/overlays.nix
    ./system/flake-packages.nix
    ./system/catppuccin.nix
    ./system/wine.nix
    ./system/aula-f75.nix
    ./system/obs.nix
    ./system/secureboot.nix
    ./system/eac.nix

    ./services/misc.nix
    ./services/pipewire.nix
    ./services/steam.nix
    ./services/flatpak.nix
    ./services/tailscale.nix
    ./services/waydroid.nix
    ./services/sunshine.nix
    ./services/libvirt.nix
    ./services/minecraft-prodigium.nix
    ./services/minecraft-ddns.nix
    ./services/playit.nix
    ./services/minecraft-backup-archive.nix
    ./services/mc-discord-bot.nix

    ./users/fish.nix
    ./users/sidharthify.nix
    ./users/veer.nix
    ./users/tunnel.nix
  ];

  environment.systemPackages = import ../packages/packages.nix pkgs;
  system.stateVersion = "25.11";
}
