{
  description = "don't judge pls";

  inputs = {
    nixpkgs-server.url = "github:nixos/nixpkgs/nixos-26.05";
    nixpkgs.url = "https://flakehub.com/f/DeterminateSystems/nixpkgs-weekly/0.1";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-cachyos-kernel = {
      url = "github:xddxdd/nix-cachyos-kernel/release";
    };

    nur = {
      url = "github:nix-community/nur";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    blctl = {
      url = "github:ibiixie/blctl";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixos-wsl = {
      url = "github:nix-community/NixOS-WSL/main";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    discord-rpc-lsp = {
      url = "github:ibiixie/discord-rpc-lsp/nix-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    spicetify-nix = {
      url = "github:Gerg-L/spicetify-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-gaming = {
      url = "github:fufexan/nix-gaming";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    xwayland-satellite = {
      url = "github:Supreeeme/xwayland-satellite";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    noctalia = {
      url = "github:noctalia-dev/noctalia";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    catppuccin = {
      url = "github:catppuccin/nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    quadlet-nix = {
      url = "github:SEIAROTg/quadlet-nix";
    };
  };

  outputs =
    inputs@{
      self,
      nixpkgs,
      nixpkgs-server,
      ...
    }:
    let
      inherit (self) outputs;

      systems = [
        "x86_64-linux"
      ];

      pkgsFor = nixpkgs.lib.genAttrs systems (
        system:
        import nixpkgs {
          inherit system;

          overlays = [
            (final: prev: {
              inherit (prev.lixPackageSets.stable)
                nixpkgs-review
                nix-eval-jobs
                nix-fast-build
                colmena
                ;

              xwayland-satellite = inputs.xwayland-satellite.packages.${prev.system}.default;
            })

            inputs.nur.overlays.default
          ];

          config.allowUnfree = true;
          config.android_sdk.accept_license = true;
        }
      );

      pkgs = pkgsFor.x86_64-linux;

      pkgsForServer = nixpkgs-server.lib.genAttrs systems (
        system:
        import nixpkgs-server {
          inherit system;

          config.allowUnfree = true;
        }
      );

      pkgsServer = pkgsForServer.x86_64-linux;
    in
    {
      nixosConfigurations = {
        twinkpad = nixpkgs.lib.nixosSystem {
          inherit pkgs;

          specialArgs = { inherit inputs outputs; };

          modules = [
            ./system
            ./system/hosts/twinkpad/configuration.nix

            {
              nix.package = pkgs.lixPackageSets.stable.lix;
            }

            inputs.home-manager.nixosModules.home-manager
            {
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.users.biixie = ./home/users/biixie/home.nix;

              home-manager.extraSpecialArgs = { inherit inputs outputs; };
            }
          ];
        };

        twinktop = nixpkgs.lib.nixosSystem {
          inherit pkgs;

          specialArgs = { inherit inputs outputs; };

          modules = [
            ./system
            ./system/hosts/twinktop/configuration.nix

            {
              nix.package = pkgs.lixPackageSets.stable.lix;
            }

            inputs.home-manager.nixosModules.home-manager
            {
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;

              home-manager.users.biixie = {
                imports = [
                  ./home/users/biixie/home.nix
                  ./home/hosts/twinktop/home.nix
                ];
              };

              home-manager.extraSpecialArgs = { inherit inputs outputs; };
            }
          ];
        };

        twinkcentre = nixpkgs-server.lib.nixosSystem {
          specialArgs = { inherit inputs outputs; };

          modules = [
            { nixpkgs.pkgs = pkgsServer; }

            ./system/hosts/twinkcentre/configuration.nix
          ];
        };

        # TODO: get rid of this, i don't use microslop binbows anymore c:
        # wsl = nixpkgs.lib.nixosSystem {
        #   inherit pkgs;

        #   specialArgs = { inherit inputs outputs; };

        #   modules = [
        #     ./system
        #     ./system/hosts/wsl/configuration.nix

        #     {
        #       nix.package = pkgs.lixPackageSets.stable.lix;
        #     }

        #     inputs.home-manager.nixosModules.home-manager
        #     {
        #       home-manager.useGlobalPkgs = true;
        #       home-manager.useUserPackages = true;
        #       home-manager.users.biixie = ./home/users/biixie/home.nix;

        #       home-manager.extraSpecialArgs = { inherit inputs outputs; };
        #     }
        #   ];
        # };
      };

      devShells.x86_64-linux.default =
        let
          pkgs = pkgsFor.x86_64-linux;
        in
        pkgs.mkShell {
          buildInputs = [
            pkgs.nil
            pkgs.nixfmt
            pkgs.vscode-langservers-extracted
            pkgs.just
            pkgs.kdlfmt
          ];
        };

      formatter.x86_64-linux =
        let
          pkgs = pkgsFor.x86_64-linux;
        in
        pkgs.nixfmt-rfc-style;
    };
}
