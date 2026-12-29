{ inputs, pkgs, ... }:

let
  system = pkgs.stdenv.hostPlatform.system;
in
{
  environment.systemPackages = [
    inputs.syd.packages.${system}.default
    inputs.claude-desktop.packages.${system}.default
    inputs.opencode.packages.${system}.default
    pkgs.opencode-desktop
  ];
}
