{ inputs, ... }:

{
  imports = [ inputs.discord-phoenix.homeManagerModules.default ];

  programs.discord-phoenix.enable = true;
}
