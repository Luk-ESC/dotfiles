{
  description = "Eschbacher is a great dotfile";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    spotx-nix = {
      url = "github:SpotX-Official/SpotX-Nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    systems.url = "github:nix-systems/x86_64-linux";

    disko = {
      url = "github:nix-community/disko/v1.13.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    atlas = {
      url = "github:Luk-ESC/atlas";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    firefox-extensions = {
      url = "gitlab:rycee/nur-expressions?dir=pkgs/firefox-addons";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    stylix = {
      url = "github:nix-community/stylix/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.systems.follows = "systems";
    };

    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    secrets.url = "git+ssh://git@github.com/Luk-ESC/secrets?ref=main";
    private = {
      url = "git+ssh://git@github.com/Luk-ESC/private_config?ref=main";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    fenix = {
      url = "github:nix-community/fenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    assets = {
      url = "git+ssh://git@github.com/Luk-ESC/assets?ref=main";
      flake = false;
    };

    niri = {
      # FIXME(sodiboo/niri-flake #1731): merges this
      # url = "github:sodiboo/niri-flake";
      url = "github:myume/niri-flake?ref=blur";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.nixpkgs-stable.follows = "nixpkgs";
      inputs.niri-stable.follows = "";
      inputs.niri-unstable.follows = "";
      inputs.xwayland-satellite-stable.follows = "";
      inputs.xwayland-satellite-unstable.follows = "";
    };

    pwndbg = {
      url = "github:pwndbg/pwndbg";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.nixpkgs-x86_64-darwin.follows = "";
    };

    binary-ninja = {
      # Pin to Binary Ninja 6.0.10601 to match the available licensed installer.
      url = "github:jchv/nix-binary-ninja/2013beae2046934c5c2faa1fb88e6852f147712f";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-utils.inputs.systems.follows = "systems";
    };

    copai = {
      url = "github:inet4/copai";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.firefox-extensions.follows = "firefox-extensions";
    };

    leaves = {
      url = "github:Luk-ESC/leaves";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.fenix.follows = "fenix";
      inputs.flake-utils.inputs.systems.follows = "systems";
    };

    keep = {
      url = "git+ssh://git@github.com/Luk-ESC/keep?ref=main";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      home-manager,
      spotx-nix,
      disko,
      atlas,
      stylix,
      firefox-extensions,
      agenix,
      secrets,
      private,
      fenix,
      assets,
      niri,
      pwndbg,
      binary-ninja,
      copai,
      keep,
      leaves,
      ...
    }:
    let
      system = "x86_64-linux";
      nixos = {
        name = "nixos";
        extraModules = [
          (
            { pkgs, ... }:
            {
              stylix.image = (assets.outPath + "/wallpapers/default");

              home-manager.extraSpecialArgs.ida = pkgs.callPackage (private + "/pkgs/ida.nix") { };
              home-manager.extraSpecialArgs.binja =
                binary-ninja.packages.${system}.binary-ninja-personal-wayland.override
                  {
                    inherit (pkgs) callPackage;
                  };
            }
          )

          stylix.nixosModules.stylix
          niri.nixosModules.niri
        ];
        extraSpecialArgs = {
          inherit assets;
          spotify-spotx = spotx-nix.packages.${system}.default;
          fenix = fenix.packages.${system};
          extensions = firefox-extensions.packages.${system};
          pwndbg = pwndbg.packages.${system}.default;
          copai = copai.packages.${system}.default;
        };
        homeSharedModules = [
          stylix.homeModules.stylix
          agenix.homeManagerModules.default
          keep.homeManagerModules.default
          keep.homeManagerModules.stylix
        ];
      };

      server = {
        name = "server";
        extraModules = [ ];
        extraSpecialArgs = { };
        homeSharedModules = [ ];
      };

      mkSystem =
        host: minimal:
        let
          hostDir = ./hosts + "/${host.name}";
        in
        nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = {
            inherit minimal;
            host = host.name;
          };
          modules = host.extraModules ++ [
            ./hosts/all/system
            (hostDir + "/system")

            home-manager.nixosModules.home-manager
            {
              home-manager = {
                useGlobalPkgs = true;
                useUserPackages = true;
                users.eschb = {
                  imports = [
                    ./hosts/all/home
                    (hostDir + "/home")
                  ];
                };

                extraSpecialArgs = {
                  inherit minimal;
                  host = host.name;
                  age = agenix.packages.${system}.default;
                }
                // host.extraSpecialArgs;

                sharedModules = [
                  agenix.homeManagerModules.default
                ]
                ++ host.homeSharedModules;
              };
            }

            {
              nixpkgs.config.allowUnfree = true;
            }

            leaves.nixosModules.${system}.default

            disko.nixosModules.disko
            ./disko/disko-config.nix

            atlas.nixosModules.default

            agenix.nixosModules.default
            secrets.nixosModules.default
            private.nixosModules.default

            {
              age.identityPaths = [ "/persistent/data/home/eschb/Projects/nixcfg/keys/age-pq.txt" ];
            }
          ];
        };
    in
    {
      nixosConfigurations.nixos = mkSystem nixos false;
      nixosConfigurations.minimal = mkSystem nixos true;
      nixosConfigurations.server = mkSystem server false;
      nixosConfigurations.base = nixpkgs.lib.nixosSystem rec {
        system = "x86_64-linux";
        modules = [
          (
            { pkgs, modulesPath, ... }:
            {
              imports = [
                (modulesPath + "/installer/cd-dvd/installation-cd-minimal.nix")
              ];
              isoImage.squashfsCompression = "zstd";

              # FIXME(26.11, nix-community/disko #1255): disko needs to have this fixed by 26.11
              # boot.zfs.forceImportRoot = false;

              isoImage.contents = [
                {
                  source = self;
                  target = "/source";
                }
              ];

              isoImage.storeContents = [ self.nixosConfigurations.minimal.config.system.build.toplevel ];

              environment.systemPackages = [
                disko.packages.${system}.disko-install

                (pkgs.writeShellScriptBin "install-with-disko" (builtins.readFile ./scripts/install-with-disko.sh))
              ];
            }
          )
          ./hosts/all/system/base.nix
        ];
      };
    };
}
