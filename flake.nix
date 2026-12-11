{
  description = "Nixron — NixOS-native Cloudron-alike app platform (dashboard, store, SSO, mail, backups)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs =
    { self, nixpkgs }:
    let
      lib = nixpkgs.lib;
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = f: lib.genAttrs systems (system: f (import nixpkgs { inherit system; }));
    in
    {
      nixosModules.nixron = import ./modules/default.nix;
      nixosModules.default = self.nixosModules.nixron;

      nixosConfigurations.demo = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = [
          self.nixosModules.nixron
          ./nixos/demo.nix
        ];
      };

      packages = forAllSystems (
        pkgs: rec {
          dashboard = pkgs.callPackage ./packages/dashboard { };
          agent = pkgs.callPackage ./packages/agent { };
          cli = pkgs.callPackage ./packages/cli { };
          frontend = pkgs.callPackage ./packages/frontend { };
          default = dashboard;
        }
      );

      apps = forAllSystems (pkgs: {
        dashboard = {
          type = "app";
          program = "${self.packages.${pkgs.system}.dashboard}/bin/nixron-dashboard";
        };
        agent = {
          type = "app";
          program = "${self.packages.${pkgs.system}.agent}/bin/nixron-agent";
        };
        cli = {
          type = "app";
          program = "${self.packages.${pkgs.system}.cli}/bin/nixron";
        };
      });

      formatter = forAllSystems (pkgs: pkgs.nixfmt-rfc-style);

      catalog = import ./catalog/default.nix;
    };
}
