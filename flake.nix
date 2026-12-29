{
  description = "siddhi's flake";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";

    spicetify-nix.url      = "github:Gerg-L/spicetify-nix";
    nixcord.url            = "github:KaylorBen/nixcord";
    lazyvim-nix.url        = "github:jla2000/lazyvim-nix";
    syd.url                = "github:sidharthify/syd";
    nix-flatpak.url        = "github:gmodena/nix-flatpak";
    nix-cachyos-kernel.url = "github:xddxdd/nix-cachyos-kernel/release";

    plasma-manager = {
      url = "github:nix-community/plasma-manager";
      inputs.nixpkgs.follows      = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    catppuccin.url = "github:catppuccin/nix";

    # local checkout until it's pushed; switch to github:sidharthify/beamng-fsr4-linux-nix then
    bng-fsr4 = {
      url = "git+file:///home/sidharthify/beamng-fsr4-linux-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    glyphtune = {
      url = "github:sidharthify/glyphtune";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    discord-phoenix = {
      url = "github:sidharthify/DiscordPhoenixPatcher";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    claude-desktop = {
      url = "github:heytcass/claude-desktop-linux-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    opencode = {
      url = "github:Hasanen99/opencode_nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {
    self,
    nixpkgs,
    home-manager,
    spicetify-nix,
    lazyvim-nix,
    plasma-manager,
    catppuccin,
    nix-flatpak,
    ...
  }@inputs:
  {
    nixosConfigurations.nixos = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = { inherit inputs; };

      modules = [
        ./nixos/configuration.nix
        nix-flatpak.nixosModules.nix-flatpak
        home-manager.nixosModules.home-manager
        catppuccin.nixosModules.catppuccin
        {
          home-manager.useGlobalPkgs   = true;
          home-manager.useUserPackages = true;
          home-manager.backupFileExtension = "backup";

          home-manager.users.sidharthify.imports = [ ./home/home.nix ];

          home-manager.sharedModules = [
            inputs.nixcord.homeModules.nixcord
            plasma-manager.homeModules.plasma-manager
            catppuccin.homeModules.catppuccin
          ];
          home-manager.extraSpecialArgs = {
            inherit spicetify-nix lazyvim-nix inputs;
          };
        }
      ];
    };
  };
}
