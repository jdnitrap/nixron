{
  config,
  lib,
  ...
}:
let
  cfg = config.services.nixron;
  app = cfg.apps.nextcloud;
  applib = import ./lib.nix { inherit lib; };
  host = applib.appHostname cfg app.subdomain;
  ips = applib.containerIPs.nextcloud;
in
{
  options.services.nixron.apps.nextcloud = (applib.mkAppOptions {
    id = "nextcloud";
    name = "Nextcloud";
    defaultSubdomain = "cloud";
  }) // {
    runtime = lib.mkOption {
      type = lib.types.enum [ "host" "nixos-container" "podman" "incus" ];
      default = "host";
      description = "Runtime to use for Nextcloud";
    };
  };

  config = lib.mkIf (cfg.enable && app.enable) {
    # Host runtime (default)
    services.nextcloud = lib.mkIf (app.runtime == "host") {
      enable = true;
      hostName = host;
      https = cfg.acme.enable;
      config = {
        adminuser = "admin";
        adminpassFile = "${cfg.dataDir}/secrets/nextcloud-admin-pass";
        dbtype = "sqlite";
      };
    };

    # nixos-container runtime
    containers.nextcloud = lib.mkIf (app.runtime == "nixos-container") {
      autoStart = true;
      privateNetwork = true;
      hostAddress = ips.host;
      localAddress = ips.local;
      config = { pkgs, ... }: {
        networking.firewall.allowedTCPPorts = [ 80 ];
        services.nextcloud = {
          enable = true;
          hostName = "localhost";
          https = false;
          config = {
            adminuser = "admin";
            adminpassFile = "/run/secrets/nextcloud-admin-pass";
            dbtype = "sqlite";
          };
        };
        system.stateVersion = config.system.stateVersion;
      };
    };

    # Proxy vhost
    services.nginx.virtualHosts.${host} = lib.mkIf (app.runtime != "podman" && app.runtime != "incus") {
      forceSSL = cfg.acme.enable;
      enableACME = cfg.acme.enable;
      locations."/" = {
        proxyPass = if app.runtime == "nixos-container"
          then "http://${ips.local}:80"
          else "http://[::1]:80";
        proxyWebsockets = true;
      };
    };

    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir}/apps/nextcloud 0750 nixron nixron -"
      "f ${cfg.dataDir}/secrets/nextcloud-admin-pass 0600 nextcloud nextcloud - changeme-set-before-prod"
    ];
  };
}
