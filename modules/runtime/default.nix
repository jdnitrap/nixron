{ lib, config, ... }:
let
  cfg = config.services.nixron;
in
{
  options.services.nixron.runtime = lib.mkOption {
    type = lib.types.submodule {
      options = {
        nixosContainer.enable = lib.mkEnableOption "nixos-container runtime" // { default = true; };
        nixosContainer.externalInterface = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "External network interface for container NAT (auto-detected if null)";
        };
        podman.enable = lib.mkEnableOption "podman runtime";
        incus.enable = lib.mkEnableOption "incus runtime";
      };
    };
    default = { };
    description = "Nixron runtime configuration";
  };

  config = lib.mkIf cfg.enable {
    # nixos-container runtime
    virtualisation.containers.enable = cfg.runtime.nixosContainer.enable;

    # Container networking: app modules own containers.<name>
    # NAT configuration only for nixos-container on ve-+ interfaces
    networking.nat.enable = lib.mkIf cfg.runtime.nixosContainer.enable true;
    networking.nat.internalInterfaces = lib.mkIf cfg.runtime.nixosContainer.enable [ "ve-+" ];
    networking.nat.externalInterface = lib.mkIf (cfg.runtime.nixosContainer.enable && cfg.runtime.nixosContainer.externalInterface != null)
      cfg.runtime.nixosContainer.externalInterface;

    # podman runtime
    virtualisation.podman.enable = cfg.runtime.podman.enable;

    # incus runtime
    virtualisation.incus.enable = cfg.runtime.incus.enable;

    # Allow unprivileged container management
    security.unprivilegedUsernsClone = lib.mkIf (cfg.runtime.podman.enable || cfg.runtime.incus.enable) true;
  };
}
