{
  description = "Nix packaging and NixOS/darwin/home-manager modules for pi-web";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      eachSystem = f:
        builtins.listToAttrs (
          builtins.map
            (system: {
              name = system;
              value = f {
                pkgs = nixpkgs.legacyPackages.${system};
                inherit system;
              };
            })
            systems
        );
      loadPrivateFlake = path:
        let
          flakeHash = builtins.readFile "${toString path}.narHash";
          flakePath = "path:${toString path}?narHash=${flakeHash}";
        in
        builtins.getFlake (builtins.unsafeDiscardStringContext flakePath);

      privateInputs = (loadPrivateFlake ./dev/private).inputs;
      inherit (nixpkgs) lib;
    in
    {
      overlays.default = final: prev: {
        pi-web = final.callPackage ./packages/pi-web/package.nix { };
      };

      apps = eachSystem ({ pkgs, ... }: {
        update-dev-private-narHash = {
          type = "app";
          program = "${pkgs.writeShellScript "update-dev-private-narHash" ''
            nix flake lock ./dev/private
            nix hash path ./dev/private | tr -d '\n' > ./dev/private.narHash
          ''}";
        };
      });

      devShells = eachSystem ({ pkgs, ... }: {
        default = pkgs.mkShell {
          packages = with pkgs; [
            nodejs_22
            nixfmt-rfc-style
          ];
        };
      });

      packages = eachSystem ({ pkgs, system, ... }: {
        pi-web = pkgs.callPackage ./packages/pi-web/package.nix { };
        default = self.packages.${system}.pi-web;
      });

      checks = eachSystem ({ pkgs, system, ... }:
        let
          homeManagerActivation = checkFile:
            (privateInputs.home-manager.lib.homeManagerConfiguration {
              inherit pkgs;
              modules = [ checkFile ];
              extraSpecialArgs = { inherit self; };
            }).activation-script;
        in
        {
          home-manager = homeManagerActivation ./checks/pi-web/home-manager.nix;
        } // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
          nixos-test = pkgs.callPackage ./checks/pi-web/nixos-test.nix { inherit self; };
        } // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
          darwin =
            let
              darwinConfiguration = privateInputs.nix-darwin.lib.darwinSystem {
                modules = [
                  ./checks/pi-web/darwin.nix
                  { nixpkgs.hostPlatform = system; }
                ];
                specialArgs = { inherit self; };
              };
            in
            darwinConfiguration.config.system.build.toplevel;
        });

      nixosModules = rec {
        pi-web = { lib, pkgs, ... }: {
          imports = [ ./modules/pi-web/nixos.nix ];
          services.pi-web.package = lib.mkDefault self.packages.${pkgs.stdenv.hostPlatform.system}.pi-web;
        };
        # 兼容别名：曾经用来一次导入两个包，现在等价于 pi-web
        all = {
          imports = [ pi-web ];
        };
        default = pi-web;
      };

      homeManagerModules = rec {
        pi-web = { lib, pkgs, ... }: {
          imports = [ ./modules/pi-web/home-manager.nix ];
          services.pi-web.package = lib.mkDefault self.packages.${pkgs.stdenv.hostPlatform.system}.pi-web;
        };
        all = {
          imports = [ pi-web ];
        };
        default = pi-web;
      };

      darwinModules = rec {
        pi-web = { lib, pkgs, ... }: {
          imports = [ ./modules/pi-web/darwin.nix ];
          services.pi-web.package = lib.mkDefault self.packages.${pkgs.stdenv.hostPlatform.system}.pi-web;
        };
        all = {
          imports = [ pi-web ];
        };
        default = pi-web;
      };
    };
}
