{ lib, config, ... }:
let
  cfg = config.services.nixron;
in
{
  options.services.nixron.runtime = lib.mkOption {
    type = lib.types.submodule {
      options = {
        nixosContainer.enable = lib.mkEnableOption "nixos-container runtime" // { default = true; };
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

    # Set up container networking
    networking.nat.enable = cfg.runtime.nixosContainer.enable;
    networking.nat.internalInterfaces = lib.mkIf cfg.runtime.nixosContainer.enable [ "ve-+" ];
    networking.nat.externalInterface = "eth0";

    # podman runtime
    virtualisation.podman.enable = cfg.runtime.podman.enable;

    # incus runtime
    virtualisation.incus.enable = cfg.runtime.incus.enable;

    # Allow unprivileged container management
    security.unprivilegedUsernsClone = lib.mkIf (cfg.runtime.podman.enable || cfg.runtime.incus.enable) true;
  };
}
