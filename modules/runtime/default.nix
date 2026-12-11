{ lib, config, ... }:
let
  cfg = config.services.nixron;
  # Detect which runtimes are needed by enabled apps
  appNeedsPodman = app: app.enable && app.runtime == "podman";
  appNeedsIncus = app: app.enable && app.runtime == "incus";

  enabledApps = lib.attrValues (lib.filterAttrs (name: app: app.enable) cfg.apps);
  needsPodman = lib.any appNeedsPodman enabledApps;
  needsIncus = lib.any appNeedsIncus enabledApps;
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
    # nixos-container: app modules own containers.<name> definitions.
    # Only configure NAT for the ve-+ interfaces used by systemd-nspawn.
    networking.nat.enable = lib.mkIf cfg.runtime.nixosContainer.enable true;
    networking.nat.internalInterfaces = lib.mkIf cfg.runtime.nixosContainer.enable [ "ve-+" ];
    networking.nat.externalInterface = lib.mkIf (cfg.runtime.nixosContainer.enable && cfg.runtime.nixosContainer.externalInterface != null)
      cfg.runtime.nixosContainer.externalInterface;

    # Wire explicit runtime.podman/incus.enable to virtualisation options
    # Also auto-enable when apps request them
    virtualisation.podman.enable = lib.mkIf (needsPodman || cfg.runtime.podman.enable) (lib.mkDefault true);
    virtualisation.incus.enable = lib.mkIf (needsIncus || cfg.runtime.incus.enable) (lib.mkDefault true);

    # Enable user namespaces for unprivileged container management (when OCI runtimes are needed)
    boot.kernel.sysctl."user.max_user_namespaces" = lib.mkIf (needsPodman || needsIncus) (lib.mkDefault 10000);
  };
}
