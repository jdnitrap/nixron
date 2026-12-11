{
  config,
  lib,
  ...
}:
let
  cfg = config.services.nixron;
  app = cfg.apps.immich;
  applib = import ./lib.nix { inherit lib; };
  host = applib.appHostname cfg app.subdomain;
  ips = applib.containerIPs.immich;
in
{
  options.services.nixron.apps.immich = (applib.mkAppOptions {
    id = "immich";
    name = "Immich";
    defaultSubdomain = "photos";
  }) // {
    runtime = lib.mkOption {
      type = lib.types.enum [ "host" "nixos-container" "podman" "incus" ];
      default = "host";
      description = "Runtime to use for Immich";
    };
  };

  config = lib.mkIf (cfg.enable && app.enable) {
    # nixos-container runtime (OCI image-based container for immich when needed)
    containers.immich = lib.mkIf (app.runtime == "nixos-container") {
      autoStart = true;
      privateNetwork = true;
      hostAddress = ips.host;
      localAddress = ips.local;
      config = { pkgs, ... }: {
        networking.firewall.allowedTCPPorts = [ 3001 ];
        # Note: Full Immich setup requires container image; this is a placeholder structure
        system.stateVersion = config.system.stateVersion;
      };
    };

    # Proxy vhost for all runtimes
    services.nginx.virtualHosts.${host} = {
      forceSSL = cfg.acme.enable;
      enableACME = cfg.acme.enable;
      locations."/" = {
        proxyPass = if app.runtime == "nixos-container"
          then "http://${ips.local}:3001"
          else "http://127.0.0.1:2283";
        proxyWebsockets = true;
      };
    };

    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir}/apps/immich 0750 nixron nixron -"
    ];

    environment.etc."nixron/apps/immich.json".text = builtins.toJSON {
      id = "immich";
      host = host;
      status = if app.runtime == "nixos-container" then "wired-container" else "scaffold-enable-services.immich-when-pinned";
    };
  };
}
